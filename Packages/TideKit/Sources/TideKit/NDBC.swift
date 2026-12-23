import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// NOAA National Data Buoy Center realtime observations.
/// Formats: https://www.ndbc.noaa.gov/faq/measdes.shtml
public struct NDBCClient: Sendable {
    public var http: HTTPClient

    public init(http: HTTPClient = HTTPClient()) { self.http = http }

    public func activeStations() async throws -> [BuoyStation] {
        try NDBCParser.activeStations(try await http.data("https://www.ndbc.noaa.gov/activestations.xml"))
    }

    /// Standard meteorological data (WDIR WSPD GST WVHT DPD APD MWD PRES ATMP WTMP DEWP VIS PTDY TIDE).
    public func observations(station: String) async throws -> BuoyObservations {
        try await recent(station, "txt")
    }

    /// Derived values, including wind speed adjusted to 10 m and 20 m (WSPD10, WSPD20).
    public func derived(station: String) async throws -> BuoyObservations {
        let text = String(decoding: try await http.data("https://www.ndbc.noaa.gov/data/derived2/\(station.uppercased()).dmv"), as: UTF8.self)
        return NDBCParser.observations(text, stationID: station)
    }

    /// Spectral wave summary (swell vs. wind waves). Only wave buoys have it.
    public func spectral(station: String) async throws -> BuoyObservations {
        try await recent(station, "spec")
    }

    /// The 5-day file (about 8 KB compressed), else the 45-day one (about 70 KB) with the same rows: the app
    /// keeps 48 hours, and the size matters on slow links (1.0.1). Only a missing or empty 5-day file falls
    /// back; after a timeout or a lost connection a bigger download would only take longer.
    private func recent(_ station: String, _ type: String) async throws -> BuoyObservations {
        let id = station.uppercased()
        do {
            let obs = try await observations("5day2/\(id)_5day.\(type)", station: station)
            if !obs.latest.isEmpty { return obs }
        } catch TideKitError.http {}
        return try await observations("realtime2/\(id).\(type)", station: station)
    }

    private func observations(_ path: String, station: String) async throws -> BuoyObservations {
        let text = String(decoding: try await http.data("https://www.ndbc.noaa.gov/data/" + path), as: UTF8.self)
        return NDBCParser.observations(text, stationID: station)
    }
}

public enum NDBCParser {
    /// Fields kept as history for the Sea widget's graphs.
    public static let historyFields: Set<String> = ["WVHT", "DPD", "APD", "WDIR", "WSPD", "GST", "WSPD10", "WSPD20", "WTMP", "ATMP", "PRES", "DEWP",
                                                    // Swell (from the .spec file), for the run-up index graph.
                                                    "SwH", "SwP"]
    public static let historySpan: TimeInterval = 48 * 3600
    /// Points closer together than this are skipped, keeping snapshots small.
    public static let historySpacing: TimeInterval = 25 * 60

    /// Parse a realtime2 `.txt` or `.spec` file (or a derived2 `.dmv`). Rows are newest-first and very sparse
    /// (wind every 10 min, waves every 30–60), so each field keeps its own latest value and time.
    public static func observations(_ text: String, stationID: String, maxRows: Int = 400) -> BuoyObservations {
        var header: [String] = []
        var history: [String: [BuoyReading]] = [:]
        var newestRow: Date?
        var latest: [String: BuoyReading] = [:]
        var latestText: [String: BuoyTextReading] = [:]
        var pair: BuoyObservations.WavePair?
        var rows = 0

        for line in text.split(whereSeparator: \.isNewline) {
            let cols = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            guard !cols.isEmpty else { continue }
            if cols[0].hasPrefix("#") {
                if header.isEmpty { header = cols.map { $0.replacingOccurrences(of: "#", with: "") } }
                continue
            }
            guard header.count >= 5, cols.count >= 5, rows < maxRows else { continue }
            rows += 1
            guard let y = Int(cols[0]), let mo = Int(cols[1]), let d = Int(cols[2]),
                  let h = Int(cols[3]), let mi = Int(cols[4]),
                  let time = DateParsing.components(y, mo, d, h, mi, 0, .gmt) else { continue }

            if newestRow == nil { newestRow = time }
            let keepHistory = newestRow.map { $0.timeIntervalSince(time) <= historySpan } ?? false
            var rowValues: [String: Double] = [:]
            for (i, name) in header.enumerated().dropFirst(5) where i < cols.count {
                let raw = cols[i]
                if raw == "MM" || raw == "N/A" { continue }
                if let v = Double(raw) {
                    rowValues[name] = v
                    if keepHistory, historyFields.contains(name),
                       (history[name]?.last.map { $0.time.timeIntervalSince(time) >= historySpacing } ?? true) {
                        history[name, default: []].append(BuoyReading(value: v, time: time))
                    }
                    if latest[name] == nil { latest[name] = BuoyReading(value: v, time: time) }
                } else if latestText[name] == nil {
                    latestText[name] = BuoyTextReading(value: raw, time: time)
                }
            }
            if pair == nil, let wvht = rowValues["WVHT"], let dpd = rowValues["DPD"] {
                pair = .init(heightMeters: wvht, dominantPeriod: dpd, time: time)
            }
        }
        return BuoyObservations(stationID: stationID, latest: latest, latestText: latestText, wavePair: pair,
                                history: history.mapValues { Array($0.reversed()) })
    }

    public static func activeStations(_ data: Data) throws -> [BuoyStation] {
        let delegate = StationsXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw TideKitError.parse(parser.parserError?.localizedDescription ?? "activestations.xml") }
        return delegate.stations
    }

    private final class StationsXMLDelegate: NSObject, XMLParserDelegate {
        var stations: [BuoyStation] = []
        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes a: [String: String] = [:]) {
            guard elementName == "station", a["met"] == "y",
                  let id = a["id"], let lat = a["lat"].flatMap(Double.init), let lon = a["lon"].flatMap(Double.init) else { return }
            stations.append(BuoyStation(id: id, name: a["name"] ?? id, latitude: lat, longitude: lon, type: a["type"] ?? ""))
        }
    }
}

public extension Array where Element == BuoyStation {
    func nearest(toLatitude lat: Double, longitude lon: Double, withinNM maxNM: Double, limit: Int) -> [(BuoyStation, Double)] {
        map { ($0, Geo.distanceNM(lat1: lat, lon1: lon, lat2: $0.latitude, lon2: $0.longitude)) }
            .filter { $0.1 <= maxNM }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map { $0 }
    }
}
