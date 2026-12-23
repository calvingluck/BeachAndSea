import Foundation

/// Plain-language text for everything that speaks or describes the app: VoiceOver labels, the
/// read-aloud button, Siri, CarPlay, and later Android's TalkBack and TextToSpeech. Keeping the
/// wording here means it's written and fixed once, and every platform says the same thing.
///
/// Order follows the app's priority: warnings and the bar first, then the sea, the tide, and
/// finally how old the readings are. US English for now.
public struct Speech: Sendable {
    public enum Length: Sendable {
        /// For drivers, the helm, and Siri: the safety items, seas, wind, the next tide, and
        /// data age only when it's stale.
        case brief
        /// For the read-aloud button and VoiceOver: everything, including the data age.
        case full
    }

    public var locale: Locale
    public var timeZone: TimeZone

    public init(locale: Locale = .current, timeZone: TimeZone = .current) {
        self.locale = locale
        self.timeZone = timeZone
    }

    // MARK: - Terms

    /// Plain words for the NDBC codes and symbols shown on screen, for screen readers and
    /// anyone who doesn't know the jargon.
    public static let terms: [String: String] = [
        "WVHT": "wave height",
        "DPD": "dominant wave period",
        "APD": "average wave period",
        "MWD": "wave direction",
        "SwH": "swell height",
        "SwP": "swell period",
        "SwD": "swell direction",
        "WWH": "wind-wave height",
        "WWP": "wind-wave period",
        "WWD": "wind-wave direction",
        "STEEPNESS": "wave steepness",
        "GST": "wind gust",
        "WSPD": "wind speed",
        "WSPD10": "wind speed at 10 meters",
        "WSPD10M": "wind speed at 10 meters",
        "WSPD20": "wind speed at 20 meters",
        "WSPD20M": "wind speed at 20 meters",
        "WDIR": "wind direction",
        "PRES": "air pressure",
        "PTDY": "pressure change over 3 hours",
        "ATMP": "air temperature",
        "WTMP": "sea temperature",
        "DEWP": "dew point",
        "VIS": "visibility",
        "TIDE": "water level",
        "DPD÷WVHT": "dominant wave period divided by wave height",
        "MLLW": "mean lower low water",
        "nm": "nautical miles",
        "nmi": "nautical miles",
        "kt": "knots",
        "≤−2": "2 feet below low water or lower",
    ]

    /// NOAA text as VoiceOver should say it: the words stay NOAA's, only abbreviations that speech
    /// gets wrong are spelled out. The screen still shows NOAA's text.
    public static func spokenNOAA(_ text: String) -> String { spokenAbbreviations(text) }

