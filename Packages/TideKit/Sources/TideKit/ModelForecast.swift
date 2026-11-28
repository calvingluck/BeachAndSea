import Foundation

/// NOAA model forecasts at a point from NOAA CoastWatch's ERDDAP (which hands the request to PacIOOS,
/// a NOAA-funded ocean data service), for the series the NWS grid doesn't forecast (session 7):
/// mean sea-level pressure from GFS (every 3 h) and swell height and period from WaveWatch III (hourly).
public struct ModelForecastClient: Sendable {
    public var http: HTTPClient
    public static let base = "https://coastwatch.pfeg.noaa.gov/erddap/griddap/"

    public init(http: HTTPClient = HTTPClient()) { self.http = http }

    /// GFS mean sea-level pressure, as spans in hPa keyed "pressure".
    public func pressure(latitude: Double, longitude: Double, from: Date, to: Date) async throws -> [SeaForecast.Span] {
        let url = Self.base + "NCEP_Global_Best.csv?prmslmsl" + Self.range(from, to) + Self.point(latitude, longitude)
        let rows = try ModelForecastParser.rows(try await http.data(url))
        return ModelForecastParser.spans(rows, column: "prmslmsl", step: 3 * 3600) { $0 / 100 }
    }

    /// WaveWatch III swell significant height (m) and peak period (s), as spans keyed "ww3SwellHeight"
    /// and "ww3SwellPeriod".
    public func swell(latitude: Double, longitude: Double, from: Date, to: Date) async throws -> [String: [SeaForecast.Span]] {
        let r = Self.range(from, to) + "%5B(0.0)%5D" + Self.point(latitude, longitude)
        let url = Self.base + "NWW3_Global_Best.csv?shgt" + r + ",sper" + r
        let rows = try ModelForecastParser.rows(try await http.data(url))
        return ["ww3SwellHeight": ModelForecastParser.spans(rows, column: "shgt", step: 3600) { $0 },
                "ww3SwellPeriod": ModelForecastParser.spans(rows, column: "sper", step: 3600) { $0 }]
    }

    static func range(_ a: Date, _ b: Date) -> String {
        let f = ISO8601DateFormatter()
        return "%5B(\(f.string(from: a))):(\(f.string(from: b)))%5D"
    }

    /// ERDDAP's grids here run 0…360° east.
    static func point(_ lat: Double, _ lon: Double) -> String {
        String(format: "%%5B(%.2f)%%5D%%5B(%.2f)%%5D", lat, lon < 0 ? lon + 360 : lon)
    }
}

enum ModelForecastParser {
    /// ERDDAP .csv: a header row, a units row, then data. Rows as column → text.
    static func rows(_ data: Data) throws -> [[String: String]] {
        let lines = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
        guard lines.count >= 2, lines[0].hasPrefix("time") else { throw TideKitError.parse("ERDDAP csv") }
        let header = lines[0].split(separator: ",").map(String.init)
        return lines.dropFirst(2).map { line in
            let cols = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            return Dictionary(uniqueKeysWithValues: zip(header, cols))
        }
    }

    static func spans(_ rows: [[String: String]], column: String, step: TimeInterval, convert: (Double) -> Double) -> [SeaForecast.Span] {
        rows.compactMap { r in
            guard let t = r["time"].flatMap(DateParsing.iso8601), let v = r[column].flatMap(Double.init), v.isFinite else { return nil }
            return .init(start: t, end: t + step, value: convert(v))
        }
    }
}
