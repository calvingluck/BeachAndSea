import Foundation

// The medium Sea widgets' bottom lines: each graph's own alerts and a status word only when there's a
// danger (user-approved, session 6). Alerts by topic; a tsunami belongs to all three.

/// One alert on a topic line: a widget warning or an app-only NWS alert.
public struct TopicAlert: Hashable, Sendable {
    public let severity: AlertSeverity
    public let red: Bool
    /// Mixed case, short ("Gale Warning", "Bar Restricted", "Small Craft Advisory").
    public let label: String
    /// When it starts, if later ("17:39" today, else the weekday); nil if in effect.
    public let start: Date?
}

public extension SeaGraph {
    private static let tsunami: Set<BeachWarning.Kind> = [.tsunamiWarning, .tsunamiAdvisory, .tsunamiWatch]

    /// Widget warning kinds that belong to this graph.
    var warningKinds: Set<BeachWarning.Kind> {
        switch self {
        case .waves: Self.tsunami.union([.sneakerWave, .beachHazards, .highSurfWarning, .highSurfAdvisory, .coastalFloodWarning,
                                         .coastalFloodAdvisory, .coastalFloodWatch, .coastalFloodStatement, .bar, .ripCurrent])
        case .wind: Self.tsunami.union([.hurricaneForceWind, .storm, .gale, .highWind])
        case .weather: Self.tsunami
        }
    }

    /// Whether an app-only NWS alert (by event name) belongs to this graph.
    func includes(event e: String) -> Bool {
        let wave = ["Hazardous Seas", "Rough Bar", "Surf", "Tsunami"].contains { e.contains($0) }
        // "Storm Warning/Watch" only as the marine wind alert: not Winter, Ice or Dust Storm. Wind Chill is cold.
        let marineStorm = e == "Storm Warning" || e == "Storm Watch"
        let wind = !wave && !e.contains("Wind Chill") && (marineStorm
            || ["Wind", "Gale", "Hurricane", "Tropical Storm", "Small Craft", "Special Marine"].contains { e.contains($0) })
        switch self {
        case .waves: return wave
        case .wind: return wind || e.contains("Tsunami")
        // Everything else; a Special Marine Warning (thunderstorms, waterspouts) is weather too.
        case .weather: return (!wave && !wind) || e.contains("Special Marine") || e.contains("Tsunami")
        }
    }
}

public extension StationSnapshot.Display {
    /// This graph's alerts, most important first: widget warnings, then app-only alerts.
    func topicAlerts(_ g: SeaGraph) -> [TopicAlert] {
        let kinds = g.warningKinds
        let later = { (s: Date?) in s.flatMap { $0 > date ? $0 : nil } }
        return warnings.filter { kinds.contains($0.kind) }.map { w in
            TopicAlert(severity: w.severity, red: w.isRed,
                       label: w.kind == .bar ? (w.detail?.lowercased().hasPrefix("closed") == true ? "Bar Closed" : "Bar Restricted") : w.mixedKindLabel,
                       start: w.kind == .bar ? nil : later(w.start))
        } + otherAlerts.filter { g.includes(event: $0.event) }.map {
            TopicAlert(severity: AlertSeverity(event: $0.event), red: false, label: $0.event, start: later($0.onset))
        }
    }

    /// The forecast's highest gust in the next 24 hours.
    var peakGust: BuoyReading? {
        seaForecast?.series("GST", from: date, to: date + 86400).max { $0.value < $1.value }
    }

    /// The forecast air temperature range over the next 24 hours.
    var airRange: (low: Double, high: Double)? {
        let s = seaForecast?.series("ATMP", from: date, to: date + 86400) ?? []
        guard let lo = s.map(\.value).min(), let hi = s.map(\.value).max() else { return nil }
        return (lo, hi)
    }

    /// The highest heat index now (from the buoy) or in the NWS forecast over the next 24 hours.
    var peakHeatIndex: BuoyReading? {
        var all = seaForecast?.series("HEAT", from: date, to: date + 86400) ?? []
        let air = wind?.airTempF ?? waves?.airTempF, dew = wind?.dewPointF ?? waves?.dewPointF
        if let air, let dew, let hi = HeatIndex.fahrenheit(airF: air.value, dewPointF: dew.value) {
            all.append(.init(value: hi, time: air.time))
        }
        return all.max { $0.value < $1.value }
    }

    /// The sea temperature (wave buoy first).
    var seaTempF: BuoyReading? { waves?.waterTempF ?? wind?.waterTempF }

    // MARK: Forecast extras (session 7)

    /// Forecast DPD ÷ WVHT, hourly over the next 24 hours, with whether each hour counts as rough.
    var forecastRatio: [(reading: BuoyReading, rough: Bool)] {
        let h = seaForecast?.series("WVHT", from: date, to: date + 86400) ?? []
        let p = seaForecast?.series("DPD", from: date, to: date + 86400) ?? []
        return h.compactMap { hr in
            guard hr.value > 0, let pr = p.first(where: { $0.time == hr.time }) else { return nil }
            let s = SeaState(waveHeightFeet: hr.value, dominantPeriod: pr.value)
            guard let r = s.ratio else { return nil }
            return (BuoyReading(value: r, time: hr.time), s.isRough)
        }
    }

