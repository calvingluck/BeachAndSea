import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// USCG bar conditions, as published by NWS Portland at https://www.weather.gov/pqr/allbars.
/// The page renders this XML feed with JavaScript. NWS has warned the reports "may become
/// unavailable in the near future", so callers must tolerate failures.
public struct BarClient: Sendable {
    public static let feedURL = "https://www.weather.gov/source/pqr/barcams/AllBars.xml"
    public static let maxDistanceNM = 40.0
    public static let maxReportAge: TimeInterval = 24 * 3600

    public var http: HTTPClient
    public init(http: HTTPClient = HTTPClient()) { self.http = http }

    public func reports() async throws -> [BarReport] {
        try BarParser.reports(try await http.data(Self.feedURL))
    }

    /// Nearest bar in the feed within 40 nm of the point, with its current report.
    public func nearestReport(latitude: Double, longitude: Double) async throws -> BarReport? {
        guard let (bar, dist) = Bar.nearest(latitude: latitude, longitude: longitude, withinNM: Self.maxDistanceNM) else { return nil }
        guard var report = try await reports().first(where: { $0.name.caseInsensitiveCompare(bar.name) == .orderedSame }) else { return nil }
        report.distanceNM = dist
        return report
    }
}

public struct Bar: Hashable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double

    /// Approximate bar (river/harbor entrance) positions for the bars in the feed. The feed itself has no coordinates.
    public static let all: [Bar] = [
        Bar(name: "Quillayute River", latitude: 47.913, longitude: -124.637),
        Bar(name: "Grays Harbor", latitude: 46.918, longitude: -124.128),
        Bar(name: "Cape Disappointment", latitude: 46.262, longitude: -124.060),
        Bar(name: "Tillamook Bay", latitude: 45.566, longitude: -123.953),
        Bar(name: "Depoe Bay", latitude: 44.809, longitude: -124.063),
        Bar(name: "Yaquina Bay", latitude: 44.610, longitude: -124.075),
        Bar(name: "Siuslaw River", latitude: 44.017, longitude: -124.137),
        Bar(name: "Umpqua River", latitude: 43.670, longitude: -124.213),
        Bar(name: "Coos Bay", latitude: 43.353, longitude: -124.345),
        Bar(name: "Coquille River", latitude: 43.124, longitude: -124.430),
        Bar(name: "Rogue River", latitude: 42.418, longitude: -124.429),
        Bar(name: "Chetco River", latitude: 42.041, longitude: -124.272),
        Bar(name: "Crescent City Harbor", latitude: 41.743, longitude: -124.184),
        Bar(name: "Humboldt Bay", latitude: 40.766, longitude: -124.240),
        Bar(name: "Noyo River", latitude: 39.427, longitude: -123.812),
        Bar(name: "Morro Bay", latitude: 35.365, longitude: -120.862),
    ]

    public static func nearest(latitude: Double, longitude: Double, withinNM maxNM: Double) -> (Bar, Double)? {
        all.map { ($0, Geo.distanceNM(lat1: latitude, lon1: longitude, lat2: $0.latitude, lon2: $0.longitude)) }
            .filter { $0.1 <= maxNM }
            .min { $0.1 < $1.1 }
    }
}

public extension BarReport {
    /// Restricted or closed, from a report fresh enough to trust. "Temporarily Unmanned"
    /// stations (some with reports years old) and "No Restrictions" don't count.
    func isRestricted(now: Date) -> Bool {
        let s = status.lowercased()
        guard s.contains("restrict") || s.contains("closed"), !s.contains("no restriction") else { return false }
        guard let time, now.timeIntervalSince(time) <= BarClient.maxReportAge else { return false }
        return true
    }

    public var isClosed: Bool { status.lowercased().contains("closed") }

    /// The "Recreational:..." part of "Recreational:ALL / Uninspected Passenger Vessels:ALL".
    var recreationalRestriction: String? {
        for part in restrictions.components(separatedBy: "/") {
            let bits = part.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count == 2, bits[0].lowercased().hasPrefix("recreational") { return bits[1] }
        }
        return nil
    }
}

public enum BarParser {
    public static func reports(_ data: Data) throws -> [BarReport] {
        let delegate = Delegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw TideKitError.parse(parser.parserError?.localizedDescription ?? "AllBars.xml") }
        return delegate.reports
    }

    private final class Delegate: NSObject, XMLParserDelegate {
        var reports: [BarReport] = []
        private var current: [String: String]?
        private var text = ""
        private let pacific = TimeZone(identifier: "America/Los_Angeles")!

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes: [String: String] = [:]) {
            if elementName == "barstatus" { current = [:] }
            text = ""
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            if elementName == "barstatus", let c = current {
                reports.append(BarReport(
                    name: c["name"] ?? "",
                    time: c["time"].flatMap { DateParsing.mdyhms($0, timeZone: pacific) },
                    status: c["status"] ?? "",
                    restrictions: c["restrictions"] ?? "",
                    conditions: c["conditions"] ?? ""
                ))
                current = nil
            } else if current != nil {
                current?[elementName] = text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
    }
}
