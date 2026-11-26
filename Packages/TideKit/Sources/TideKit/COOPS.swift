import Foundation

/// NOAA CO-OPS (Tides & Currents) predictions and station metadata.
/// Docs: https://api.tidesandcurrents.noaa.gov/api/prod/
public struct COOPSClient: Sendable {
    public var http: HTTPClient
    public static let application = "BeachAndSea"

    public init(http: HTTPClient = HTTPClient()) { self.http = http }

    public func stations() async throws -> [TideStation] {
        let data = try await http.data("https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations.json?type=tidepredictions")
        return try COOPSParser.stations(data)
    }

    public enum Interval: String, Sendable { case hilo, sixMinute = "6" }

    /// Predictions in feet relative to MLLW, times in UTC.
    public func predictionsData(station: String, from: Date, to: Date, interval: Interval) async throws -> Data {
        let url = "https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?product=predictions"
            + "&station=\(station)&begin_date=\(DateParsing.yyyymmdd(from))&end_date=\(DateParsing.yyyymmdd(to))"
            + "&datum=MLLW&units=english&time_zone=gmt&interval=\(interval.rawValue)&format=json"
            + "&application=\(Self.application)"
        return try await http.data(url)
    }

    public func events(station: String, from: Date, to: Date) async throws -> [TideEvent] {
        try await retrying { try COOPSParser.events(try await predictionsData(station: station, from: from, to: to, interval: .hilo)) }
    }

    public func sixMinute(station: String, from: Date, to: Date) async throws -> [TidePoint] {
        try await retrying { try COOPSParser.points(try await predictionsData(station: station, from: from, to: to, interval: .sixMinute)) }
    }

    /// CO-OPS occasionally answers a valid request with a spurious "No Predictions data was found"; retry once.
    private func retrying<T>(_ op: () async throws -> T) async throws -> T {
        do { return try await op() } catch {
            try await Task.sleep(for: .seconds(1.5))
            return try await op()
        }
    }
}

public enum COOPSParser {
    private struct StationsResponse: Decodable {
        struct S: Decodable {
            let id: String
            let name: String
            let state: String?
            let lat: Double
            let lng: Double
            let type: String?
        }
        let stations: [S]
    }

    private struct PredictionsResponse: Decodable {
        struct P: Decodable { let t: String; let v: String; let type: String? }
        struct E: Decodable { let message: String }
        let predictions: [P]?
        let error: E?
    }

    public static func stations(_ data: Data) throws -> [TideStation] {
        try JSONDecoder().decode(StationsResponse.self, from: data).stations.map {
            TideStation(id: $0.id, name: $0.name, state: $0.state ?? "", latitude: $0.lat, longitude: $0.lng, isReference: $0.type == "R")
        }
    }

    private static func predictions(_ data: Data) throws -> [PredictionsResponse.P] {
        let r = try JSONDecoder().decode(PredictionsResponse.self, from: data)
        if let e = r.error { throw TideKitError.api(e.message) }
        return r.predictions ?? []
    }

    public static func events(_ data: Data) throws -> [TideEvent] {
        try predictions(data).compactMap { p in
            guard let t = DateParsing.ymdhm(p.t), let v = Double(p.v),
                  let k = p.type.flatMap(TideEvent.Kind.init(rawValue:)) else { return nil }
            return TideEvent(time: t, height: v, kind: k)
        }
    }

    public static func points(_ data: Data) throws -> [TidePoint] {
        try predictions(data).compactMap { p in
            guard let t = DateParsing.ymdhm(p.t), let v = Double(p.v) else { return nil }
            return TidePoint(time: t, height: v)
        }
    }
}
