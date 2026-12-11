import Foundation

// MARK: - Tide stations & predictions

public struct TideStation: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var state: String
    public var latitude: Double
    public var longitude: Double
    /// Reference ("R") stations publish 6-minute predictions; subordinate ("S") stations only publish highs/lows.
    public var isReference: Bool

    public init(id: String, name: String, state: String, latitude: Double, longitude: Double, isReference: Bool) {
        self.id = id
        self.name = name
        self.state = state
        self.latitude = latitude
        self.longitude = longitude
        self.isReference = isReference
    }

    public var displayName: String { state.isEmpty ? name : "\(name), \(state)" }
}

public struct TideEvent: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case high = "H", low = "L" }
    public var time: Date
    /// Feet relative to MLLW.
    public var height: Double
    public var kind: Kind

    public init(time: Date, height: Double, kind: Kind) {
        self.time = time
        self.height = height
        self.kind = kind
    }
}

public struct TidePoint: Codable, Hashable, Sendable {
    public var time: Date
    /// Feet relative to MLLW.
    public var height: Double

    public init(time: Date, height: Double) {
        self.time = time
        self.height = height
    }
}

/// A stretch of time when the tide is at or below the minus-tide threshold while the sun is up.
public struct MinusTideOpportunity: Codable, Hashable, Sendable {
    /// Lowest point of the whole below-threshold run (may be before sunrise).
    public var lowTime: Date
    public var lowHeight: Double
    /// When the tide is at/below the threshold.
    public var belowStart: Date
    public var belowEnd: Date
    /// Part of the below-threshold run with the sun above the horizon.
    public var daylightStart: Date
    public var daylightEnd: Date
    /// The lowest point while the sun is up (nil in snapshots saved before session 7).
    public var daylightLowTime: Date?
    public var daylightLowHeight: Double?

    /// The lowest tide with the sun up: "Ideal tides will be −2.2 ft during daylight hours on …".
    public var bestTime: Date { daylightLowTime ?? min(max(lowTime, daylightStart), daylightEnd) }
    public var bestHeight: Double { daylightLowHeight ?? lowHeight }

    public init(lowTime: Date, lowHeight: Double, belowStart: Date, belowEnd: Date, daylightStart: Date, daylightEnd: Date,
                daylightLowTime: Date? = nil, daylightLowHeight: Double? = nil) {
        self.daylightLowTime = daylightLowTime
        self.daylightLowHeight = daylightLowHeight
        self.lowTime = lowTime
        self.lowHeight = lowHeight
        self.belowStart = belowStart
        self.belowEnd = belowEnd
        self.daylightStart = daylightStart
        self.daylightEnd = daylightEnd
    }
}

// MARK: - Buoys

public struct BuoyStation: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var latitude: Double
    public var longitude: Double
    public var type: String

    public init(id: String, name: String, latitude: Double, longitude: Double, type: String) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.type = type
    }
}

public struct BuoyReading: Codable, Hashable, Sendable {
    public var value: Double
    public var time: Date

    public init(value: Double, time: Date) {
        self.value = value
        self.time = time
    }
}

public struct BuoyTextReading: Codable, Hashable, Sendable {
    public var value: String
    public var time: Date

    public init(value: String, time: Date) {
        self.value = value
        self.time = time
    }
}

/// Most recent value of every reported field of an NDBC realtime2 file, in NDBC's native units
/// (m, m/s, degC, hPa, sec, degT, nmi). Use the accessors on `BuoyObservations` for display units.
public struct BuoyObservations: Codable, Hashable, Sendable {
    public var stationID: String
    public var latest: [String: BuoyReading]
    public var latestText: [String: BuoyTextReading]
    /// WVHT and DPD taken from the same row, so the roughness ratio isn't mixing observations.
    public var wavePair: WavePair?
    /// Up to 48 hours of the graphed fields (`NDBCParser.historyFields`), oldest first, about one
    /// point per half hour. Nil in snapshots cached before the Sea widget existed.
    public var history: [String: [BuoyReading]]?

