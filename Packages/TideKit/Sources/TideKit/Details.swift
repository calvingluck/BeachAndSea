import Foundation

/// Text on the "Right now" detail screens (1.1; wording approved by the user, December 25, 2026). The
/// screens, VoiceOver and read aloud all use it.
public enum DetailText {
    // Alerts
    public static let rankIntro = "When several alerts are active, the widgets show the most important first:"
    /// README > Beach-safety warnings, in order.
    public static let ranks = [
        "Tsunami", "Sneaker waves", "Beach Hazards Statement", "Coastal Flood or High Surf Warning",
        "Hurricane Force, Storm, Gale or High Wind Warning", "Harbor bar restricted or closed",
        "Rip Current Statement", "Advisories, watches and statements",
    ]
    static let spokenRanks = [
        "tsunami", "sneaker waves", "beach hazards", "coastal flood or high surf warnings",
        "hurricane force, storm, gale or high wind warnings", "harbor bars", "rip currents",
    ]

    /// What an alert means, from its type and whether its text mentions sneaker waves (NWS issues those inside
    /// Beach Hazards Statements and High Surf products); nil for types without approved wording.
    public static func meaning(of a: NWSAlert) -> [String]? {
        let sneaker = BeachWarning.Kind.from(alert: a) == .sneakerWave
        guard let own = meaning(ofAlert: a.event) else { return sneaker ? sneakerWaves : nil }
        guard sneaker else { return own }
        return a.event == "Beach Hazards Statement" ? sneakerWaves : own + sneakerWaves
    }

    /// The heading over `meaning(of:)`.
    public static func meaningTitle(of a: NWSAlert) -> String {
        meaning(of: a) == sneakerWaves ? "What sneaker waves are" : "What a \(a.event) means"
    }

    static let sneakerWaves = [
        "A sneaker wave runs much farther up the beach than the waves before it, without warning. The sea can look calm for up to 30 minutes first.",
        "Never turn your back on the ocean, and stay off jetties, rocks and logs.",
    ]
    private static let highSurf = [
        "Breaking waves are a threat to life and property in the surf zone; a warning means the threat is especially high. The limits vary by region.",
        "Stay well back from the water, and off jetties, rocks and logs.",
    ]
    private static let watch = ["Conditions may reach the warning level, but whether, where or when is still uncertain."]

    /// By NWS name. Wording approved by the user, December 25, 2026. Definitions and limits: NWS glossary, marine
    /// FAQ (question 14), Portland's hazard thresholds, weather.gov/safety (tsunami alerts, rip currents), NWS
    /// Medford's Fall 2018 newsletter and NWSI 10-1605 section 43 (sneaker waves). Advice for beach and boats: ours.
    static func meaning(ofAlert event: String) -> [String]? {
        switch event {
        case "Tsunami Warning":
            ["A tsunami that could cause widespread flooding is expected or already happening.",
             "Move to high ground or inland now, and follow instructions from local officials."]
        case "Tsunami Advisory":
            ["A tsunami may bring strong currents or waves that are dangerous to anyone in or near the water.",
             "Stay out of the water and away from beaches and waterways."]
        case "Tsunami Watch":
            ["A distant earthquake has happened and a tsunami is possible. Stay tuned, and be ready to act."]
        case "Beach Hazards Statement":
            ["The National Weather Service uses this for dangers at the beach, such as flooding at high tide. The text above says which.",
             "Stay well back from the water."]
        case "High Surf Warning", "High Surf Advisory": highSurf
        case "Coastal Flood Warning":
            ["Flooding that seriously threatens life and property is happening, about to happen or highly likely.",
             "Stay off the beach and away from low-lying areas."]
        case "Coastal Flood Advisory":
            ["Water may rise above the normal high tide level. Low areas near beaches and bays may flood.",
             "Beaches can be narrower than usual, so don't get cut off."]
        case "Gale Warning":
            ["The National Weather Service issues a Gale Warning when winds, or frequent gusts, of 34 to 47 knots are happening or forecast at sea. It is written for boats: stay in port, or head for shelter.",
             "On the beach: wind this strong builds high, steep waves. Stay well back from the water, and off jetties, rocks and logs."]
        case "Storm Warning": seaWind("48 to 63 knots")
        case "Hurricane Force Wind Warning": seaWind("64 knots or more")
        case "High Wind Warning":
            ["Strong winds are happening or expected on land: generally 40 mph or more for an hour, or gusts of 58 mph or more.",
             "Watch for falling trees and blowing sand."]
        case "Small Craft Advisory":
            ["Wind or seas may be dangerous for small boats. On the West Coast that generally means winds of 21 to 33 knots, seas of 10 feet or more, or steep waves."]
        case "Hazardous Seas Warning":
            ["Waves are high or steep enough to meet the local limit for a warning.", "Boats: stay in port, or head for shelter.",
             "On the beach: expect large, powerful surf."]
        case "Rip Current Statement":
            ["Rip currents are strong, narrow flows of water that run from the beach out past the breaking waves. They often form on calm, sunny days.",
             "Swim only at a beach with lifeguards."]
        case "Gale Watch", "Storm Watch", "Hurricane Force Wind Watch", "High Wind Watch", "Hazardous Seas Watch",
             "Coastal Flood Watch", "High Surf Watch": watch
        default: nil
        }
    }

