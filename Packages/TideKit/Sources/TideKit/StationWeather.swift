import Foundation

/// Past rain and fog at the nearest NWS weather station (an airport such as Newport, KONP), for the
/// past side of the Weather graph (session 7). The buoys report neither.
public struct ObservedWeather: Codable, Sendable {
    public struct Observation: Codable, Hashable, Sendable {
        public var time: Date
        public var visibilityMeters: Double?
        public var rain: Bool
        public init(time: Date, visibilityMeters: Double?, rain: Bool) {
            self.time = time
            self.visibilityMeters = visibilityMeters
            self.rain = rain
        }
        /// Visibility under 1 mile, as on the forecast side.
        public var fog: Bool { visibilityMeters.map { $0 < SeaForecast.fogVisibilityMiles * 1609.344 } ?? false }
    }

    /// e.g. "KONP"
    public var stationID: String
    /// e.g. "Newport, Newport Municipal Airport"
    public var name: String
    public var latitude: Double
    public var longitude: Double
    /// Oldest first.
    public var observations: [Observation]

    public init(stationID: String, name: String, latitude: Double, longitude: Double, observations: [Observation]) {
        self.stationID = stationID
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.observations = observations
    }

    /// Stations farther than this from the beach aren't used.
    public static let maxDistanceNM = 25.0

    /// Times when each observation held (until the next one, at most an hour), merged.
    public func spans(from: Date, to: Date, where test: (Observation) -> Bool) -> [(start: Date, end: Date)] {
        var out: [(start: Date, end: Date)] = []
        let obs = observations.filter { $0.time <= to }
        for (i, o) in obs.enumerated() where test(o) {
            let next = i + 1 < obs.count ? obs[i + 1].time : o.time + 3600
            let start = max(o.time, from), end = min(next, o.time + 3600, to)
            guard end > start else { continue }
            if let last = out.last, last.end >= start {
                out[out.count - 1].end = max(last.end, end)
            } else {
                out.append((start, end))
            }
        }
        return out
    }
}

extension NWSClient {
    /// The nearest airport weather station (ASOS/AWOS: 4-letter IDs such as KONP; these report visibility
    /// and present weather) within 25 nm, and its observations since `since`.
    public func observedWeather(latitude: Double, longitude: Double, since: Date) async throws -> ObservedWeather {
        let url = String(format: "https://api.weather.gov/points/%.4f,%.4f", latitude, longitude)
        struct Point: Decodable { struct P: Decodable { var observationStations: String? }; var properties: P }
        guard let list = try JSONDecoder().decode(Point.self, from: try await http.data(url, accept: "application/geo+json"))
            .properties.observationStations else { throw TideKitError.api("No weather stations near \(latitude),\(longitude)") }
        let stations = try NWSParser.observationStations(try await http.data(list + "?limit=25", accept: "application/geo+json"))
        guard let s = NWSParser.nearestAirport(stations, latitude: latitude, longitude: longitude) else {
            throw TideKitError.api("No airport weather station within 25 nm")
        }
        let start = since.formatted(.iso8601)
        let obs = try NWSParser.observations(try await http.data(
            "https://api.weather.gov/stations/\(s.id)/observations?start=\(start)", accept: "application/geo+json"))
        return ObservedWeather(stationID: s.id, name: s.name, latitude: s.latitude, longitude: s.longitude, observations: obs)
    }
}

extension NWSParser {
    struct Station { let id: String; let name: String; let latitude: Double; let longitude: Double }

    static func observationStations(_ data: Data) throws -> [Station] {
        struct R: Decodable {
            struct F: Decodable {
                struct G: Decodable { let coordinates: [Double] }
                struct P: Decodable { let stationIdentifier: String; let name: String? }
                let geometry: G?; let properties: P
            }
            let features: [F]?
        }
        return (try JSONDecoder().decode(R.self, from: data).features ?? []).compactMap { f in
            guard let c = f.geometry?.coordinates, c.count >= 2 else { return nil }
            return Station(id: f.properties.stationIdentifier, name: f.properties.name ?? f.properties.stationIdentifier,
                           latitude: c[1], longitude: c[0])
        }
    }

    /// The closest station with an ICAO airport ID (K…, P… for Alaska and Hawaii) within 25 nm.
    static func nearestAirport(_ stations: [Station], latitude: Double, longitude: Double) -> Station? {
        func nm(_ s: Station) -> Double {
            let dLat = s.latitude - latitude, dLon = (s.longitude - longitude) * cos(latitude * .pi / 180)
            return (dLat * dLat + dLon * dLon).squareRoot() * 60
        }
        return stations
            .filter { $0.id.count == 4 && ($0.id.hasPrefix("K") || $0.id.hasPrefix("P")) && $0.id.allSatisfy(\.isLetter) }
            .filter { nm($0) <= ObservedWeather.maxDistanceNM }
            .min { nm($0) < nm($1) }
    }

    static func observations(_ data: Data) throws -> [ObservedWeather.Observation] {
        struct R: Decodable {
            struct F: Decodable {
                struct V: Decodable { let value: Double? }
                struct W: Decodable { let weather: String? }
                struct P: Decodable {
                    let timestamp: String
                    let textDescription: String?
                    let visibility: V?
                    let precipitationLastHour: V?
                    let presentWeather: [W]?
                }
                let properties: P
            }
            let features: [F]?
        }
        let wet = ["rain", "drizzle", "shower", "thunder"]
        return (try JSONDecoder().decode(R.self, from: data).features ?? []).compactMap { f in
            let p = f.properties
            guard let t = DateParsing.iso8601(p.timestamp) else { return nil }
            let words = ((p.presentWeather ?? []).compactMap(\.weather) + [p.textDescription ?? ""]).joined(separator: " ").lowercased()
            let rain = wet.contains { words.contains($0) } || (p.precipitationLastHour?.value ?? 0) > 0
            return .init(time: t, visibilityMeters: p.visibility?.value, rain: rain)
        }.sorted { $0.time < $1.time }
    }
}
