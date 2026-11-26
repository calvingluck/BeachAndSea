import Foundation

/// Refreshes a `StationSnapshot` piece by piece. Each source can fail independently;
/// the previous data for that piece is kept and the error recorded.
public struct SnapshotLoader: Sendable {
    public var coops: COOPSClient
    public var ndbc: NDBCClient
    public var nws: NWSClient
    public var bars: BarClient

    public static let tideMaxAge: TimeInterval = 12 * 3600
    public static let buoyMaxAge: TimeInterval = 30 * 60
    public static let warningsMaxAge: TimeInterval = 30 * 60
    public static let forecastMaxAge: TimeInterval = 30 * 60
    /// The NWS grid updates about hourly.
    public static let seaForecastMaxAge: TimeInterval = 60 * 60
    public static let sourcesMaxAge: TimeInterval = 24 * 3600
    /// A wave/wind station must have reported within this window to be chosen.
    public static let buoyRecency: TimeInterval = 6 * 3600
    public static let buoySearchRadiusNM = 150.0

    public init(http: HTTPClient = HTTPClient()) {
        coops = COOPSClient(http: http)
        ndbc = NDBCClient(http: http)
        nws = NWSClient(http: http)
        bars = BarClient(http: http)
    }

    public func refresh(_ previous: StationSnapshot?, favorite: Favorite, now: Date = .now, force: Bool = false) async -> StationSnapshot {
        // Data for another location or tide station must never be reused.
        let previous = previous.flatMap { $0.station.id == favorite.station.id && $0.place == favorite.place ? $0 : nil }
        var snap = previous ?? StationSnapshot(station: favorite.station, place: favorite.place)
        snap.station = favorite.station
        let st = favorite.station

        func stale(_ d: Date?, _ maxAge: TimeInterval) -> Bool { force || d.map { now.timeIntervalSince($0) > maxAge } ?? true }

        // Sources (zones + nearest buoys) are resolved rarely; overrides always win.
        if stale(snap.sources?.resolvedAt, Self.sourcesMaxAge) || snap.sources?.swellResolved != true || snap.sources?.landResolved != true {
            do {
                snap.sources = try await resolveSources(for: favorite, previous: snap.sources, now: now)
                snap.errors["sources"] = nil
            } catch { snap.errors["sources"] = error.localizedDescription }
        }
        snap.sources = snap.sources.map { applyOverrides(favorite.overrides, to: $0) }
        let sources = snap.sources

        async let tideTask: Result<StationSnapshot.TideData, Error>? =
            stale(previous?.tide?.fetchedAt, Self.tideMaxAge) ? capture { try await loadTide(st, now: now) } : nil
        async let buoyTask: Result<StationSnapshot.BuoyData, Error>? =
            stale(previous?.buoy?.fetchedAt, Self.buoyMaxAge) || Self.lacksHistory(previous?.buoy) ? capture { try await loadBuoys(sources, now: now) } : nil
        async let warnTask: Result<StationSnapshot.WarningsData, Error>? =
            stale(previous?.warnings?.fetchedAt, Self.warningsMaxAge) ? capture { try await loadWarnings(favorite, sources: sources, now: now) } : nil
        let zoneChanged = previous?.forecast?.marine?.zone != sources?.marineZone?.uppercased()
        async let forecastTask: Result<StationSnapshot.ForecastData, Error>? =
            stale(previous?.forecast?.fetchedAt, Self.forecastMaxAge) || zoneChanged ? capture { try await loadForecast(sources, now: now) } : nil

        let point = Self.seaForecastPoint(sources, favorite: favorite)
        let pointChanged = previous?.seaForecast.map { abs($0.latitude - point.0) > 0.001 || abs($0.longitude - point.1) > 0.001 } ?? true
        let previousGrid = pointChanged ? nil : previous?.seaForecast?.gridURL
        async let seaTask: Result<SeaForecast, Error>? =
            stale(previous?.seaForecast?.fetchedAt, Self.seaForecastMaxAge) || pointChanged
                ? capture { try await loadSeaForecast(latitude: point.0, longitude: point.1, gridURL: previousGrid, now: now) } : nil

        apply(await tideTask, to: &snap.tide, key: "tide", errors: &snap.errors)
        apply(await seaTask, to: &snap.seaForecast, key: "seaForecast", errors: &snap.errors)
        apply(await buoyTask, to: &snap.buoy, key: "buoy", errors: &snap.errors)
        apply(await warnTask, to: &snap.warnings, key: "warnings", errors: &snap.errors)
        apply(await forecastTask, to: &snap.forecast, key: "forecast", errors: &snap.errors)
        return snap
    }

