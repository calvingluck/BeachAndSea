import Foundation

/// Human-readable labels and display units for NDBC realtime2 fields (.txt and .spec).
/// See https://www.ndbc.noaa.gov/faq/measdes.shtml
public enum BuoyFields {
    public struct Field: Sendable {
        public var code: String
        public var label: String
        /// Converts NDBC's native value to the display value and unit.
        public var format: @Sendable (Double) -> (value: String, unit: String)
    }

    /// One formatted reading: "Wave Height (WVHT): 11.5 ft".
    public struct Line: Hashable, Sendable, Identifiable {
        public var code: String
        public var label: String
        public var value: String
        public var unit: String
        public var time: Date
        public var id: String { code }
    }

    private static func fixed(_ v: Double, _ digits: Int) -> String { String(format: "%.\(digits)f", v) }
    private static func signed(_ v: Double, _ digits: Int) -> String { (v > 0 ? "+" : "") + fixed(v, digits) }
    private static let hPaPerInHg = 33.8638866667

    private static func f(_ code: String, _ label: String, _ format: @escaping @Sendable (Double) -> (String, String)) -> Field {
        Field(code: code, label: label, format: { let r = format($0); return (r.0, r.1) })
    }

    /// Display order: waves first (they matter most for the beach), then wind, then the rest.
    public static let all: [Field] = [
        f("WVHT", "Wave Height") { (fixed(Units.feet(fromMeters: $0), 1), "ft") },
        f("DPD", "Dominant Wave Period") { (fixed($0, 0), "s") },
        f("APD", "Average Wave Period") { (fixed($0, 1), "s") },
        f("MWD", "Mean Wave Direction") { ("\(Units.compass($0)) \(fixed($0, 0))", "°T") },
        f("SwH", "Swell Height") { (fixed(Units.feet(fromMeters: $0), 1), "ft") },
        f("SwP", "Swell Period") { (fixed($0, 1), "s") },
        f("WWH", "Wind Wave Height") { (fixed(Units.feet(fromMeters: $0), 1), "ft") },
        f("WWP", "Wind Wave Period") { (fixed($0, 1), "s") },
        f("GST", "Wind Gust") { (fixed(Units.knots(fromMetersPerSecond: $0), 0), "kt") },
        f("WSPD", "Wind Speed") { (fixed(Units.knots(fromMetersPerSecond: $0), 0), "kt") },
        f("WDIR", "Wind Direction") { ("\(Units.compass($0)) \(fixed($0, 0))", "°T") },
        f("PRES", "Sea Level Pressure") { (fixed($0 / hPaPerInHg, 2), "inHg") },
        f("PTDY", "Pressure Tendency (3 h)") { (signed($0 / hPaPerInHg, 2), "inHg") },
        f("ATMP", "Air Temperature") { (fixed(Units.fahrenheit(fromCelsius: $0), 0), "°F") },
        f("WTMP", "Water Temperature") { (fixed(Units.fahrenheit(fromCelsius: $0), 0), "°F") },
        f("DEWP", "Dew Point") { (fixed(Units.fahrenheit(fromCelsius: $0), 0), "°F") },
        f("VIS", "Visibility") { (fixed($0, 1), "nmi") },
        f("TIDE", "Water Level") { (fixed($0, 1), "ft") },
    ]

    /// Text-valued fields from the .spec file.
    public static let textLabels: [(code: String, label: String)] = [
        ("SwD", "Swell Direction"),
        ("WWD", "Wind Wave Direction"),
        ("STEEPNESS", "Wave Steepness"),
    ]

    /// Every field the station reported, labeled, in display order. Unknown fields are listed last with their raw code.
    public static func lines(_ obs: BuoyObservations) -> [Line] {
        var out: [Line] = []
        var seen = Set<String>()
        for field in all {
            guard let r = obs.latest[field.code] else { continue }
            let (v, u) = field.format(r.value)
            out.append(Line(code: field.code, label: field.label, value: v, unit: u, time: r.time))
            seen.insert(field.code)
        }
        for (code, label) in textLabels {
            guard let r = obs.latestText[code] else { continue }
            let value = code == "STEEPNESS" ? r.value.replacingOccurrences(of: "_", with: " ").lowercased() : r.value
            out.append(Line(code: code, label: label, value: value, unit: "", time: r.time))
            seen.insert(code)
        }
        for (code, r) in obs.latest.sorted(by: { $0.key < $1.key }) where !seen.contains(code) {
            out.append(Line(code: code, label: code, value: fixed(r.value, 2), unit: "", time: r.time))
        }
        for (code, r) in obs.latestText.sorted(by: { $0.key < $1.key }) where !seen.contains(code) {
            out.append(Line(code: code, label: code, value: r.value, unit: "", time: r.time))
        }
        return out
    }
}