    /// The lowest forecast ratio in the next 24 hours.
    var forecastRatioLow: (reading: BuoyReading, rough: Bool)? {
        forecastRatio.min { $0.reading.value < $1.reading.value }
    }

    /// The lowest "feels like" temperature in the next 24 hours, when it's at least 2° below the
    /// forecast low (otherwise it adds nothing to the air temperature).
    var feelsLikeLow: BuoyReading? {
        let f = seaForecast?.series("FEEL", from: date, to: date + 86400) ?? []
        guard let low = f.min(by: { $0.value < $1.value }) else { return nil }
        if let air = airRange, low.value.rounded() > air.low.rounded() - 2 { return nil }
        return low
    }

    /// "Feels like" over the past hours, computed from the buoy's own air temperature, wind and dew
    /// point the way NWS defines apparent temperature (wind chill, heat index or the air itself).
    /// Uses the buoy that reports air temperature (wind buoy first). Buoy wind is at about 4 m.
    var feelsLikePast: [BuoyReading] {
        let obs = (wind?.series("ATMP").isEmpty == false) ? wind : waves
        guard let obs else { return [] }
        let air = obs.series("ATMP"), wspd = obs.series("WSPD"), dew = obs.series("DEWP")
        func near(_ s: [BuoyReading], _ t: Date) -> Double? {
            s.min { abs($0.time.timeIntervalSince(t)) < abs($1.time.timeIntervalSince(t)) }
                .flatMap { abs($0.time.timeIntervalSince(t)) <= 1800 ? $0.value : nil }
        }
        return air.map { a in
            BuoyReading(value: FeelsLike.fahrenheit(airF: a.value, windKnots: near(wspd, a.time), dewPointF: near(dew, a.time)), time: a.time)
        }
    }

    /// "Feels like" now: computed from the buoy's latest reading (within 2 hours), so it matches the air
    /// temperature shown beside it (user's choice, session 8); else the forecast for this hour.
    var feelsLikeNow: BuoyReading? {
        if let last = feelsLikePast.filter({ $0.time <= date }).max(by: { $0.time < $1.time }), date.timeIntervalSince(last.time) <= 2 * 3600 { return last }
        return seaForecast?.series("FEEL", from: date, to: date + 3600).first
    }

    /// The highest chance of rain in the next 24 hours, from 20% (lower isn't worth a line).
    var rainPeak: BuoyReading? {
        guard let p = seaForecast?.series("POP", from: date, to: date + 86400).max(by: { $0.value < $1.value }), p.value >= 20 else { return nil }
        return p
    }

    /// The highest chance of thunder in the next 24 hours, from 10%.
    var thunderPeak: BuoyReading? {
        guard let p = seaForecast?.series("THDR", from: date, to: date + 86400).max(by: { $0.value < $1.value }), p.value >= 10 else { return nil }
        return p
    }

    /// Forecast hours with visibility under 1 mile, merged into spans. `named` is true when the NWS
    /// weather calls it fog in that span.
    /// Past 24 hours at the nearest airport weather station: when it was raining (or drizzling).
    var pastRainSpans: [(start: Date, end: Date)] {
        seaForecast?.observed?.spans(from: date - 86400, to: date) { $0.rain } ?? []
    }

    /// Past 24 hours at the nearest airport weather station: visibility under 1 mile.
    var pastFogSpans: [(start: Date, end: Date)] {
        seaForecast?.observed?.spans(from: date - 86400, to: date) { $0.fog } ?? []
    }

    var fogSpans: [(start: Date, end: Date, named: Bool)] {
        let vis = seaForecast?.series("VISMI", from: date, to: date + 86400) ?? []
        let fog = Set((seaForecast?.series("FOG", from: date, to: date + 86400) ?? []).filter { $0.value > 0 }.map(\.time))
        var out: [(start: Date, end: Date, named: Bool)] = []
        for h in vis where h.value < SeaForecast.fogVisibilityMiles {
            if let last = out.last, last.end == h.time {
                out[out.count - 1] = (last.start, h.time + 3600, last.named || fog.contains(h.time))
            } else {
                out.append((h.time, h.time + 3600, fog.contains(h.time)))
            }
        }
        return out
    }
}

extension BeachWarning {
    /// "Gale Warning", "Sneaker Waves", "Rip Current Stmt".
    var mixedKindLabel: String {
        kind.shortLabel.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}

// MARK: - Wind for the selected boat

/// What the forecast peak gust means for the user's boat. Reef points are seamanship rules of thumb
/// (no capsize research exists for wind as it does for waves): a 30 ft cruiser reefs at about 18 kt,
/// lowers sail at 27 kt and stays in at gale force, 34 kt. Heeling force grows with gust² × length³ and
/// stability with length⁴, so each limit scales with √(length ÷ 30). User-approved, session 6.
public enum GustLevel: Int, Comparable, Sendable {
    case reef, lowerSails, danger

