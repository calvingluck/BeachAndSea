import Foundation

/// Refreshes a `StationSnapshot` piece by piece. Each source can fail independently;
/// the previous data for that piece is kept and the error recorded.
public struct SnapshotLoader: Sendable {
    public var coops: COOPSClient
    public var ndbc: NDBCClient
    public var nws: NWSClient
    public var bars: BarClient
    /// GFS pressure and WaveWatch III swell forecasts (NOAA models via ERDDAP).
    public var models: ModelForecastClient

    public static let tideMaxAge: TimeInterval = 12 * 3600
    public static let buoyMaxAge: TimeInterval = 30 * 60
    public static let warningsMaxAge: TimeInterval = 30 * 60
    public static let forecastMaxAge: TimeInterval = 30 * 60
    /// The airport's current weather ("Beach" row): every 30 minutes, and when a location is opened, unless just checked.
    public static let weatherMaxAge: TimeInterval = 30 * 60, openedWeatherMaxAge: TimeInterval = 60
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
        models = ModelForecastClient(http: http)
    }

    /// `weatherMaxAge`: also refreshes the airport's current weather when it's older; the widgets don't show it.
    public func refresh(_ previous: StationSnapshot?, favorite: Favorite, now: Date = .now, force: Bool = false, weatherMaxAge: TimeInterval? = nil) async -> StationSnapshot {
        // Data for another location or tide station must never be reused.
        let previous = previous.flatMap { $0.station.id == favorite.station.id && $0.place == favorite.place ? $0 : nil }
        var snap = previous ?? StationSnapshot(station: favorite.station, place: favorite.place)
        snap.station = favorite.station
        let started = Date()
        var fetched: [String] = []
        let st = favorite.station

        func stale(_ d: Date?, _ maxAge: TimeInterval) -> Bool { force || d.map { now.timeIntervalSince($0) > maxAge } ?? true }

        // Sources (zones + nearest buoys) are resolved rarely; overrides always win.
        if stale(snap.sources?.resolvedAt, Self.sourcesMaxAge) || snap.sources?.swellResolved != true || snap.sources?.landResolved != true {
            do {
                snap.sources = try await resolveSources(for: favorite, previous: snap.sources, now: now)
                snap.errors["sources"] = nil
                fetched.append("sources")
            } catch { snap.errors["sources"] = error.localizedDescription; fetched.append("sources") }
        }
        snap.sources = snap.sources.map { applyOverrides(favorite.overrides, to: $0) }
        let sources = snap.sources

        async let tideTask: Result<StationSnapshot.TideData, Error>? =
            stale(previous?.tide?.fetchedAt, Self.tideMaxAge) || previous?.tide?.extremes?.contains { $0.kind == .low } != true ? capture { try await loadTide(st, now: now) } : nil
        async let buoyTask: Result<StationSnapshot.BuoyData, Error>? =
            stale(previous?.buoy?.fetchedAt, Self.buoyMaxAge) || Self.lacksHistory(previous?.buoy) ? capture { try await loadBuoys(sources, now: now) } : nil
        async let warnTask: Result<StationSnapshot.WarningsData, Error>? =
            stale(previous?.warnings?.fetchedAt, Self.warningsMaxAge) ? capture { try await loadWarnings(favorite, sources: sources, now: now) } : nil
        let zoneChanged = previous?.forecast?.marine?.zone != sources?.marineZone?.uppercased()
        async let forecastTask: Result<StationSnapshot.ForecastData, Error>? =
            stale(previous?.forecast?.fetchedAt, Self.forecastMaxAge) || zoneChanged
                ? capture { try await loadForecast(sources, favorite: favorite, now: now, previous: previous?.forecast) } : nil

        let point = Self.seaForecastPoint(sources, favorite: favorite)
        let pointChanged = previous?.seaForecast.map { abs($0.latitude - point.0) > 0.001 || abs($0.longitude - point.1) > 0.001 } ?? true
        let previousGrid = pointChanged ? nil : previous?.seaForecast?.gridURL
        let seaDue = stale(previous?.seaForecast?.fetchedAt, Self.seaForecastMaxAge) || pointChanged
        // The hourly sea forecast brings the airport's weather too.
        let oldWeather = seaDue ? nil : previous?.seaForecast?.observed
        async let weatherTask: ObservedWeather? = Self.weather(oldWeather, maxAge: weatherMaxAge, nws: nws, now: now)
        async let seaTask: Result<SeaForecast, Error>? =
            seaDue
                ? capture { try await loadSeaForecast(latitude: point.0, longitude: point.1, gridURL: previousGrid, now: now,
                                                      beach: (favorite.latitude, favorite.longitude),
                                                      previous: pointChanged ? nil : previous?.seaForecast) } : nil

        apply(await tideTask, to: &snap.tide, key: "tide", errors: &snap.errors, fetched: &fetched)
        apply(await seaTask, to: &snap.seaForecast, key: "seaForecast", errors: &snap.errors, fetched: &fetched)
        if let w = await weatherTask { snap.seaForecast?.observed = w; fetched.append("weather") }
        apply(await buoyTask, to: &snap.buoy, key: "buoy", errors: &snap.errors, fetched: &fetched)
        apply(await warnTask, to: &snap.warnings, key: "warnings", errors: &snap.errors, fetched: &fetched)
        apply(await forecastTask, to: &snap.forecast, key: "forecast", errors: &snap.errors, fetched: &fetched)
        DiagnosticLog.log(Self.logLine(DiagnosticLog.label(for: favorite.id), fetched: fetched, errors: snap.errors, seconds: Date().timeIntervalSince(started)))
        return snap
    }

    /// Nil when it isn't due or can't be reached: the last readings stay until they're 2 hours old.
    static func weather(_ old: ObservedWeather?, maxAge: TimeInterval?, nws: NWSClient, now: Date) async -> ObservedWeather? {
        guard let old, let maxAge, old.checkedAt.map({ now.timeIntervalSince($0) > maxAge }) ?? true else { return nil }
        return await within(extrasDeadline) { try? await nws.latestWeather(old, now: now) } ?? nil
    }

    /// "Refresh Lincoln City, OR: tide, buoy in 2.8 s; failed: forecast (HTTP 503)".
    static func logLine(_ name: String, fetched: [String], errors: [String: String], seconds: TimeInterval) -> String {
        var line = "Refresh \(name): " + (fetched.isEmpty ? "nothing due" : fetched.joined(separator: ", ")) + String(format: " in %.1f s", seconds)
        let failed = fetched.compactMap { k in errors[k].map { "\(k) (\($0))" } }
        if !failed.isEmpty { line += "; failed: " + failed.joined(separator: ", ") }
        return line
    }

    private func capture<T: Sendable>(_ op: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await op()) } catch { return .failure(error) }
    }

    private func apply<T>(_ r: Result<T, Error>?, to slot: inout T?, key: String, errors: inout [String: String], fetched: inout [String]) {
        if r != nil { fetched.append(key) }
        switch r {
        case .success(let v): slot = v; errors[key] = nil
        case .failure(let e): errors[key] = e.localizedDescription
        case nil: break
        }
    }

    // MARK: Tides

    public func loadTide(_ station: TideStation, now: Date) async throws -> StationSnapshot.TideData {
        // Two days back: the Beach graph shows 24 h of tide behind "now", and tides refresh every 12 h.
        let from = now - 2 * 86400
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
            curve: fullCurve.slice(from: now - 36 * 3600, to: now + 48 * 3600),
            minusTides: Array(minus.prefix(10)),
            minusTideSearchEnd: searchEnd,
            extremes: TideLists.extremes(events, now: now)
        )
    }

    // MARK: Sources

    enum WindReport { case none, either, both }

    /// A wind buoy with gusts is preferred only when it's at most this much farther than the nearest with wind
    /// alone (code review, session 13: otherwise one 100+ nm away could win over a local one).
    static let gustBuoyMargin = 20.0

    /// Whether a buoy has recent wind speed and gusts, only one of them, or neither.
    static func windReport(_ obs: BuoyObservations, now: Date) -> WindReport {
        func recent(_ r: BuoyReading?) -> Bool { r.map { now.timeIntervalSince($0.time) <= buoyRecency } ?? false }
        let speed = recent(obs.latest["WSPD"]), gust = recent(obs.latest["GST"])
        return speed && gust ? .both : speed || gust ? .either : .none
    }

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
        // The wind buoy: the nearest reporting both wind speed and gusts (session 13: 46097 off Newport has no
        // gusts), so all its wind readings come from the buoy whose ID is shown; else the nearest with either.
        var wind: (BuoyStation, Double)?
        var windEither: (BuoyStation, Double)?
        for (b, d) in candidates where wave == nil || (wind == nil && d <= (windEither?.1 ?? .infinity) + Self.gustBuoyMargin) {
            guard let obs = try? await ndbc.observations(station: b.id) else { continue }
            if wave == nil, let p = obs.wavePair, now.timeIntervalSince(p.time) <= Self.buoyRecency { wave = (b, d) }
            switch Self.windReport(obs, now: now) {
            case .both: if wind == nil, d <= (windEither?.1 ?? .infinity) + Self.gustBuoyMargin { wind = (b, d) }
            case .either: if windEither == nil { windEither = (b, d) }
            case .none: break
            }
        }
        wind = wind ?? windEither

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

    public func loadSeaForecast(latitude: Double, longitude: Double, gridURL: String?, now: Date,
                                beach: (Double, Double)? = nil, previous: SeaForecast? = nil) async throws -> SeaForecast {
        let grid: String
        if let gridURL { grid = gridURL } else { grid = try await nws.gridURL(latitude: latitude, longitude: longitude) }
        var f = try await nws.seaForecast(gridURL: grid, latitude: latitude, longitude: longitude, now: now)
        // Pressure (GFS) and swell (WaveWatch III) forecasts; either failing only costs that line. Each gets
        // `extrasDeadline`, so a slow server can't hold up the refresh (code review, session 13); a missing one
        // keeps the previous copy.
        let models = self.models, nws = self.nws
        async let pres = Self.within(Self.extrasDeadline) {
            try? await models.pressure(latitude: latitude, longitude: longitude, from: now - 3 * 3600, to: now + 27 * 3600)
        }
        async let swell = Self.within(Self.extrasDeadline) {
            try? await models.swell(latitude: latitude, longitude: longitude, from: now - 3600, to: now + 26 * 3600)
        }
        // Past rain and fog at the nearest airport to the beach.
        async let observed = Self.within(Self.extrasDeadline) {
            beach == nil ? nil : try? await nws.observedWeather(latitude: beach!.0, longitude: beach!.1, since: now - 25 * 3600)
        }
        if let p = await pres ?? nil, !p.isEmpty { f.spans["pressure"] = p }
        f.observed = await observed ?? nil ?? previous?.observed
        if let s = await swell ?? nil { for (k, v) in s where !v.isEmpty { f.spans[k] = v } }
        for (k, v) in previous?.spans ?? [:] where (k == "pressure" || k.hasPrefix("W3")) && f.spans[k] == nil { f.spans[k] = v }
        return f
    }

    /// The marine zone forecast and the beach's 7-day forecast; fails only if both do.
    static let extrasDeadline: TimeInterval = 8

    /// `work`'s result, or nil when it takes longer than `seconds` (then it's cancelled).
    static func within<T: Sendable>(_ seconds: TimeInterval, _ work: @escaping @Sendable () async -> T?) async -> T?? {
        await withTaskGroup(of: T??.self) { g in
            g.addTask { .some(await work()) }
            g.addTask { try? await Task.sleep(for: .seconds(seconds)); return nil }
            let first = await g.next() ?? nil
            g.cancelAll()
            return first
        }
    }

    /// When one of the two fails, its previous copy is kept (code review, session 13: it was erased).
    public func loadForecast(_ sources: StationSnapshot.ResolvedSources?, favorite: Favorite, now: Date,
                             previous: StationSnapshot.ForecastData? = nil) async throws -> StationSnapshot.ForecastData {
        async let marineTask: Result<ZoneForecast, Error> = capture {
            guard let zone = sources?.marineZone else { throw TideKitError.api("No marine zone") }
            return try await nws.zoneForecast(zone: zone)
        }
        async let beachTask: Result<PointForecast, Error> = capture {
            try await nws.pointForecast(latitude: favorite.latitude, longitude: favorite.longitude)
        }
        let marine = await marineTask, beach = await beachTask
        if case .failure(let e) = marine, case .failure = beach { throw e }
        let oldMarine = previous?.marine.flatMap { $0.zone == sources?.marineZone?.uppercased() ? $0 : nil }
        return .init(fetchedAt: now, marine: (try? marine.get()) ?? oldMarine, beach: (try? beach.get()) ?? previous?.beach)
    }
}
