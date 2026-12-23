import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum TideKitError: Error, LocalizedError, Sendable {
    case http(url: String, status: Int)
    case api(String)
    case parse(String)

    public var errorDescription: String? {
        switch self {
        case let .http(url, status): "HTTP \(status) from \(URL(string: url)?.host() ?? url)"
        case let .api(message): message
        case let .parse(message): "Couldn't read data: \(message)"
        }
    }
}

/// Thin async HTTP client. NWS asks every app for a User-Agent naming the app and a contact,
/// so it can reach the developer instead of blocking traffic. The contact is the app's own
/// support address, chosen by the developer for this purpose.
public struct HTTPClient: Sendable {
    public static let defaultUserAgent = "BeachAndSea/1.0.1 (https://calvingluck.github.io/BeachAndSea; BeachAndSea@gluck.cc)"

    public var session: URLSession
    public var userAgent: String
    public var timeout: TimeInterval

    /// The session for NOAA requests saves nothing to disk (session 11): requests always load fresh data, so
    /// the system's network cache was written and never read, and its addresses hold the beach's position.
    /// Offline, the app shows its own saved snapshots (SharedStore). No cookies either; NOAA's APIs don't need them.
    public static let noCacheSession: URLSession = {
        // Clears what earlier versions left in the shared cache.
        URLCache.shared.removeAllCachedResponses()
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

    public init(session: URLSession = HTTPClient.noCacheSession, userAgent: String = HTTPClient.defaultUserAgent, timeout: TimeInterval = 20) {
        self.session = session
        self.userAgent = userAgent
        self.timeout = timeout
    }

    public func data(_ urlString: String, accept: String? = nil) async throws -> Data {
        guard let url = URL(string: urlString) else { throw TideKitError.api("Bad URL \(urlString)") }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let accept { req.setValue(accept, forHTTPHeaderField: "Accept") }
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TideKitError.http(url: urlString, status: http.statusCode)
        }
        return data
    }
}

enum DateParsing {
    /// Parses "yyyy-MM-dd HH:mm" in the given time zone without a (non-Sendable) DateFormatter.
    static func ymdhm(_ s: String, timeZone: TimeZone = .gmt) -> Date? {
        let parts = s.split(whereSeparator: { $0 == "-" || $0 == " " || $0 == ":" }).compactMap { Int($0) }
        guard parts.count >= 5 else { return nil }
        return components(parts[0], parts[1], parts[2], parts[3], parts[4], 0, timeZone)
    }

    /// Parses "M/d/yyyy H:mm:ss" (USCG bar feed).
    static func mdyhms(_ s: String, timeZone: TimeZone) -> Date? {
        let parts = s.split(whereSeparator: { $0 == "/" || $0 == " " || $0 == ":" }).compactMap { Int($0) }
        guard parts.count >= 5 else { return nil }
        return components(parts[2], parts[0], parts[1], parts[3], parts[4], parts.count > 5 ? parts[5] : 0, timeZone)
    }

    /// A GMT date by arithmetic (Howard Hinnant's days_from_civil), for parsing thousands of tide points.
    static func gmt(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ mi: Int) -> Date {
        let y2 = m <= 2 ? y - 1 : y
        let era = (y2 >= 0 ? y2 : y2 - 399) / 400
        let yoe = y2 - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        let days = era * 146097 + doe - 719468
        return Date(timeIntervalSince1970: Double(days * 86400 + h * 3600 + mi * 60))
    }

    static func components(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int, _ tz: TimeZone) -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))
    }

    static func iso8601(_ s: String?) -> Date? {
        guard let s else { return nil }
        return try? Date(s, strategy: .iso8601)
    }

    static func yyyymmdd(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .gmt
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year!, c.month!, c.day!)
    }
}