    private static func seaWind(_ range: String) -> [String] {
        ["Winds, or frequent gusts, of \(range) are happening or forecast at sea.", "Boats: stay in port, or head for shelter.",
         "On the beach: stay well back from the water."]
    }

    // Bars (33 CFR 165.1325)
    public static let bar = [
        "A bar is the shallow place where a river or bay meets the ocean. Waves grow steep and break there, and it is where many boats capsize.",
        "Restricted: the Coast Guard has barred some or all recreational boats and small charter boats from the bar. The report above says which.",
        "Closed: no boat may be on the bar without the Coast Guard's permission.",
        "On the beach: a restricted bar is a sign of rough surf nearby. Stay off the jetties.",
    ]

    // Seas
    public static let rough = "Shown when the dominant wave period in seconds is less than twice the wave height in feet, or when waves are over 8 ft. It is a boater's rule of thumb."

    // Sea temperature
    public static let seaTemperatureIntro = "The note describes the risk to someone who falls in without a survival suit."
    public static let seaTemperatureNote = "It is a note, not a warning, because the sea in the north is this cold all year. A warning shown every day would stop being noticed."

    /// One row of the sea-temperature table.
    public struct TemperatureLevel: Sendable, Equatable {
        public let range: String, spokenRange: String, note: String, isNow: Bool
    }

    /// Warmest first; `isNow` marks the level of the current reading (the same rounding as `SeaTempRisk`).
    public static func temperatureLevels(seaF: Double?) -> [TemperatureLevel] {
        let rows: [(String, String, SeaTempRisk?)] = [
            ("77°F and up", "77 degrees and up", nil), ("70 to 76°F", "70 to 76 degrees", .gasp), ("60 to 69°F", "60 to 69 degrees", .coldWater),
            ("50 to 59°F", "50 to 59 degrees", .coldShock), ("Under 50°F", "Under 50 degrees", .severeColdShock),
        ]
        return rows.map { range, spoken, risk in
            TemperatureLevel(range: range, spokenRange: spoken, note: risk?.note ?? "no note", isNow: seaF.map { SeaTempRisk(seaF: $0) == risk } ?? false)
        }
    }

    // Beach forecast
    public static let beachForecast = [
        "The temperature, wind and weather at the top are measured now at the nearest airport weather station, in miles per hour. The beach itself can be windier.",
        "The forecast is the National Weather Service's for the beach. Wind at sea is on the Wind screen, in knots.",
    ]

    // Tide
    public static func tide(station: String) -> [String] {
        ["Heights are measured from the average of each day's lower low tide (mean lower low water, MLLW). A tide below zero is a minus tide: it uncovers beach and tide pools that are usually under water.",
         "Tide Pool Planning lists tides of −2.0 ft or lower while the sun is up.",
         "These are predictions. Storms and big waves can push the water much higher.",
         "Tide station: \(station). The app picks the nearest station, favoring ones close to the open ocean."]
    }

    // Wind
    public static func sails(_ level: GustLevel) -> String {
        switch level {
        case .reef: "Make the sails smaller."
        case .lowerSails: "Take the mainsail down; use a small storm jib or motor."
        case .danger: "Stay in port. If already out, head for shelter."
        }
    }
    public static let wind = [
        "The gust words are a rule of thumb for sailboats, not an official rating. They use the strongest gust forecast in the next 24 hours.",
        "The measured wind and the forecast are for different places and heights above the sea, so the two lines may not meet.",
    ]
}

public extension BeachWarning.Kind {
    /// Place in the widgets' order, 1 (most important) to 8, as in `DetailText.ranks`.
    var rank: Int {
        switch self {
        case .tsunamiWarning, .tsunamiAdvisory, .tsunamiWatch: 1
        case .sneakerWave: 2
        case .beachHazards: 3
        case .coastalFloodWarning, .highSurfWarning: 4
        case .hurricaneForceWind, .storm, .gale, .highWind: 5
        case .bar: 6
        case .ripCurrent: 7
        case .coastalFloodAdvisory, .highSurfAdvisory, .coastalFloodWatch, .coastalFloodStatement: 8
        }
    }
}

