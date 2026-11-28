import Foundation

/// NWS gridded forecast (api.weather.gov/gridpoints) at the wave buoy, for the future half of the Sea
/// widget's graphs. Values are in the API's units: m, s, km/h, degrees, °C.
/// There's no forecast for APD, pressure, water temperature or the 10 m / 20 m wind speeds
/// (`pressure` exists in the grid but is empty).
public struct SeaForecast: Codable, Sendable {
    public struct Span: Codable, Hashable, Sendable {
        public var start: Date
        public var end: Date
        public var value: Double
        public init(start: Date, end: Date, value: Double) {
            self.start = start
            self.end = end
            self.value = value
        }
    }

    /// The NWS grid fields kept.
    public static let fields = ["waveHeight", "wavePeriod", "windWaveHeight", "primarySwellHeight",
                                "windSpeed", "windGust", "windDirection", "temperature", "heatIndex",
                                // The Weather graph's forecast side (session 7): feels like, rain, thunder, fog.
                                "apparentTemperature", "probabilityOfPrecipitation", "probabilityOfThunder", "visibility",
                                "weather"]
    /// Forecast visibility below this (1 statute mile) shows as fog.
    public static let fogVisibilityMiles = 1.0

    public var fetchedAt: Date
    /// e.g. https://api.weather.gov/gridpoints/PQR/44,78
    public var gridURL: String
    /// The point the grid was looked up for (the wave buoy, or the location without one).
    public var latitude: Double
    public var longitude: Double
    public var spans: [String: [Span]]
    /// Past rain and fog at the nearest airport weather station (session 7); nil if none.
    public var observed: ObservedWeather?

    public init(fetchedAt: Date, gridURL: String, latitude: Double, longitude: Double, spans: [String: [Span]]) {
        self.fetchedAt = fetchedAt
        self.gridURL = gridURL
        self.latitude = latitude
        self.longitude = longitude
        self.spans = spans
    }

    /// Hourly points in display units (ft, kt, °F; s and degrees as-is) from `from` onward.
    /// Keys match the buoy fields: WVHT, DPD, WWH, SwH, WSPD, GST, WDIR, ATMP; plus HEAT (NWS heat index),
    /// FEEL (apparent temperature, °F), POP and THDR (chance of rain and thunder, %), VISMI (visibility,
    /// statute miles) and FOG (1 where the NWS weather names fog, else 0). PRES (GFS sea-level pressure,
    /// hPa) and W3SwH / W3SwP (WaveWatch III swell height, ft, and period, s) come from NOAA models.
    public func series(_ buoyKey: String, from: Date, to: Date) -> [BuoyReading] {
        let (field, convert): (String, (Double) -> Double) = switch buoyKey {
        case "WVHT": ("waveHeight", Units.feet(fromMeters:))
        case "DPD": ("wavePeriod", { $0 })
        case "WWH": ("windWaveHeight", Units.feet(fromMeters:))
        case "SwH": ("primarySwellHeight", Units.feet(fromMeters:))
        case "WSPD": ("windSpeed", { $0 / 1.852 })
        case "GST": ("windGust", { $0 / 1.852 })
        case "WDIR": ("windDirection", { $0 })
        case "ATMP": ("temperature", Units.fahrenheit(fromCelsius:))
        case "HEAT": ("heatIndex", Units.fahrenheit(fromCelsius:))
        case "FEEL": ("apparentTemperature", Units.fahrenheit(fromCelsius:))
        case "POP": ("probabilityOfPrecipitation", { $0 })
        case "THDR": ("probabilityOfThunder", { $0 })
        case "VISMI": ("visibility", { $0 / 1609.344 })
        case "FOG": ("weather", { $0 })
        // From NOAA models via ERDDAP (`ModelForecastClient`), merged into `spans`.
        case "PRES": ("pressure", { $0 })
        case "W3SwH": ("ww3SwellHeight", Units.feet(fromMeters:))
        case "W3SwP": ("ww3SwellPeriod", { $0 })
        default: ("", { $0 })
        }
        var out: [BuoyReading] = []
        for span in spans[field] ?? [] where span.end > from && span.start < to {
            // Whole hours from the span's start, so times read 07:00 rather than 07:39.
            var t = span.start
            while t < from { t += 3600 }
            while t < min(span.end, to) {
                out.append(.init(value: convert(span.value), time: t))
                t += 3600
            }
        }
        return out
    }
}

public extension NWSClient {
    /// The forecast grid covering a point, e.g. .../gridpoints/PQR/44,78. Works over coastal waters.
    func gridURL(latitude: Double, longitude: Double) async throws -> String {
        let url = String(format: "https://api.weather.gov/points/%.4f,%.4f", latitude, longitude)
        let data = try await http.data(url, accept: "application/geo+json")
        struct Point: Decodable { struct P: Decodable { var forecastGridData: String? }; var properties: P }
        guard let grid = try JSONDecoder().decode(Point.self, from: data).properties.forecastGridData else {
            throw TideKitError.api("No forecast grid at \(latitude),\(longitude)")
        }
        return grid
    }

    func seaForecast(gridURL: String, latitude: Double, longitude: Double, now: Date) async throws -> SeaForecast {
        try NWSParser.seaForecast(try await http.data(gridURL, accept: "application/geo+json"),
                                  gridURL: gridURL, latitude: latitude, longitude: longitude, now: now)
    }
}

public extension NWSParser {
    static func seaForecast(_ data: Data, gridURL: String, latitude: Double, longitude: Double, now: Date) throws -> SeaForecast {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let props = root["properties"] as? [String: Any] else { throw TideKitError.parse("gridpoints") }
        var spans: [String: [SeaForecast.Span]] = [:]
        for field in SeaForecast.fields {
            guard let values = (props[field] as? [String: Any])?["values"] as? [[String: Any]] else { continue }
            spans[field] = values.compactMap { v in
                guard let valid = v["validTime"] as? String, let (start, end) = validTime(valid) else { return nil }
                if field == "weather" {
                    // A list of conditions ("rain", "fog"…); kept as 1 when any is fog.
                    let items = v["value"] as? [[String: Any]] ?? []
                    let fog = items.contains { ($0["weather"] as? String)?.contains("fog") == true }
                    return .init(start: start, end: end, value: fog ? 1 : 0)
                }
                guard let value = v["value"] as? Double else { return nil }
                return .init(start: start, end: end, value: value)
            }
        }
        return SeaForecast(fetchedAt: now, gridURL: gridURL, latitude: latitude, longitude: longitude, spans: spans)
    }

    /// "2026-11-26T08:00:00+00:00/P1DT6H" → (start, start + 30 h).
    static func validTime(_ s: String) -> (Date, Date)? {
        let parts = s.split(separator: "/")
        guard parts.count == 2, let start = DateParsing.iso8601(String(parts[0])) else { return nil }
        var seconds: TimeInterval = 0
        var number = ""
        var inTime = false
        for c in parts[1] {
            switch c {
            case "P": continue
            case "T": inTime = true
            case "0"..."9", ".": number.append(c)
            default:
                let n = Double(number) ?? 0
                number = ""
                switch (c, inTime) {
                case ("D", _): seconds += n * 86400
                case ("H", true): seconds += n * 3600
                case ("M", true): seconds += n * 60
                case ("S", true): seconds += n
                default: break
                }
            }
        }
        return seconds > 0 ? (start, start + seconds) : nil
    }
}
