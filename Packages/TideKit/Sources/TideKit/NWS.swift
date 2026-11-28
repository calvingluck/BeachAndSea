import Foundation

/// National Weather Service API (api.weather.gov): forecast zones and active alerts.
public struct NWSClient: Sendable {
    public var http: HTTPClient

    public init(http: HTTPClient = HTTPClient()) { self.http = http }

    private func zones(type: String, lat: Double, lon: Double) async throws -> [String] {
        let url = String(format: "https://api.weather.gov/zones?type=%@&point=%.4f,%.4f", type, lat, lon)
        return try NWSParser.zoneIDs(try await http.data(url, accept: "application/geo+json"))
    }

    /// Marine zone containing the point (e.g. PZZ252, "Coastal waters ... out 10 nm").
    public func marineZone(latitude: Double, longitude: Double) async throws -> String? {
        try await probe(latitude: latitude, longitude: longitude) { lat, lon in
            if let z = try await zones(type: "coastal", lat: lat, lon: lon).first { return z }
            return try await zones(type: "offshore", lat: lat, lon: lon).first
        }
    }

    /// Land ("public") zone on the beach near the point (e.g. ORZ001). Beach Hazards, Sneaker Wave
    /// and High Surf alerts are issued here, not for the marine zone. Tide stations often sit
    /// just over the water, so this searches outward until it hits land.
    public func shoreZone(latitude: Double, longitude: Double) async throws -> String? {
        try await probe(latitude: latitude, longitude: longitude) { lat, lon in
            try await zones(type: "public", lat: lat, lon: lon).first
        }
    }

    /// County (ORC041) or fire-weather zone (ORZ681) at the nearest land. Flash flood, flood, tornado and
    /// severe thunderstorm alerts are issued by county; Red Flag alerts by fire zone.
    public func landZone(type: String, latitude: Double, longitude: Double) async throws -> String? {
        try await probe(latitude: latitude, longitude: longitude) { lat, lon in
            try await zones(type: type, lat: lat, lon: lon).first
        }
    }

    /// Try the point itself, then rings of 8 compass points at increasing distance (~1–15 km).
    private func probe(latitude: Double, longitude: Double, _ lookup: (Double, Double) async throws -> String?) async throws -> String? {
        if let z = try await lookup(latitude, longitude) { return z }
        let lonScale = 1 / max(0.2, cos(latitude * .pi / 180))
        for radius in [0.01, 0.03, 0.06, 0.1, 0.15] {
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                if let z = try await lookup(latitude + radius * sin(a), longitude + radius * cos(a) * lonScale) { return z }
            }
        }
        return nil
    }

    /// Text forecast for a zone. Works for marine zones (coastal and offshore) as well as land zones.
    public func zoneForecast(zone: String) async throws -> ZoneForecast {
        let url = "https://api.weather.gov/zones/forecast/\(zone.uppercased())/forecast"
        return try NWSParser.zoneForecast(try await http.data(url, accept: "application/geo+json"), zone: zone.uppercased())
    }

    /// The 7-day forecast for a point on land, as on forecast.weather.gov's MapClick page.
    public func pointForecast(latitude: Double, longitude: Double) async throws -> PointForecast {
        let url = String(format: "https://api.weather.gov/points/%.4f,%.4f", latitude, longitude)
        let (forecastURL, place) = try NWSParser.pointInfo(try await http.data(url, accept: "application/geo+json"))
        return try NWSParser.pointForecast(try await http.data(forecastURL, accept: "application/geo+json"),
                                           place: place, latitude: latitude, longitude: longitude)
    }

    public func activeAlerts(zones: [String]) async throws -> [NWSAlert] {
        guard !zones.isEmpty else { return [] }
        let url = "https://api.weather.gov/alerts/active?zone=" + zones.joined(separator: ",")
        return try NWSParser.alerts(try await http.data(url, accept: "application/geo+json"))
    }
}

public enum NWSParser {
    private struct ZonesResponse: Decodable {
        struct F: Decodable { struct P: Decodable { let id: String }; let properties: P }
        let features: [F]?
    }

    private struct AlertsResponse: Decodable {
        struct F: Decodable {
            struct P: Decodable {
                struct G: Decodable { let UGC: [String]? }
                struct Params: Decodable { let NWSheadline: [String]? }
                let id: String
                let event: String
                let headline: String?
                let description: String?
                let instruction: String?
                let severity: String?
                let status: String?
                let messageType: String?
                let onset: String?
                let effective: String?
                let ends: String?
                let expires: String?
                let geocode: G?
                let parameters: Params?
            }
            let properties: P
        }
        let features: [F]
    }

    private struct ForecastResponse: Decodable {
        struct P: Decodable {
            struct Period: Decodable { let name: String; let detailedForecast: String }
            let updated: String?
            /// Point (gridpoint) forecasts say `updateTime` instead.
            let updateTime: String?
            let periods: [Period]?
        }
        let properties: P
    }

    public static func zoneForecast(_ data: Data, zone: String) throws -> ZoneForecast {
        let p = try JSONDecoder().decode(ForecastResponse.self, from: data).properties
        return ZoneForecast(
            zone: zone,
            updated: DateParsing.iso8601(p.updated),
            periods: (p.periods ?? []).map { .init(name: $0.name, text: $0.detailedForecast) }
        )
    }

    /// From /points: the forecast URL and the place NWS names ("Lincoln City, OR").
    static func pointInfo(_ data: Data) throws -> (String, String?) {
        struct R: Decodable {
            struct P: Decodable {
                struct Rel: Decodable { struct Q: Decodable { let city: String?; let state: String? }; let properties: Q }
                let forecast: String?
                let relativeLocation: Rel?
            }
            let properties: P
        }
        let p = try JSONDecoder().decode(R.self, from: data).properties
        guard let f = p.forecast else { throw TideKitError.api("No NWS forecast for this point") }
        let q = p.relativeLocation?.properties
        let place = [q?.city, q?.state].compactMap { $0 }.joined(separator: ", ")
        return (f, place.isEmpty ? nil : place)
    }

    public static func pointForecast(_ data: Data, place: String?, latitude: Double, longitude: Double) throws -> PointForecast {
        let p = try JSONDecoder().decode(ForecastResponse.self, from: data).properties
        return PointForecast(place: place, latitude: latitude, longitude: longitude,
                             updated: DateParsing.iso8601(p.updateTime ?? p.updated),
                             periods: (p.periods ?? []).map { .init(name: $0.name, text: $0.detailedForecast) })
    }

    public static func zoneIDs(_ data: Data) throws -> [String] {
        (try JSONDecoder().decode(ZonesResponse.self, from: data).features ?? []).map(\.properties.id)
    }

    public static func alerts(_ data: Data) throws -> [NWSAlert] {
        try JSONDecoder().decode(AlertsResponse.self, from: data).features.compactMap { f in
            let p = f.properties
            guard (p.status ?? "Actual") == "Actual", p.messageType != "Cancel" else { return nil }
            return NWSAlert(
                id: p.id,
                event: p.event,
                headline: p.headline ?? p.event,
                nwsHeadline: p.parameters?.NWSheadline?.first,
                description: p.description ?? "",
                instruction: p.instruction,
                severity: p.severity ?? "Unknown",
                onset: DateParsing.iso8601(p.onset ?? p.effective),
                // `expires` is when the product is superseded; `ends` is when the hazard ends.
                ends: DateParsing.iso8601(p.ends ?? p.expires),
                zones: p.geocode?.UGC ?? []
            )
        }
    }
}