    public static func < (a: GustLevel, b: GustLevel) -> Bool { a.rawValue < b.rawValue }

    public var label: String {
        switch self {
        case .reef: "REEF"
        case .lowerSails: "LOWER SAILS"
        case .danger: "DANGER"
        }
    }

    /// Gust (kt) from which each level applies, rounded to whole knots.
    public static func limits(lengthFeet: Double) -> [(GustLevel, Double)] {
        let k = (max(lengthFeet, 1) / 30).squareRoot()
        return [(.reef, (18 * k).rounded()), (.lowerSails, (27 * k).rounded()), (.danger, (34 * k).rounded())]
    }

    public init?(gustKnots g: Double, boat: Boat) {
        guard let level = Self.limits(lengthFeet: boat.lengthFeet).last(where: { g.rounded() >= $0.1 })?.0 else { return nil }
        self = level
    }
}

// MARK: - Heat

/// NWS heat index categories (weather.gov/ama/heatindex), shaded values.
public enum HeatLevel: Int, Comparable, Sendable {
    case caution, extremeCaution, danger, extremeDanger

    public static func < (a: HeatLevel, b: HeatLevel) -> Bool { a.rawValue < b.rawValue }

    public init?(heatIndexF h: Double) {
        switch h.rounded() {
        case 125...: self = .extremeDanger
        case 103...: self = .danger
        case 90...: self = .extremeCaution
        case 80...: self = .caution
        default: return nil
        }
    }

    public var label: String {
        switch self {
        case .caution: "CAUTION"
        case .extremeCaution: "EXTREME CAUTION"
        case .danger: "DANGER"
        case .extremeDanger: "EXTREME DANGER"
        }
    }
}

/// NWS apparent temperature: wind chill at or below 50°F with wind over 3 mph, heat index from 80°F,
/// otherwise the air temperature.
public enum FeelsLike {
    public static func fahrenheit(airF t: Double, windKnots: Double?, dewPointF: Double?) -> Double {
        if t <= 50, let k = windKnots {
            let mph = k * 1.150779
            if mph > 3 {
                let v = pow(mph, 0.16)
                return 35.74 + 0.6215 * t - 35.75 * v + 0.4275 * t * v
            }
        }
        if let dew = dewPointF, let hi = HeatIndex.fahrenheit(airF: t, dewPointF: dew) { return max(t, hi) }
        return t
    }
}

public enum HeatIndex {
    /// The NWS heat index (Rothfusz regression, as on weather.gov/ama/heatindex) from air temperature and
    /// dew point. Nil below 80°F, where the NWS categories start.
    public static func fahrenheit(airF t: Double, dewPointF: Double) -> Double? {
        guard t >= 80 else { return nil }
        let rh = relativeHumidity(airF: t, dewPointF: dewPointF)
        return -42.379 + 2.04901523 * t + 10.14333127 * rh - 0.22475541 * t * rh - 0.00683783 * t * t
            - 0.05481717 * rh * rh + 0.00122874 * t * t * rh + 0.00085282 * t * rh * rh - 0.00000199 * t * t * rh * rh
    }

    /// Percent, from the Magnus formula.
    static func relativeHumidity(airF: Double, dewPointF: Double) -> Double {
        let c = { (f: Double) in (f - 32) * 5 / 9 }
        let (a, b) = (17.625, 243.04)
        let t = c(airF), d = c(dewPointF)
        return min(100, 100 * exp(a * d / (b + d)) / exp(a * t / (b + t)))
    }
}

// MARK: - Sea temperature

/// The risk to someone who ends up in the sea without a survival suit, from the NWS cold water page
/// (gasping possible up to 77°F; cold shock at 50–60°F as dangerous as at 35°F) and NOAA Coast Pilot
/// survival times. A note, never a warning word: the Oregon sea is in "cold shock" all year.
public enum SeaTempRisk: Int, Sendable {
    case gasp, coldWater, coldShock, severeColdShock

    public init?(seaF f: Double) {
        switch f.rounded() {
        case 77...: return nil
        case 70...: self = .gasp
        case 60...: self = .coldWater
        case 50...: self = .coldShock
        default: self = .severeColdShock
        }
    }

    /// On the widgets: "Sea 54°F cold shock".
    public var note: String {
        switch self {
        case .gasp: "gasp risk"
        case .coldWater: "cold water"
        case .coldShock: "cold shock"
        case .severeColdShock: "severe cold shock"
        }
    }

    /// Spoken after "Sea temperature 54 degrees".
    public var spoken: String {
        switch self {
        case .gasp: "risk of gasping if you fall in"
        case .coldWater: "cold water: risk of cold shock"
        case .coldShock: "cold shock: swimming impossible within minutes"
        case .severeColdShock: "severe cold shock: swimming impossible within minutes"
        }
    }
}
