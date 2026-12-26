import Foundation

/// User-chosen overrides for a favorite station's data sources. Nil = automatic.
public struct SourceOverrides: Codable, Hashable, Sendable {
    public var waveBuoyID: String?
    public var windBuoyID: String?
    public var marineZone: String?
    public var shoreZone: String?

    public init(waveBuoyID: String? = nil, windBuoyID: String? = nil, marineZone: String? = nil, shoreZone: String? = nil) {
        self.waveBuoyID = waveBuoyID
        self.windBuoyID = windBuoyID
        self.marineZone = marineZone
        self.shoreZone = shoreZone
    }
}

/// The beach a favorite was created for. Only the beach is stored, never the user's own position.
public struct Place: Codable, Hashable, Sendable {
    /// Keys the snapshot, run-up log and widget configuration. Favorites upgraded from the old
    /// station-only kind keep their tide station's ID here so those carry over.
    public var id: String
    public var name: String
    public var latitude: Double
    public var longitude: Double

    public init(id: String, name: String, latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct Favorite: Codable, Hashable, Sendable, Identifiable {
    public var station: TideStation
    public var overrides: SourceOverrides
    /// Nil for favorites saved before locations existed; those use the tide station's position.
    public var place: Place?
    public var id: String { place?.id ?? station.id }
    public var displayName: String { place?.name ?? station.displayName }
    /// The point that buoys, zones and bars are chosen by distance from.
    public var latitude: Double { place?.latitude ?? station.latitude }
    public var longitude: Double { place?.longitude ?? station.longitude }

    public init(station: TideStation, overrides: SourceOverrides = .init(), place: Place? = nil) {
        self.station = station
        self.overrides = overrides
        self.place = place
    }
}

/// Everything a widget needs for one station, cached on disk and refreshed piecewise.
public struct StationSnapshot: Codable, Sendable {
    public var station: TideStation
    public var place: Place?
    /// Matches `Favorite.id`.
    public var key: String { place?.id ?? station.id }
    public var tide: TideData?
    public var buoy: BuoyData?
    public var warnings: WarningsData?
    /// Marine zone text forecast (app only; the widgets don't show it).
    public var forecast: ForecastData?
    /// Gridded wave/wind/temperature forecast at the wave buoy, for the Sea widget's graphs.
    public var seaForecast: SeaForecast?
    public var sources: ResolvedSources?
    public var errors: [String: String] = [:]

    public init(station: TideStation, place: Place? = nil) {
        self.station = station
        self.place = place
    }

    public struct TideData: Codable, Sendable {
        public var fetchedAt: Date
        /// Highs/lows from yesterday through ~2 weeks out.
        public var events: [TideEvent]
        /// −36 h … +48 h, 6-minute resolution (older snapshots: −6 h).
        public var curve: TideCurve
        /// Daylight minus tides found in the 3-month search, soonest first.
        public var minusTides: [MinusTideOpportunity]
        public var minusTideSearchEnd: Date
        /// The low tides below −2 ft and the highest tides in the same search (`TideLists`; 1.1, nil in older snapshots).
        public var extremes: [TideEvent]?

        public init(fetchedAt: Date, events: [TideEvent], curve: TideCurve, minusTides: [MinusTideOpportunity], minusTideSearchEnd: Date, extremes: [TideEvent]? = nil) {
            self.extremes = extremes
            self.fetchedAt = fetchedAt
            self.events = events
            self.curve = curve
            self.minusTides = minusTides
            self.minusTideSearchEnd = minusTideSearchEnd
        }
    }

    public struct BuoyData: Codable, Sendable {
        public var fetchedAt: Date
        public var waveStation: BuoyStation?
        public var waveDistanceNM: Double?
        public var windStation: BuoyStation?
        public var windDistanceNM: Double?
        public var waves: BuoyObservations?
        public var wind: BuoyObservations?
        /// Nearest buoy reporting swell height/period (.spec SwH/SwP), for the run-up index.
        /// Often the wave buoy itself; some wave buoys (e.g. 46097) don't split swell from wind waves.
        public var swellStation: BuoyStation?
        public var swellDistanceNM: Double?
        public var swell: BuoyObservations?
        public var seaState: SeaState { SeaState(observations: waves) }

        public init(fetchedAt: Date, waveStation: BuoyStation?, waveDistanceNM: Double?, windStation: BuoyStation?, windDistanceNM: Double?, waves: BuoyObservations?, wind: BuoyObservations?,
                    swellStation: BuoyStation? = nil, swellDistanceNM: Double? = nil, swell: BuoyObservations? = nil) {
            self.swellStation = swellStation
            self.swellDistanceNM = swellDistanceNM
            self.swell = swell
            self.fetchedAt = fetchedAt
            self.waveStation = waveStation
            self.waveDistanceNM = waveDistanceNM
            self.windStation = windStation
            self.windDistanceNM = windDistanceNM
            self.waves = waves
            self.wind = wind
        }
    }

    public struct WarningsData: Codable, Sendable {
        public var fetchedAt: Date
        /// Beach-safety warnings shown on the widgets.
        public var items: [BeachWarning]
        public var bar: BarReport?
        /// Every active NWS alert for the shore and marine zones, including ones the widgets ignore
        /// (Small Craft Advisory, Hazardous Seas…). Optional so older cached snapshots still decode.
        public var alerts: [NWSAlert]?

        public init(fetchedAt: Date, items: [BeachWarning], bar: BarReport?, alerts: [NWSAlert]? = nil) {
            self.fetchedAt = fetchedAt
            self.items = items
            self.bar = bar
            self.alerts = alerts
        }
    }

    public struct ForecastData: Codable, Sendable {
        public var fetchedAt: Date
        public var marine: ZoneForecast?
        /// NWS 7-day forecast at the location (session 7; nil in older snapshots).
        public var beach: PointForecast?

        public init(fetchedAt: Date, marine: ZoneForecast?, beach: PointForecast? = nil) {
            self.fetchedAt = fetchedAt
            self.marine = marine
            self.beach = beach
        }
    }

    public struct ResolvedSources: Codable, Sendable {
        public var resolvedAt: Date
        public var marineZone: String?
        public var shoreZone: String?
        public var waveBuoy: BuoyStation?
        public var waveBuoyDistanceNM: Double?
        public var windBuoy: BuoyStation?
        public var windBuoyDistanceNM: Double?
        public var swellBuoy: BuoyStation?
        public var swellBuoyDistanceNM: Double?
        /// Nil in snapshots cached before the swell lookup existed; forces one re-resolve.
        public var swellResolved: Bool?
        /// Extra alert areas, shown only in the app.
        public var county: String?
        public var fireZone: String?
        /// Nil in snapshots cached before county and fire alerts existed; forces one re-resolve.
        public var landResolved: Bool?

        /// Zones whose alerts can appear on the widgets.
        public var widgetZones: [String] { [shoreZone, marineZone].compactMap { $0?.uppercased() } }
        public var alertZones: [String] {
            [shoreZone, marineZone, county, fireZone].compactMap { $0?.uppercased() }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        }
    }
}

public extension StationSnapshot {
    /// Point-in-time view used by every widget size.
    struct Display: Sendable {
        public var stationName: String
        public var date: Date
        public var height: Double?
        public var rising: Bool?
        public var nextEvents: [TideEvent]
        public var curve: TideCurve?
        public var seaState: SeaState
        public var waves: BuoyObservations?
        public var wind: BuoyObservations?
        /// The swell buoy's readings (often the wave buoy's), for the run-up index.
        public var swell: BuoyObservations? = nil
        public var waveStation: BuoyStation?
        public var windStation: BuoyStation?
        public var warnings: [BeachWarning]
        public var bar: BarReport?
        public var minusTide: MinusTideOpportunity?
        public var minusTideSearchEnd: Date?
        public var tideIsInterpolated: Bool
        public var hasTideData: Bool
        public var seaForecast: SeaForecast? = nil
        /// Active alerts the widgets don't show; read aloud after the widget warnings.
        public var otherAlerts: [NWSAlert] = []

        func with(swell: BuoyObservations?) -> Display {
            var copy = self
            copy.swell = swell
            return copy
        }

        /// Warnings take the minus-tide slot: no point planning tide pools if the beach isn't safe.
        public var showMinusTide: Bool { warnings.isEmpty }

        public static let staleAfter: TimeInterval = 3 * 3600
        public func isStale(_ t: Date?) -> Bool { t.map { date.timeIntervalSince($0) > Self.staleAfter } ?? true }
    }

    func display(at date: Date) -> Display {
        let curve = tide?.curve
        let live = warnings?.items.filter { ($0.end ?? .distantFuture) > date } ?? []
        return Display(
            stationName: place?.name ?? station.name,
            date: date,
            height: curve?.height(at: date),
            rising: curve?.isRising(at: date),
            nextEvents: tide?.events.upcoming(after: date, limit: 6) ?? [],
            curve: curve,
            seaState: buoy?.seaState ?? SeaState(waveHeightFeet: nil, dominantPeriod: nil),
            waves: buoy?.waves,
            wind: buoy?.wind,
            waveStation: buoy?.waveStation,
            windStation: buoy?.windStation,
            warnings: live,
            bar: warnings?.bar,
            minusTide: tide?.minusTides.first { $0.daylightEnd > date },
            minusTideSearchEnd: tide?.minusTideSearchEnd,
            tideIsInterpolated: curve?.isInterpolated ?? false,
            hasTideData: tide != nil,
            seaForecast: seaForecast,
            otherAlerts: otherAlerts(now: date)
        ).with(swell: buoy?.swell)
    }
}

/// What a Sea widget graphs. Large sizes show all three.
public enum SeaGraph: String, CaseIterable, Sendable {
    case waves, wind, weather

    public var title: String {
        switch self {
        case .waves: "Waves"
        case .wind: "Wind"
        case .weather: "Weather"
        }
    }
}

public extension StationSnapshot {
    /// The widget warning type of an alert, or nil if the widgets don't count it.
    func widgetKind(_ a: NWSAlert) -> BeachWarning.Kind? {
        a.isIn(sources?.widgetZones ?? []) ? BeachWarning.Kind.from(alert: a) : nil
    }

    /// Widget (beach-safety) alerts first in widget priority order, then the rest by type and start time.
    func ordered(_ alerts: [NWSAlert], now: Date = .now) -> [NWSAlert] {
        alerts
            .filter { ($0.ends ?? .distantFuture) > now }
            .sorted { a, b in
                let ka = widgetKind(a)?.priority ?? Int.max, kb = widgetKind(b)?.priority ?? Int.max
                if ka != kb { return ka < kb }
                if ka == Int.max, a.typeRank != b.typeRank { return a.typeRank < b.typeRank }
                return (a.onset ?? .distantPast) < (b.onset ?? .distantPast)
            }
    }

    /// Active alerts the widgets don't show (Small Craft Advisory, county and fire-zone alerts…).
    /// The spoken summaries read these too, so nobody has to open the app to hear them.
    func otherAlerts(now: Date) -> [NWSAlert] {
        ordered(warnings?.alerts ?? [], now: now).filter { widgetKind($0) == nil }
    }
}