    private func capture<T: Sendable>(_ op: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await op()) } catch { return .failure(error) }
    }

    private func apply<T>(_ r: Result<T, Error>?, to slot: inout T?, key: String, errors: inout [String: String]) {
        switch r {
        case .success(let v): slot = v; errors[key] = nil
        case .failure(let e): errors[key] = e.localizedDescription
        case nil: break
        }
    }

    // MARK: Tides

    public func loadTide(_ station: TideStation, now: Date) async throws -> StationSnapshot.TideData {
        let from = now - 86400
        let searchEnd = now + Double(MinusTideFinder.searchDays) * 86400
        async let eventsTask = coops.events(station: station.id, from: from, to: searchEnd)

        // Reference stations: official 6-minute curve. Subordinate stations: interpolate the hi/lo.
        var fullCurve: TideCurve
        let events = try await eventsTask
        if station.isReference, let pts = try? await coops.sixMinute(station: station.id, from: from, to: searchEnd), !pts.isEmpty {
            fullCurve = TideCurve(points: pts)
        } else {
            fullCurve = TideCurve(events: events)
        }

        let minus = MinusTideFinder.find(
            in: fullCurve, latitude: station.latitude, longitude: station.longitude,
            from: now, until: searchEnd
        )
        return .init(
            fetchedAt: now,
            events: events.filter { $0.time <= now + 15 * 86400 },
            curve: fullCurve.slice(from: now - 6 * 3600, to: now + 48 * 3600),
            minusTides: Array(minus.prefix(10)),
            minusTideSearchEnd: searchEnd
        )
    }

    // MARK: Sources

    public func resolveSources(for favorite: Favorite, previous: StationSnapshot.ResolvedSources?, now: Date) async throws -> StationSnapshot.ResolvedSources {
        let lat = favorite.latitude, lon = favorite.longitude
        let o = favorite.overrides
        async let marine = o.marineZone != nil ? o.marineZone : (try? await nws.marineZone(latitude: lat, longitude: lon)) ?? previous?.marineZone
        async let shore = o.shoreZone != nil ? o.shoreZone : (try? await nws.shoreZone(latitude: lat, longitude: lon)) ?? previous?.shoreZone

        async let county = (try? await nws.landZone(type: "county", latitude: lat, longitude: lon)) ?? previous?.county
        async let fire = (try? await nws.landZone(type: "fire", latitude: lat, longitude: lon)) ?? previous?.fireZone

        let stations = try await ndbc.activeStations()
        let candidates = stations.nearest(toLatitude: lat, longitude: lon, withinNM: Self.buoySearchRadiusNM, limit: 10)

        var wave: (BuoyStation, Double)?
        var wind: (BuoyStation, Double)?
        for (b, d) in candidates where wave == nil || wind == nil {
            guard let obs = try? await ndbc.observations(station: b.id) else { continue }
            func recent(_ r: BuoyReading?) -> Bool { r.map { now.timeIntervalSince($0.time) <= Self.buoyRecency } ?? false }
            if wave == nil, let p = obs.wavePair, now.timeIntervalSince(p.time) <= Self.buoyRecency { wave = (b, d) }
            if wind == nil, recent(obs.latest["WSPD"]) || recent(obs.latest["GST"]) { wind = (b, d) }
        }

        // Nearest buoy whose .spec has recent swell height and period (not every wave buoy splits swell out).
        var swell: (BuoyStation, Double)?
        for (b, d) in candidates {
            guard let spec = try? await ndbc.spectral(station: b.id), let idx = spec.swellRunUpIndex,
                  let t = idx.time, now.timeIntervalSince(t) <= Self.buoyRecency else { continue }
            swell = (b, d)
            break
        }

        var r = StationSnapshot.ResolvedSources(
            resolvedAt: now,
            marineZone: await marine, shoreZone: await shore,
            waveBuoy: wave?.0 ?? previous?.waveBuoy, waveBuoyDistanceNM: wave?.1 ?? previous?.waveBuoyDistanceNM,
            windBuoy: wind?.0 ?? previous?.windBuoy, windBuoyDistanceNM: wind?.1 ?? previous?.windBuoyDistanceNM,
            swellBuoy: swell?.0 ?? previous?.swellBuoy, swellBuoyDistanceNM: swell?.1 ?? previous?.swellBuoyDistanceNM,
            swellResolved: true,
            county: await county, fireZone: await fire, landResolved: true
        )
        // Resolve overridden buoy IDs to real stations for names/distances.
        for (id, isWave) in [(o.waveBuoyID, true), (o.windBuoyID, false)] {
            guard let id = id?.uppercased(), let b = stations.first(where: { $0.id.uppercased() == id }) else { continue }
            let d = Geo.distanceNM(lat1: lat, lon1: lon, lat2: b.latitude, lon2: b.longitude)
            if isWave { r.waveBuoy = b; r.waveBuoyDistanceNM = d } else { r.windBuoy = b; r.windBuoyDistanceNM = d }
        }
        return r
    }

    private func applyOverrides(_ o: SourceOverrides, to s: StationSnapshot.ResolvedSources) -> StationSnapshot.ResolvedSources {
        var s = s
        if let z = o.marineZone { s.marineZone = z }
        if let z = o.shoreZone { s.shoreZone = z }
        if let id = o.waveBuoyID, s.waveBuoy?.id.uppercased() != id.uppercased() {
            s.waveBuoy = BuoyStation(id: id.uppercased(), name: id.uppercased(), latitude: 0, longitude: 0, type: "")
            s.waveBuoyDistanceNM = nil
        }
        if let id = o.windBuoyID, s.windBuoy?.id.uppercased() != id.uppercased() {
            s.windBuoy = BuoyStation(id: id.uppercased(), name: id.uppercased(), latitude: 0, longitude: 0, type: "")
            s.windBuoyDistanceNM = nil
        }
        return s
    }

    // MARK: Buoys

    public func loadBuoys(_ sources: StationSnapshot.ResolvedSources?, now: Date) async throws -> StationSnapshot.BuoyData {
        guard let sources, sources.waveBuoy != nil || sources.windBuoy != nil else {
            throw TideKitError.api("No buoy found within \(Int(Self.buoySearchRadiusNM)) nm")
        }
        var waves: BuoyObservations?
        var wind: BuoyObservations?
        if let w = sources.waveBuoy {
            var obs = try await ndbc.observations(station: w.id)
            if let spec = try? await ndbc.spectral(station: w.id) { obs = obs.merging(spec) }
            waves = obs
        }
        if let w = sources.windBuoy {
            wind = w.id == sources.waveBuoy?.id ? waves : try await ndbc.observations(station: w.id)
            // 10 m / 20 m wind speeds for the Sea widget. Not every station has them.
            if let derived = try? await ndbc.derived(station: w.id) {
                wind = wind?.merging(derived)
                if w.id == sources.waveBuoy?.id { waves = wind }
            }
        }
        // Swell for the run-up index: reuse the wave buoy's data when it is the swell buoy. A failure here
        // only costs the swell index, so it doesn't fail the whole buoy refresh.
        var swell: BuoyObservations?
        if let s = sources.swellBuoy {
            swell = s.id == sources.waveBuoy?.id ? waves : try? await ndbc.spectral(station: s.id)
        }
        return .init(
            fetchedAt: now,
            waveStation: sources.waveBuoy, waveDistanceNM: sources.waveBuoyDistanceNM,
            windStation: sources.windBuoy, windDistanceNM: sources.windBuoyDistanceNM,
            waves: waves, wind: wind,
            swellStation: sources.swellBuoy, swellDistanceNM: sources.swellBuoyDistanceNM, swell: swell
        )
    }

    // MARK: Warnings

    public func loadWarnings(_ favorite: Favorite, sources: StationSnapshot.ResolvedSources?, now: Date) async throws -> StationSnapshot.WarningsData {
        async let alertsTask = nws.activeAlerts(zones: sources?.alertZones ?? [])
        async let barTask = try? bars.nearestReport(latitude: favorite.latitude, longitude: favorite.longitude)
        let alerts = try await alertsTask
        let bar = await barTask
        return .init(fetchedAt: now, items: WarningRanker.warnings(alerts: alerts.filter { $0.isIn(sources?.widgetZones ?? []) }, bar: bar ?? nil, now: now), bar: bar ?? nil, alerts: alerts)
    }

    // MARK: Forecast

    /// Buoy data saved by builds before the Sea widget has no history; fetch again instead of waiting 30 min.
    static func lacksHistory(_ b: StationSnapshot.BuoyData?) -> Bool {
        guard let b else { return false }
        return (b.waves != nil && b.waves?.history == nil) || (b.wind != nil && b.wind?.history == nil)
    }

    /// The wave buoy's position (forecasts there compare like with like), else the location's.
    static func seaForecastPoint(_ sources: StationSnapshot.ResolvedSources?, favorite: Favorite) -> (Double, Double) {
        if let b = sources?.waveBuoy, b.latitude != 0 || b.longitude != 0 { return (b.latitude, b.longitude) }
        return (favorite.latitude, favorite.longitude)
    }

    public func loadSeaForecast(latitude: Double, longitude: Double, gridURL: String?, now: Date) async throws -> SeaForecast {
        let grid: String
        if let gridURL { grid = gridURL } else { grid = try await nws.gridURL(latitude: latitude, longitude: longitude) }
        return try await nws.seaForecast(gridURL: grid, latitude: latitude, longitude: longitude, now: now)
    }

    public func loadForecast(_ sources: StationSnapshot.ResolvedSources?, now: Date) async throws -> StationSnapshot.ForecastData {
        guard let zone = sources?.marineZone else { throw TideKitError.api("No marine zone") }
        return .init(fetchedAt: now, marine: try await nws.zoneForecast(zone: zone))
    }
}