    /// Abbreviations VoiceOver misreads, in words (user, session 6): "kt" was "kilotons", "nm"
    /// "nanometers", "51m ago" "51 meters ago", "WSW" spelled out. Used for NOAA's text and the app's own.
    public static func spokenAbbreviations(_ text: String) -> String {
        var t = text
        // A forecast period's name alone on its line ("Sun", "Sun Night"): the whole day (user, session 13).
        // Only then: elsewhere "Sun" may be the sun.
        if let m = t.wholeMatch(of: /(?i)\s*(sun|mon|tue|wed|thu|fri|sat)(\s+night)?(\.?)\s*/),
           let day = dayNames[String(m.1).lowercased()] {
            return day + (m.2 == nil ? "" : " night") + m.3
        }
        let rules: [(String, String)] = [
            // NWS alert bullets, said as headings (user, session 13: "* WHAT..." went by too fast).
            (#"\*\s*WHAT\s*\.\.\.\s*"#, "What? "),
            (#"\*\s*WHERE\s*\.\.\.\s*"#, "Where? "),
            (#"\*\s*WHEN\s*\.\.\.\s*"#, "When? "),
            (#"\*\s*IMPACTS\s*\.\.\.\s*"#, "Impacts: "),
            (#"\*\s*ADDITIONAL DETAILS\s*\.\.\.\s*"#, "Additional details: "),
            // Place names (user, session 13): two words, and the state after a mixed-case name.
            (#"(?i)\bfoulweather\b"#, "Foul weather"),
            // Ocean Observatories Initiative buoys ("OOI Newport Shelf"): the letters (user, session 13).
            (#"\bOOI\b"#, "O O I"),
            (#"([a-z])(,?) OR\b"#, "$1$2 Oregon"),
            (#"\b(\d+)m ago\b"#, "$1 minutes ago"),
            (#"\b(\d+)h ago\b"#, "$1 hours ago"),
            // Also when stuck to the number, as in NDBC station names ("20NM", "15KT").
            (#"(?i)(\d)\s*kts?\b"#, "$1 knots"),
            (#"(?i)(\d)\s*nmi?\b"#, "$1 nautical miles"),
            (#"(?i)\bkts?\b"#, "knots"),
            (#"(?i)\bnmi?\b"#, "nautical miles"),
            (#"(\d)\s?s\b"#, "$1 seconds"),
            (#"°T\b"#, " degrees true"),
            (#"\bhPa\b"#, "hectopascals"),
            // The beach forecast's units (NWS land forecasts use mph).
            (#"\bmph\b"#, "miles per hour"),
        ]
        for (pattern, words) in rules {
            t = t.replacingOccurrences(of: pattern, with: words, options: .regularExpression)
        }
        t = t.replacingOccurrences(of: #"\b1 (minute|hour|second)s\b"#, with: "1 $1", options: .regularExpression)
        // Compass points as whole capitalized words: "WSW" → "west-southwest".
        for (abbr, words) in compassWords.sorted(by: { $0.key.count > $1.key.count }) {
            t = t.replacingOccurrences(of: #"\b"# + abbr + #"\b"#, with: words, options: .regularExpression)
        }
        return t
    }

    /// The app's own sentences (never NOAA's text) as VoiceOver and read aloud say them: full names every
    /// time, without the letters after them (user, December 23, 2026: "National Weather Service", not
    /// "National Weather Service N W S").
    public static func ownText(_ text: String) -> String {
        var t = text
        for (short, full) in ownNames {
            // "National Weather Service (NWS)", "…Observing System, PacIOOS": the name alone.
            t = t.replacingOccurrences(of: "\(full) (\(short))", with: full)
            t = t.replacingOccurrences(of: "\(full), \(short)", with: full)
        }
        let rules: [(String, String)] = [
            (#"(?i)(dominant wave period) ÷ (wave height ratio) \(DPD÷WVHT\)"#, "$1 divided by $2"),
            (#"(dominant wave period), DPD,"#, "$1,"),
            (#"(wave height), WVHT,"#, "$1,"),
            (#"\(WVHT ([\d.]+) ft\)"#, "($1 feet)"),
            (#"\bWVHT ([\d.]+) ft\b"#, "wave height $1 feet"),
            (#"\b24 h\b"#, "24 hours"),
            (#"\b([Aa])n NWS\b"#, "$1 NWS"),
        ]
        for (pattern, words) in rules {
            t = t.replacingOccurrences(of: pattern, with: words, options: .regularExpression)
        }
        for (short, full) in ownNames {
            t = t.replacingOccurrences(of: #"\b"# + short + #"\b"#, with: full, options: .regularExpression)
        }
        return spokenAbbreviations(t)
    }

    static let ownNames = [
        ("NOAA", "National Oceanic and Atmospheric Administration"),
        ("NWS", "National Weather Service"),
        ("NDBC", "National Data Buoy Center"),
        ("IMO", "International Maritime Organization"),
        ("SNAME", "Society of Naval Architects and Marine Engineers"),
        ("GFS", "Global Forecast System"),
        ("PacIOOS", "Pacific Islands Ocean Observing System"),
    ]

    static let dayNames = ["sun": "Sunday", "mon": "Monday", "tue": "Tuesday", "wed": "Wednesday",
                           "thu": "Thursday", "fri": "Friday", "sat": "Saturday"]

    static let compassWords: [String: String] = [
        "N": "north", "NNE": "north-northeast", "NE": "northeast", "ENE": "east-northeast",
        "E": "east", "ESE": "east-southeast", "SE": "southeast", "SSE": "south-southeast",
        "S": "south", "SSW": "south-southwest", "SW": "southwest", "WSW": "west-southwest",
        "W": "west", "WNW": "west-northwest", "NW": "northwest", "NNW": "north-northwest",
    ]

    /// "WVHT" → "wave height". Unknown codes come back unchanged.
    public static func term(_ code: String) -> String {
        if let t = terms[code] { return t }
        if let f = BuoyFields.all.first(where: { $0.code == code }) { return f.label.lowercased() }
        return code
    }

    /// 16 compass points in words: 315 → "northwest".
    public static func compass(_ degrees: Double) -> String {
        let words: [String: String] = [
            "N": "north", "NNE": "north-northeast", "NE": "northeast", "ENE": "east-northeast",
            "E": "east", "ESE": "east-southeast", "SE": "southeast", "SSE": "south-southeast",
            "S": "south", "SSW": "south-southwest", "SW": "southwest", "WSW": "west-southwest",
            "W": "west", "WNW": "west-northwest", "NW": "northwest", "NNW": "north-northwest",
        ]
        let short = Units.compass(degrees)
        return words[short] ?? short
    }

    // MARK: - Numbers and times

    /// "6.2 feet", "6 feet", "1 foot", "minus 0.5 feet".
    public func feet(_ v: Double) -> String {
        let rounded = (v * 10).rounded() / 10
        let text = number(abs(rounded), maxFraction: 1)
        let unit = abs(rounded) == 1 ? "foot" : "feet"
        return (rounded < 0 ? "minus " : "") + "\(text) \(unit)"
    }

    func number(_ v: Double, maxFraction: Int) -> String {
        v.formatted(.number.precision(.fractionLength(0...maxFraction)).locale(locale).grouping(.never))
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        c.locale = locale
        return c
    }

    /// "3:14 PM" (or "15:14" where the locale uses 24-hour time).
    public func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        f.setLocalizedDateFormatFromTemplate("jmm")
        return plainSpaces(f.string(from: d))
    }

    /// Newer formatters put a narrow no-break space before "PM"; use a plain space so the text is
    /// the same everywhere (and on Android later).
    private func plainSpaces(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// "" for today, "tomorrow", a weekday within the week, otherwise "January 5".
    func day(_ d: Date, now: Date) -> String {
        let cal = calendar
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: d)).day ?? 0
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        switch days {
        case 0: return ""
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2...6: f.setLocalizedDateFormatFromTemplate("EEEE")
        default: f.setLocalizedDateFormatFromTemplate("MMMMd")
        }
        return plainSpaces(f.string(from: d))
    }

    /// "at 3:14 PM", "tomorrow at 3:14 PM", "on Friday at 3:14 PM".
    public func at(_ d: Date, now: Date) -> String {
        let dayText = day(d, now: now)
        switch dayText {
        case "": return "at \(clock(d))"
        case "tomorrow", "yesterday": return "\(dayText) at \(clock(d))"
        default: return "on \(dayText) at \(clock(d))"
        }
    }

    /// "3:14 PM", "tomorrow at 3:14 PM", "Friday at 3:14 PM" (after "until" or "from").
    func when(_ d: Date, now: Date) -> String {
        let dayText = day(d, now: now)
        return dayText.isEmpty ? clock(d) : "\(dayText) at \(clock(d))"
    }

    // MARK: - Data age

    /// "just now", "38 minutes", "1 hour", "5 hours", "2 days".
    public func duration(from t: Date, to now: Date) -> String {
        let minutes = max(0, Int(now.timeIntervalSince(t) / 60))
        switch minutes {
        case ..<2: return "just now"
        case ..<90: return "\(minutes) minutes"
        case ..<(48 * 60):
            let h = Int((Double(minutes) / 60).rounded())
            return h == 1 ? "1 hour" : "\(h) hours"
        default:
            let d = Int((Double(minutes) / 1440).rounded())
            return "\(d) days"
        }
    }

    /// "updated 38 minutes ago", "updated just now", or "no data".
    public func updated(_ t: Date?, now: Date) -> String {
        guard let t else { return "no data" }
        let d = duration(from: t, to: now)
        return d == "just now" ? "updated just now" : "updated \(d) ago"
    }

    // MARK: - Summary

    /// The spoken report for one location, safety first.
    ///
    /// "Southbeach. Yaquina Bay bar restricted, all recreational. Sneaker waves until Friday at
    /// 2:55 PM. Seas rough: waves 6.2 feet every 9 seconds. Wind from the northwest at 15 knots,
    /// gusting 22. Tide 5.9 feet and falling. Low tide 2.8 feet at 1:07 PM. Wave readings
    /// updated 38 minutes ago."
    /// `intro` replaces the opening place name (Siri: "Nearest beach: Southbeach, 3 miles away").
    public func summary(_ d: StationSnapshot.Display, boat: Boat? = nil, length: Length = .full, intro: [String]? = nil) -> String {
        var s: [String] = intro ?? [d.stationName]
        s += warnings(d, length: length)
        s += sea(d)
        // Every Beach widget shows the run-up index (session 7), so it's spoken too.
        if let r = runUp(d) { s.append(r) }
        if let f = runUpForecast(d) { s.append(f) }
        // Every Beach widget shows the ratio, so it's spoken too.
        if d.seaState.ratio != nil { s.append(ratio(d.seaState)) }
        if let w = wind(d) { s.append(w) }
        s += tide(d, length: length)
        if length == .full, d.showMinusTide, let m = minusTide(d) { s.append(m) }
        if let b = boatLine(d, boat: boat) { s.append(b) }
        s += age(d, length: length)
        return s.map(sentence).joined(separator: " ")
    }

    /// Ends each piece with a period and capitalizes its first letter.
    func sentence(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespaces)
        guard let first = t.first else { return t }
        t = first.uppercased() + t.dropFirst()
        return t.last.map { ".!?".contains($0) } == true ? t : t + "."
    }

    /// Every active alert: the widget warnings in priority order (the bar keeps its place), then the
    /// alerts the widgets don't show. All of them are read, so nobody has to open the app to hear them.
    func warnings(_ d: StationSnapshot.Display, length: Length) -> [String] {
        let all = d.warnings.map { warning($0, now: d.date) } + d.otherAlerts.map { alert($0, now: d.date) }
        return all.isEmpty ? ["No beach warnings"] : all
    }

    /// "Sneaker waves (Beach Hazards Statement)" → "Sneaker waves, from a Beach Hazards Statement".
    public static func title(_ t: String) -> String {
        guard t.hasSuffix(")"), let open = t.lastIndex(of: "(") else { return t }
        let main = t[..<open].trimmingCharacters(in: .whitespaces)
        let source = t[t.index(after: open)..<t.index(before: t.endIndex)].trimmingCharacters(in: .whitespaces)
        guard !main.isEmpty, !source.isEmpty else { return t }
        let article = "AEIOU".contains(source.first!.uppercased()) ? "an" : "a"
        return "\(main), from \(article) \(source)"
    }

    func warning(_ w: BeachWarning, now: Date) -> String {
        if w.kind == .bar {
            // "Restricted – ALL recreational" → "restricted, all recreational".
            let detail = (w.detail ?? "restricted").replacingOccurrences(of: " – ", with: ", ").lowercased()
            return "\(w.title) \(detail)"
        }
        return timed(Self.title(w.title), start: w.start, end: w.end, now: now)
    }

    func alert(_ a: NWSAlert, now: Date) -> String {
        timed(a.event, start: a.onset, end: a.ends, now: now)
    }

    /// "Gale Warning until 5:00 PM", "… from 5:00 PM until tomorrow at 11:00 AM".
    /// A comma goes before the time when the name already has one ("Sneaker waves, from a Beach
    /// Hazards Statement, until …"), or always when `comma` is set.
    func timed(_ name: String, start: Date?, end: Date?, now: Date, comma: Bool = false) -> String {
        let sep = comma || name.contains(",") ? ", " : " "
        if let start, start > now {
            if let end { return "\(name)\(sep)from \(when(start, now: now)) until \(when(end, now: now))" }
            return "\(name)\(sep)from \(when(start, now: now))"
        }
        if let end { return "\(name)\(sep)until \(when(end, now: now))" }
        return name
    }

    /// The app's "Right now" box, one VoiceOver stop per line (user-approved, session 6):
    /// seas, sea temperature, tide (now and the next high or low), wind. Missing readings are left out.
    public struct RightNow: Sendable {
        public var seas: String
        public var seaTemperature: String?
        public var tide: String
        public var wind: String?
    }

    public func rightNow(_ d: StationSnapshot.Display) -> RightNow {
        RightNow(seas: sea(d).map(sentence).joined(separator: " "),
                 seaTemperature: seaTemperature(d).map(sentence),
                 tide: tide(d, length: .brief).map(sentence).joined(separator: " "),
                 wind: wind(d).map(sentence))
    }

    /// "Sea temperature 56 degrees, cold shock: swimming impossible within minutes".
    func seaTemperature(_ d: StationSnapshot.Display) -> String? {
        guard let water = (d.waves?.waterTempF ?? d.wind?.waterTempF)?.value else { return nil }
        return "Sea temperature \(degrees(water))" + (SeaTempRisk(seaF: water).map { ", \($0.spoken)" } ?? "")
    }

    func sea(_ d: StationSnapshot.Display) -> [String] {
        let s = d.seaState
        let h = s.waveHeightFeet ?? d.waves?.waveHeightFeet?.value
        guard let h else { return ["No wave data"] }
        let waves = s.dominantPeriod.map { "waves \(feet(h)) every \(number($0, maxFraction: 0)) seconds" } ?? "waves \(feet(h))"
        switch s.condition {
        case .rough: return ["Seas rough: \(waves)"]
        case .calm: return ["Seas calm"]
        case .ok, .unknown: return [waves]
        }
    }

    func wind(_ d: StationSnapshot.Display) -> String? {
        guard let speed = d.wind?.windSpeedKnots?.value else { return nil }
        let from = d.wind?.windDirection.map { " from the \(Self.compass($0.value))" } ?? ""
        let knots = number(speed, maxFraction: 0)
        var text = speed < 1 ? "Wind calm" : "Wind\(from) at \(knots) \(knots == "1" ? "knot" : "knots")"
        if let gust = d.wind?.gustKnots?.value, gust >= speed + 1 { text += ", gusting \(number(gust, maxFraction: 0))" }
        return text
    }

    func tide(_ d: StationSnapshot.Display, length: Length) -> [String] {
        guard d.hasTideData else { return ["No tide data"] }
        var out: [String] = []
        if let h = d.height {
            let trend = d.rising.map { $0 ? " and rising" : " and falling" } ?? ""
            out.append("Tide \(feet(h))\(trend)")
        }
        for e in d.nextEvents.prefix(length == .brief ? 1 : 2) {
            out.append("\(e.kind == .high ? "High" : "Low") tide \(feet(e.height)) \(at(e.time, now: d.date))")
        }
        return out
    }

    func minusTide(_ d: StationSnapshot.Display) -> String? {
        guard let m = d.minusTide else { return nil }
        return "Next daylight minus tide: \(feet(m.lowHeight)) \(at(m.lowTime, now: d.date))"
    }

    /// A Sea widget's alerts: "High Wind Warning, until 8:26 PM", "Small Craft Advisory, until …".
    func topicAlerts(_ g: SeaGraph, _ d: StationSnapshot.Display) -> [String] {
        let kinds = g.warningKinds
        return d.warnings.filter { kinds.contains($0.kind) }.map { w in
            w.kind == .bar ? warning(w, now: d.date) : timed(Self.title(w.title), start: w.start, end: w.end, now: d.date, comma: true)
        } + d.otherAlerts.filter { g.includes(event: $0.event) }.map { timed($0.event, start: $0.onset, end: $0.ends, now: d.date, comma: true) }
    }

    /// "For your 30 ft cruiser: danger, gusts up to 35 knots at 5:26 PM"; nothing below the reef point.
    func gustLine(_ d: StationSnapshot.Display, boat: Boat?) -> String? {
        guard let boat, let gust = d.peakGust, let level = GustLevel(gustKnots: gust.value, boat: boat) else { return nil }
        let word = switch level {
        case .reef: "reef"
        case .lowerSails: "lower sails"
        case .danger: "danger"
        }
        return "For your \(boat.title): \(word), gusts up to \(number(gust.value, maxFraction: 0)) knots at \(when(gust.time, now: d.date))"
    }

    /// "Heat index: extreme caution, up to 96 degrees at 3:00 PM"; nothing below 80°F.
    func heatLine(_ d: StationSnapshot.Display) -> String? {
        guard let h = d.peakHeatIndex, let level = HeatLevel(heatIndexF: h.value) else { return nil }
        let word = switch level {
        case .caution: "caution"
        case .extremeCaution: "extreme caution"
        case .danger: "danger"
        case .extremeDanger: "extreme danger"
        }
        let at = h.time > d.date ? "up to \(degrees(h.value)) at \(when(h.time, now: d.date))" : "\(degrees(h.value)) now"
        return "Heat index: \(word), \(at)"
    }

    func boatLine(_ d: StationSnapshot.Display, boat: Boat?) -> String? {
        guard let boat, let g = BoatGuide(observations: d.waves) else { return nil }
        let status = switch g.status(for: boat) {
        case .ok: "OK"
        case .caution: "caution"
        case .danger: "danger"
        }
        return "For your \(boat.title): \(status), largest waves about \(feet(g.largestWaveFeet))"
    }

    /// Always in the full report; in the brief one only when readings are stale.
    func age(_ d: StationSnapshot.Display, length: Length) -> [String] {
        let sameSource = d.waveStation != nil && d.waveStation?.id == d.windStation?.id
        var parts: [(String, Date?, Bool)] = [("Wave readings", d.waveTime, d.wavesStale)]
        if !sameSource, d.wind != nil { parts.append(("Wind readings", d.windTime, d.windStale)) }
        if sameSource { parts[0].0 = "Buoy readings" }
        return parts.compactMap { name, time, stale in
            guard let time else { return length == .full && d.waves != nil ? "\(name): no recent data" : nil }
            if stale { return "\(name) are \(duration(from: time, to: d.date)) old and may be out of date" }
            return length == .full ? "\(name) \(updated(time, now: d.date))" : nil
        }
    }

    // MARK: - Reports (Siri)

    /// One report per widget type, with the same words as that widget's VoiceOver text.
    public enum Report: String, CaseIterable, Sendable {
        case beach, waves, wind, weather, sea
    }

    public func report(_ r: Report, _ d: StationSnapshot.Display, boat: Boat?) -> String {
        switch r {
        case .beach: summary(d, boat: boat, length: .brief)
        case .waves: graph(.waves, d, boat: boat)
        case .wind: graph(.wind, d, boat: boat)
        case .weather: graph(.weather, d, boat: boat)
        case .sea: seaWidget(d, boat: boat)
        }
    }

    // MARK: - Siri ("Beach report in Beach and Sea")

    /// How Siri chose the location it reports on (user-approved, session 9).
    public enum Pick: Sendable, Equatable {
        /// The nearest beach to the person's GPS position, saved or not.
        case nearest(miles: Double)
        /// No GPS fix: the location last opened in the app.
        case lastOpened
        /// No GPS fix and nothing opened yet: the first saved location.
        case firstSaved
        /// The person named a saved location.
        case named
    }

    /// The opening of Siri's report, in place of the bare place name.
    public func intro(_ name: String, pick: Pick) -> [String] {
        switch pick {
        case .nearest(let miles): ["Nearest beach: \(name), \(Self.milesAway(miles))"]
        case .lastOpened: ["Couldn't get your location", "\(name), the last one you opened"]
        case .firstSaved: ["Couldn't get your location", "\(name), your first saved location"]
        case .named: [name]
        }
    }

    /// "under a mile away", "1 mile away", "3 miles away".
    static func milesAway(_ miles: Double) -> String {
        let m = Int(miles.rounded())
        return m < 1 ? "under a mile away" : m == 1 ? "1 mile away" : "\(m) miles away"
    }

    /// Siri's whole answer: the brief report with the intro.
    public func report(_ d: StationSnapshot.Display, boat: Boat?, pick: Pick) -> String {
        summary(d, boat: boat, length: .brief, intro: intro(d.stationName, pick: pick))
    }

    /// Siri's topic reports (user-approved, session 9): the widget's words, with the intro in place of
    /// the place name: "Nearest beach: Southbeach, 3 miles away. Waves. Sneaker waves, …".
    public func report(_ r: Report, _ d: StationSnapshot.Display, boat: Boat?, pick: Pick) -> String {
        guard r != .beach else { return report(d, boat: boat, pick: pick) }
        let text = report(r, d, boat: boat)
        var head = intro(d.stationName, pick: pick).map(sentence).joined(separator: " ")
        // The Sea widget shows no alerts, so Siri's Sea report reads them all first (user, session 9).
        if r == .sea { head += " " + warnings(d, length: .brief).map(sentence).joined(separator: " ") }
        let topic = r == .sea ? "sea conditions" : r.rawValue
        let named = "\(d.stationName) \(topic). "
        guard text.hasPrefix(named) else { return head + " " + text }
        return head + " " + sentence(topic) + " " + text.dropFirst(named.count)
    }

    public static let noLocationNoSaved =
        "Couldn't get your location, and there are no saved locations. Open Beach and Sea to add one."

    public static func couldNotLoad(_ name: String) -> String {
        "Couldn't load the report for \(name). Check your internet connection and try again."
    }
}

// MARK: - VoiceOver pieces

public extension Speech {
    /// One line per alert for the app's warning list: "Sneaker waves, from a Beach Hazards Statement,
    /// until tomorrow at 2:55 PM."
    public func alertLine(_ a: NWSAlert, now: Date) -> String {
        sentence(timed(Self.title(a.event), start: a.onset, end: a.ends, now: now, comma: true))
    }

    public func warningLine(_ w: BeachWarning, now: Date) -> String {
        w.kind == .bar ? sentence(warning(w, now: now)) : sentence(timed(Self.title(w.title), start: w.start, end: w.end, now: now, comma: true))
    }

    /// Location list row: "Southbeach. Rough seas. Tide 3.1 feet, falling. Sneaker waves warning."
    func listRow(_ d: StationSnapshot.Display) -> String {
        var s = [d.stationName]
        if d.seaState.isRough { s.append("Rough seas") }
        if let h = d.height { s.append("Tide \(feet(h))" + (d.rising.map { $0 ? ", rising" : ", falling" } ?? "")) }
        if let w = d.warnings.first {
            // Short form for the list: "Sneaker waves warning", without "(Beach Hazards Statement)".
            let short = w.title.split(separator: "(").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? w.title
            let name = w.kind == .bar ? warning(w, now: d.date) : short
            let typed = ["warning", "advisory", "watch", "statement"].contains { name.lowercased().hasSuffix($0) }
            s.append(typed || w.kind == .bar ? name : "\(name) warning")
        }
        let more = max(0, d.warnings.count - 1) + d.otherAlerts.count
        if more > 0 { s.append(more == 1 ? "1 more alert" : "\(more) more alerts") }
        return s.map(sentence).joined(separator: " ")
    }

    /// Said once when a location with old readings opens: "Note: buoy readings for Southbeach are 4 hours old."
    func staleNote(_ d: StationSnapshot.Display) -> String? {
        let sameSource = d.waveStation != nil && d.waveStation?.id == d.windStation?.id
        if d.wavesStale, let t = d.waveTime {
            return "Note: \(sameSource ? "buoy" : "wave") readings for \(d.stationName) are \(duration(from: t, to: d.date)) old."
        }
        if d.windStale, let t = d.windTime {
            return "Note: wind readings for \(d.stationName) are \(duration(from: t, to: d.date)) old."
        }
        return nil
    }

    /// Unit symbols in words.
    static func unitWords(_ unit: String, value: String) -> String {
        let one = value == "1"
        return switch unit.trimmingCharacters(in: .whitespaces) {
        case "ft": one ? "foot" : "feet"
        case "s": one ? "second" : "seconds"
        case "kt": one ? "knot" : "knots"
        case "°F", "°": "degrees"
        case "°T": "degrees true"
        case "inHg": "inches of mercury"
        case "hPa": "hectopascals"
        case "nmi", "nm": "nautical miles"
        default: unit
        }
    }

    /// A reading in long form, no codes: ("WVHT", "6.2", "ft") → "Wave height, 6.2 feet".
    static func reading(_ code: String, value: String, unit: String) -> String {
        let name = term(code)
        let words = unitWords(unit, value: value)
        let v = value.hasPrefix("-") ? "minus " + value.dropFirst() : value
        return spokenAbbreviations((name.prefix(1).uppercased() + name.dropFirst()) + ", " + (words.isEmpty ? v : "\(v) \(words)"))
    }

    /// "Dominant wave period divided by wave height ratio, 1.44, rough." (user's wording, session 6)
    func ratio(_ s: SeaState) -> String {
        guard let r = s.ratio else { return "Dominant wave period divided by wave height ratio, not available." }
        let verdict = switch s.condition {
        case .rough: "rough"
        case .calm: "calm"
        default: "not rough"
        }
        return "Dominant wave period divided by wave height ratio, \(number(r, maxFraction: 2)), \(verdict)."
    }

    /// The tide chart: "Tide chart, 24 hours ago to 24 hours ahead. Now 3.1 feet and falling. Low 2.8
    /// feet at 1:07 PM, high 9.2 feet at 7:19 PM, low minus 0.5 feet tomorrow at 1:31 AM. Sneaker-wave
    /// run-up index, experimental, from swell: 36, up from 25 in the last 6 hours."
    func tideChart(_ d: StationSnapshot.Display) -> String {
        guard d.hasTideData else { return "Tide chart. No tide data." }
        var s = ["Tide chart, 24 hours ago to 24 hours ahead"]
        if let h = d.height { s.append("Now \(feet(h))" + (d.rising.map { $0 ? " and rising" : " and falling" } ?? "")) }
        let events = d.nextEvents.filter { $0.time <= d.date + 24 * 3600 }
        if !events.isEmpty {
            s.append(events.map { "\($0.kind == .high ? "high" : "low") \(feet($0.height)) \(at($0.time, now: d.date))" }.joined(separator: ", "))
        }
        if let r = runUp(d) { s.append(r) }
        if let f = runUpForecast(d) { s.append(f) }
        return s.map(sentence).joined(separator: " ")
    }

    /// "Sneaker-wave run-up index, experimental, from swell: 36, up from 25 in the last 6 hours"
    /// (user-approved, session 7). "From the whole sea" when the buoy doesn't split out swell.
    func runUp(_ d: StationSnapshot.Display) -> String? {
        guard let r = d.runUp, let last = r.latest else { return nil }
        let from = r.source == .swell ? "from swell" : "from the whole sea"
        var text = "Sneaker-wave run-up index, experimental, \(from): \(number(last.value, maxFraction: 0))"
        if let e = r.earlier {
            let was = number(e.value, maxFraction: 0)
            text += r.isRising ? ", up from \(was) in the last 6 hours"
                : r.isFalling ? ", down from \(was) in the last 6 hours"
                : ", about the same as 6 hours ago"
        }
        return text
    }

    /// "Forecast run-up index: up to 42 tomorrow at 3:00 AM" (user-approved, session 7).
    func runUpForecast(_ d: StationSnapshot.Display) -> String? {
        guard let p = d.runUp?.forecastPeak else { return nil }
        return "Forecast run-up index: up to \(number(p.value, maxFraction: 0)) \(at(p.time, now: d.date))"
    }

    // MARK: Tide Pool Planning (user-approved, session 7)

    /// The minus-tide search length in months, for "within the next 3 months".
    public static var tidePoolMonths: Int { Int((Double(MinusTideFinder.searchDays) / 30.4).rounded()) }

    /// "Ideal tides will be minus 2.2 feet during daylight hours on May 27, 2026 at 10:27 AM."
    public func tidePool(_ m: MinusTideOpportunity) -> String {
        "Ideal tides will be \(feet(m.bestHeight)) during daylight hours on \(longDate(m.bestTime)) at \(clock(m.bestTime))."
    }

    /// "No tides of minus 2 feet or lower during daylight within the next 3 months. Maybe consider dock fouling instead."
    public func tidePoolNone() -> String {
        "No tides of minus 2 feet or lower during daylight within the next \(Self.tidePoolMonths) months. Maybe consider dock fouling instead."
    }

    /// "May 27, 2026".
    public func longDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        f.setLocalizedDateFormatFromTemplate("MMMMdyyyy")
        return plainSpaces(f.string(from: d))
    }

    /// "Forecast ratio: down to 0.9, rough, tomorrow at 1 AM" (user-approved, session 7).
    func forecastRatio(_ d: StationSnapshot.Display) -> String? {
        guard let low = d.forecastRatioLow else { return nil }
        return "Forecast ratio: down to \(number(low.reading.value, maxFraction: 2)), \(low.rough ? "rough" : "not rough"), \(at(low.reading.time, now: d.date))"
    }

    // MARK: Sea graphs

    /// One Sea graph, for its widget or chart. `airOnly` is the small Weather widget.
    /// `airOnly` is the small Weather widget; `small` leaves out what the small widgets don't show.
    func graph(_ g: SeaGraph, _ d: StationSnapshot.Display, boat: Boat?, airOnly: Bool = false, small: Bool = false) -> String {
        var s: [String] = []
        switch g {
        // Each widget reads its own topic's alerts first, every one of them (user-approved, session 6).
        case .waves:
            s.append("\(d.stationName) waves")
            s += topicAlerts(.waves, d)
            s += wavesGraph(d, extras: !small)
            if let b = boatLine(d, boat: boat) { s.append(b) }
        case .wind:
            s.append("\(d.stationName) wind")
            s += topicAlerts(.wind, d)
            s += windGraph(d)
            if let b = gustLine(d, boat: boat) { s.append(b) }
        case .weather:
            var w = weatherGraph(d, airOnly: airOnly)
            let alerts = topicAlerts(.weather, d)
            if !airOnly, !w.isEmpty {
                // "Southbeach weather. Dense Fog Advisory, … Air temperature 88 degrees."
                w[0] = w[0].replacingOccurrences(of: "\(d.stationName) air", with: "Air")
                w.insert(contentsOf: ["\(d.stationName) weather"] + alerts, at: 0)
            } else {
                w.insert(contentsOf: alerts, at: min(1, w.count))
            }
            s += w
        }
        if let stale = staleLine(g, d) { s.append(stale) }
        return s.map(sentence).joined(separator: " ")
    }

    /// The large Sea widget: all three graphs, then the boat.
    func seaWidget(_ d: StationSnapshot.Display, boat: Boat?) -> String {
        var s = ["\(d.stationName) sea conditions"]
        s += wavesGraph(d, extras: true) + windGraph(d) + weatherGraph(d, airOnly: false)
        if let b = boatLine(d, boat: boat) { s.append(b) }
        if let stale = staleLine(.waves, d) ?? staleLine(.wind, d) { s.append(stale) }
        return s.map(sentence).joined(separator: " ")
    }

    private func past(_ obs: BuoyObservations?, _ key: String, _ d: StationSnapshot.Display) -> [BuoyReading] {
        (obs?.series(key) ?? []).filter { $0.time >= d.date - 24 * 3600 && $0.time <= d.date }
    }

    private func future(_ key: String, _ d: StationSnapshot.Display) -> [BuoyReading] {
        d.seaForecast?.series(key, from: d.date, to: d.date + 24 * 3600) ?? []
    }

    /// "rose from 4.6 to 6.2 feet", "fell from …", "steady around 3 feet", "between 10 and 18 knots".
    /// The unit is said once, at the end: "rose from 4.6 to 6.2 feet".
    private func trend(_ pts: [BuoyReading], unit: String, threshold: Double) -> String? {
        guard let first = pts.first?.value, let last = pts.last?.value else { return nil }
        let a = number(first, maxFraction: 1), b = number(last, maxFraction: 1)
        if last - first >= threshold { return "rose from \(a) to \(b) \(unit)" }
        if first - last >= threshold { return "fell from \(a) to \(b) \(unit)" }
        return "steady around \(b) \(unit)"
    }

    private func knots(_ v: Double) -> String { "\(number(v, maxFraction: 0)) knots" }
    private func degrees(_ v: Double) -> String { "\(number(v, maxFraction: 0)) degrees" }

    /// `extras`: the ratio and its forecast. The run-up index left the Sea widgets and the Waves and Sea
    /// reports in session 12 (user's choice); the Beach widget and report keep it.
    func wavesGraph(_ d: StationSnapshot.Display, extras: Bool = false) -> [String] {
        var s: [String] = []
        let h = d.seaState.waveHeightFeet ?? d.waves?.waveHeightFeet?.value
        if let h {
            var now = "Wave height \(feet(h))"
            if let p = d.seaState.dominantPeriod { now += ", dominant period \(number(p, maxFraction: 0)) seconds" }
            if let a = d.waves?.averagePeriod?.value { now += ", average period \(number(a, maxFraction: 1)) seconds" }
            s.append(now)
        } else {
            s.append("No wave data")
        }
        if let t = trend(past(d.waves, "WVHT", d), unit: "feet", threshold: 0.5) { s.append("Past 24 hours: \(t)") }
        if let peak = future("WVHT", d).max(by: { $0.value < $1.value }) {
            s.append("Forecast: up to \(feet(peak.value)) \(at(peak.time, now: d.date))")
        }
        if extras {
            if d.seaState.ratio != nil { s.append(ratio(d.seaState)) }
            if let f = forecastRatio(d) { s.append(f) }
        }
        return s
    }

    func windGraph(_ d: StationSnapshot.Display) -> [String] {
        var s: [String] = []
        let m = d.wind
        if let speed = m?.windSpeedKnots?.value {
            var now = m?.windDirection.map { "From the \(Self.compass($0.value)) at \(knots(speed))" } ?? "Wind \(knots(speed))"
            if let g = m?.gustKnots?.value, g >= speed + 1 { now += ", gusting \(number(g, maxFraction: 0))" }
            s.append(now)
            let heights = [(m?.windSpeed10mKnots?.value, "10"), (m?.windSpeed20mKnots?.value, "20")].compactMap { v, h in v.map { "\(knots($0)) at \(h) meters" } }
            if !heights.isEmpty { s.append("Adjusted to height: " + heights.joined(separator: ", ")) }
        } else {
            s.append("No wind data")
        }
        let p = past(d.wind, "WSPD", d).map(\.value)
        if let lo = p.min(), let hi = p.max() {
            s.append(hi - lo < 2 ? "Past 24 hours: steady around \(knots(hi))" : "Past 24 hours: \(number(lo, maxFraction: 0)) to \(knots(hi))")
        }
        let f = future("WSPD", d)
        if let peak = f.max(by: { $0.value < $1.value }) {
            var text = "Forecast: up to \(knots(peak.value))"
            if let g = future("GST", d).filter({ abs($0.time.timeIntervalSince(peak.time)) < 3 * 3600 }).max(by: { $0.value < $1.value }), g.value >= peak.value + 1 {
                text += ", gusting \(number(g.value, maxFraction: 0))"
            }
            if let dir = future("WDIR", d).min(by: { abs($0.time.timeIntervalSince(peak.time)) < abs($1.time.timeIntervalSince(peak.time)) }) {
                text += ", from the \(Self.compass(dir.value))"
            }
            s.append(text + " \(at(peak.time, now: d.date))")
        }
        return s
    }

    func weatherGraph(_ d: StationSnapshot.Display, airOnly: Bool) -> [String] {
        let w = d.waves, m = d.wind
        var s: [String] = []
        let air = (m?.airTempF ?? w?.airTempF)?.value
        s.append(air.map { "\(d.stationName) air temperature \(degrees($0))" } ?? "\(d.stationName) air temperature not available")
        let airPast = past(m?.airTempF != nil ? m : w, "ATMP", d).map(\.value)
        if let lo = airPast.min(), let hi = airPast.max() {
            s.append(hi - lo < 2 ? "Past 24 hours: steady around \(degrees(hi))" : "Past 24 hours: \(number(lo, maxFraction: 0)) to \(degrees(hi))")
        }
        let f = future("ATMP", d).map(\.value)
        if let lo = f.min(), let hi = f.max() {
            s.append(hi - lo < 2 ? "Forecast: around \(degrees(hi))" : "Forecast: low \(number(lo, maxFraction: 0)), high \(degrees(hi))")
        }
        if let heat = heatLine(d) { s.append(heat) }
        guard !airOnly else { return s }
        s += weatherForecastExtras(d)
        if let t = seaTemperature(d) { s.append(t) }
        if let p = (m?.pressureHPa ?? w?.pressureHPa)?.value {
            var text = "Air pressure \(number(p, maxFraction: 0)) hectopascals"
            if let t = (m?.pressureTendency ?? w?.pressureTendency)?.value, abs(t) >= 0.1 {
                text += ", \(t > 0 ? "rising" : "falling") \(number(abs(t), maxFraction: 1)) over 3 hours"
            }
            s.append(text)
        }
        return s
    }

    /// Feels like, rain, fog and thunder from the NWS forecast (user-approved, session 7): "Feels like as
    /// low as 50 degrees tomorrow at 2 AM. Chance of rain up to 80 percent at 9 PM. Fog, visibility under
    /// 1 mile, tomorrow from 2 AM to 8 AM. Chance of thunder 12 percent."
    func weatherForecastExtras(_ d: StationSnapshot.Display) -> [String] {
        var s: [String] = []
        if let f = d.feelsLikeLow { s.append("Feels like as low as \(degrees(f.value)) \(at(f.time, now: d.date))") }
        if let r = d.rainPeak { s.append("Chance of rain up to \(number(r.value, maxFraction: 0)) percent \(at(r.time, now: d.date))") }
        for f in d.fogSpans {
            s.append((f.named ? "Fog" : "Fog, visibility under 1 mile,") + " \(fromTo(f.start, f.end, now: d.date))")
        }
        if let t = d.thunderPeak { s.append("Chance of thunder \(number(t.value, maxFraction: 0)) percent") }
        return s
    }

    /// "from 2 AM to 8 AM", "tomorrow from 2 AM to 8 AM", "from 10 PM to tomorrow at 4 AM".
    func fromTo(_ a: Date, _ b: Date, now: Date) -> String {
        let da = day(a, now: now), db = day(b, now: now)
        let lead = da.isEmpty ? "" : (da == "tomorrow" ? "tomorrow " : "on \(da) ")
        let end = da == db ? clock(b) : when(b, now: now)
        return "\(lead)from \(clock(a)) to \(end)"
    }

    /// "Wave readings are 4 hours old and may be out of date."
    private func staleLine(_ g: SeaGraph, _ d: StationSnapshot.Display) -> String? {
        let (stale, time, name) = g == .waves ? (d.wavesStale, d.waveTime, "Wave readings") : (d.windStale, d.windTime, g == .wind ? "Wind readings" : "Weather readings")
        guard stale, let time else { return nil }
        return "\(name) are \(duration(from: time, to: d.date)) old and may be out of date"
    }
}

public extension StationSnapshot.Display {
    /// Time of the wave reading the widgets show (WVHT with DPD from the same row when there is one).
    var waveTime: Date? { waves?.wavePair?.time ?? waves?.waveHeightFeet?.time }
    var windTime: Date? { wind?.windSpeedKnots?.time ?? wind?.gustKnots?.time }
    var wavesStale: Bool { isStale(waveTime) }
    var windStale: Bool { isStale(windTime) }
}
