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
        let scanned = scanPoints(data)
        if !scanned.isEmpty { return scanned }
        // Nothing scanned (an error answer, or an unexpected layout): the decoder reports it.
        return try predictions(data).compactMap { p in
            guard let t = DateParsing.ymdhm(p.t), let v = Double(p.v) else { return nil }
            return TidePoint(time: t, height: v)
        }
    }

    /// Reads `{"t":"2026-11-27 00:00", "v":"4.722"}` entries straight from the bytes. Three months of
    /// 6-minute predictions are ~23,000 entries: JSONDecoder took ~9.5 MB for them, which with the rest of
    /// a refresh pushed the widget extension past its ~30 MB limit (session 10). This takes ~0.4 MB.
    static func scanPoints(_ data: Data) -> [TidePoint] {
        var pts: [TidePoint] = []
        pts.reserveCapacity(data.count / 34)
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let b = raw.bindMemory(to: UInt8.self)
            let c = b.count
            let quote: UInt8 = 0x22
            /// Reads `len` digits at `i`, or nil if any isn't a digit.
            func digits(_ i: inout Int, _ len: Int) -> Int? {
                guard i + len <= c else { return nil }
                var v = 0
                for _ in 0..<len {
                    let d = Int(b[i]) - 48
                    guard (0...9).contains(d) else { return nil }
                    v = v * 10 + d
                    i += 1
                }
                return v
            }
            /// True if `"k":` starts at `i`.
            func key(_ i: Int, _ k: UInt8) -> Bool {
                i + 3 < c && b[i] == quote && b[i + 1] == k && b[i + 2] == quote && b[i + 3] == 0x3A
            }
            var i = 0
            while i < c {
                guard key(i, 0x74) else { i += 1; continue } // "t":
                var j = i + 4
                while j < c, b[j] != quote { j += 1 }
                j += 1
                // yyyy-MM-dd HH:mm, separators skipped.
                guard let y = digits(&j, 4) else { i = j; continue }
                j += 1
                guard let mo = digits(&j, 2) else { i = j; continue }
                j += 1
                guard let d = digits(&j, 2) else { i = j; continue }
                j += 1
                guard let h = digits(&j, 2) else { i = j; continue }
                j += 1
                guard let mi = digits(&j, 2) else { i = j; continue }
                // Then "v":"<number>" within the same entry.
                while j < c, b[j] != 0x7D, !key(j, 0x76) { j += 1 }
                guard key(j, 0x76) else { i = j; continue }
                j += 4
                while j < c, b[j] != quote { j += 1 }
                j += 1
                let start = j
                while j < c, b[j] != quote { j += 1 }
                guard j < c else { break }
                if let v = Double(String(decoding: UnsafeBufferPointer(rebasing: b[start..<j]), as: UTF8.self)) {
                    pts.append(TidePoint(time: DateParsing.gmt(y, mo, d, h, mi), height: v))
                }
                i = j + 1
            }
        }
        return pts
    }
}