/// Spoken lines of the detail screens (samples approved by the user, December 25, 2026).
public extension Speech {
    /// "This alert is number 5 of 8 in the order the widgets use, after tsunami, sneaker waves, … warnings."
    func rank(_ kind: BeachWarning.Kind) -> String {
        let n = kind.rank, before = DetailText.spokenRanks.prefix(n - 1).map { $0 }
        let start = "This alert is number \(n) of \(DetailText.ranks.count) in the order the widgets use"
        guard let last = before.last else { return start + ", the most important." }
        let list = before.count == 1 ? last : before.count == 2 ? "\(before[0]) and \(last)" : before.dropLast().joined(separator: ", ") + ", and " + last
        return "\(start), after \(list)."
    }

    /// "Forecast peak 24 feet, tomorrow at 4:00 PM."
    func forecastPeakWaves(_ d: StationSnapshot.Display) -> String? {
        d.seaForecast?.series("WVHT", from: d.date, to: d.date + 86400).max { $0.value < $1.value }
            .map { "Forecast peak \(feet($0.value))\(comma(at($0.time, now: d.date)))." }
    }

    /// "Forecast peak gust 42 knots, tomorrow at 4:00 AM."
    func forecastPeakGust(_ d: StationSnapshot.Display) -> String? {
        d.peakGust.map { "Forecast peak gust \(number($0.value, maxFraction: 0)) knots\(comma(at($0.time, now: d.date)))." }
    }

    /// "24 feet, tomorrow at 4 PM" but "24 feet at 4 PM".
    private func comma(_ time: String) -> String { (time.hasPrefix("at ") ? " " : ", ") + time }

    /// The graph's part of the Sea Waves, Sea Wind and Beach widgets' spoken text, without the alerts.
    func wavesDetail(_ d: StationSnapshot.Display) -> String { wavesGraph(d, extras: true).map(sentence).joined(separator: " ") }
    func windDetail(_ d: StationSnapshot.Display) -> String { windGraph(d).map(sentence).joined(separator: " ") }
    func tideDetail(_ d: StationSnapshot.Display) -> String { tideChart(d) }

    /// "Over the last 24 hours, about 57 degrees." or "… from 54 to 58 degrees."
    func seaTemperaturePast(_ d: StationSnapshot.Display) -> String? {
        let v = d.seaTemperaturePast.map { $0.value.rounded() }
        guard let lo = v.min(), let hi = v.max() else { return nil }
        return "Over the last 24 hours, " + (hi - lo < 2 ? "about \(degreesText(v.last ?? hi))." : "from \(number(lo, maxFraction: 0)) to \(degreesText(hi)).")
    }
    private func degreesText(_ v: Double) -> String { "\(number(v, maxFraction: 0)) degrees" }

    /// "50 to 59 degrees, cold shock, now."
    func temperatureLevel(_ l: DetailText.TemperatureLevel) -> String { "\(l.spokenRange), \(l.note)\(l.isNow ? ", now" : "")." }

    /// "Tide 2.3 feet and falling."
    func tideNow(_ d: StationSnapshot.Display) -> String { tide(d, length: .brief).first.map(sentence) ?? "No tide data." }

    /// "Low tide minus 2 feet at 7:27 PM."
    func tideEvent(_ e: TideEvent, now: Date) -> String {
        "\(e.kind == .high ? "High" : "Low") tide \(feet(e.height)) \(at(e.time, now: now))."
    }

    /// "For your 30 ft cruiser: danger."
    func gustWord(_ d: StationSnapshot.Display, boat: Boat) -> String? {
        guard let g = d.peakGust, let level = GustLevel(gustKnots: g.value, boat: boat) else { return nil }
        return "For your \(boat.title): \(level.label.lowercased())."
    }

    /// "Reef, from 18 knots. Make the sails smaller."
    func gustLimit(_ level: GustLevel, knots: Double) -> String {
        let name = level.label.lowercased()
        return "\(name.prefix(1).uppercased() + name.dropFirst()), from \(number(knots, maxFraction: 0)) knots. \(DetailText.sails(level))"
    }

    /// "Swell, 11.2 feet, 16 seconds, from the west."
    func waveTrain(_ name: String, height: Double, period: Double?, direction: String?) -> String {
        var s = "\(name), \(feet(height))"
        if let period { s += ", \(number(period, maxFraction: 0)) seconds" }
        if let direction, let words = Self.compassWords[direction.uppercased()] { s += ", from the \(words)" }
        return s + "."
    }
}

public extension StationSnapshot.Display {
    /// The last 24 hours of sea temperature (°F), from whichever buoy reports it (the wave buoy first).
    var seaTemperaturePast: [BuoyReading] {
        for obs in [waves, wind] {
            let r = (obs?.series("WTMP") ?? []).filter { $0.time >= date - 86400 && $0.time <= date }
            if !r.isEmpty { return r }
        }
        return []
    }
}