    public struct WavePair: Codable, Hashable, Sendable {
        public var heightMeters: Double
        public var dominantPeriod: Double
        public var time: Date

        public init(heightMeters: Double, dominantPeriod: Double, time: Date) {
            self.heightMeters = heightMeters
            self.dominantPeriod = dominantPeriod
            self.time = time
        }
    }

    public init(stationID: String, latest: [String: BuoyReading], latestText: [String: BuoyTextReading] = [:], wavePair: WavePair?,
                history: [String: [BuoyReading]]? = nil) {
        self.stationID = stationID
        self.latest = latest
        self.latestText = latestText
        self.wavePair = wavePair
        self.history = history
    }

    /// Newest observation time of any field.
    public var newestTime: Date? { latest.values.map(\.time).max() }
}

// MARK: - Warnings

public struct NWSAlert: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var event: String
    public var headline: String
    public var nwsHeadline: String?
    public var description: String
    /// "Precautionary/preparedness actions" text.
    public var instruction: String?
    public var severity: String
    public var onset: Date?
    public var ends: Date?
    public var zones: [String]
    /// The NWS event this message belongs to, from its VTEC code ("KPQR.SE.W.0028"): the same across
    /// updates (CON, EXT), which get new ids. Nil for alerts without VTEC and in older snapshots.
    public var eventKey: String?
    /// When NWS sent this message; the newest wins among messages for one event.
    public var sent: Date?

    public init(id: String, event: String, headline: String, nwsHeadline: String?, description: String, instruction: String? = nil, severity: String, onset: Date?, ends: Date?, zones: [String], eventKey: String? = nil, sent: Date? = nil) {
        self.id = id
        self.event = event
        self.headline = headline
        self.nwsHeadline = nwsHeadline
        self.description = description
        self.instruction = instruction
        self.severity = severity
        self.onset = onset
        self.ends = ends
        self.zones = zones
        self.eventKey = eventKey
        self.sent = sent
    }
}

/// NWS 7-day forecast for a point on land (the beach), the "Detailed Forecast" of forecast.weather.gov's
/// MapClick page. Text is NWS's own, in mph and °F.
public struct PointForecast: Codable, Hashable, Sendable {
    /// "Lincoln City, OR": the place NWS names for the point.
    public var place: String?
    public var latitude: Double
    public var longitude: Double
    public var updated: Date?
    public var periods: [ZoneForecast.Period]

    public init(place: String?, latitude: Double, longitude: Double, updated: Date?, periods: [ZoneForecast.Period]) {
        self.place = place
        self.latitude = latitude
        self.longitude = longitude
        self.updated = updated
        self.periods = periods
    }
}

/// NWS zone forecast, e.g. the coastal waters forecast for PZZ253, one entry per period.
public struct ZoneForecast: Codable, Hashable, Sendable {
    public struct Period: Codable, Hashable, Sendable {
        /// "Today", "Tonight", "Tue"…
        public var name: String
        public var text: String

        public init(name: String, text: String) {
            self.name = name
            self.text = text
        }
    }

    public var zone: String
    public var updated: Date?
    public var periods: [Period]

    public init(zone: String, updated: Date?, periods: [Period]) {
        self.zone = zone
        self.updated = updated
        self.periods = periods
    }
}

public struct BarReport: Codable, Hashable, Sendable {
    public var name: String
    public var time: Date?
    public var status: String
    public var restrictions: String
    public var conditions: String
    public var distanceNM: Double?

    public init(name: String, time: Date?, status: String, restrictions: String, conditions: String, distanceNM: Double? = nil) {
        self.name = name
        self.time = time
        self.status = status
        self.restrictions = restrictions
        self.conditions = conditions
        self.distanceNM = distanceNM
    }
}
