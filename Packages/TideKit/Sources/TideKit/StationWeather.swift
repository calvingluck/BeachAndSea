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
    /// The newest readings (1.1; nil in older snapshots).
    public var current: Current?
    /// When `current` was last checked (1.1; nil in older snapshots).
    public var checkedAt: Date?

    /// What the station reports now, for the "Beach" row of "Right now" (user, December 25, 2026). A report often
    /// leaves some readings out, so each is the newest of the last 90 minutes.
    public struct Current: Codable, Hashable, Sendable {
        public var time: Date
        public var temperatureF: Double?
        public var windMPH: Double?
        public var gustMPH: Double?
        /// NWS's words, e.g. "Clear" or "Light Rain".
        public var weather: String?

        public init(time: Date, temperatureF: Double?, windMPH: Double?, gustMPH: Double?, weather: String?) {
            self.time = time
            self.temperatureF = temperatureF
            self.windMPH = windMPH
            self.gustMPH = gustMPH
            self.weather = weather
        }

        /// "48°, 8 mph, Clear"
        public var text: String {
            let wind = windMPH.map { "\(Self.whole($0)) mph" + (gust.map { ", gusts \(Self.whole($0))" } ?? "") }
            return [temperatureF.map { "\(Self.whole($0))°" }, wind, weather].compactMap { $0 }.joined(separator: ", ")
        }

        /// "Beach: 48 degrees, wind 8 miles per hour, clear."
        public var spoken: String {
            let wind = windMPH.map { w -> String in
                if w < 1 { return "wind calm" }
                return "wind \(Self.whole(w)) \(w.rounded() == 1 ? "mile" : "miles") per hour" + (gust.map { ", gusting \(Self.whole($0))" } ?? "")
            }
            return "Beach: " + [temperatureF.map { "\(Self.whole($0)) degrees" }, wind, weather?.lowercased()].compactMap { $0 }.joined(separator: ", ") + "."
        }

        private var gust: Double? { gustMPH.flatMap { $0 >= (windMPH ?? 0) + 1 ? $0 : nil } }
        private static func whole(_ v: Double) -> String { String(Int(v.rounded())) }
    }

    /// With the station's last few hours added (`recent`), keeping 25 hours.
    func adding(_ recent: ObservedWeather, now: Date) -> ObservedWeather {
        var w = recent
        let first = recent.observations.first?.time ?? .distantFuture
        w.observations = observations.filter { $0.time < first && $0.time >= now - 25 * 3600 } + recent.observations
        w.current = recent.current ?? current
        return w
    }

    /// `current` while it's under 2 hours old.
    public func current(at now: Date) -> Current? { current.flatMap { now.timeIntervalSince($0.time) < 2 * 3600 ? $0 : nil } }

    public init(stationID: String, name: String, latitude: Double, longitude: Double, observations: [Observation], current: Current? = nil, checkedAt: Date? = nil) {
        self.checkedAt = checkedAt
        self.stationID = stationID
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.observations = observations
        self.current = current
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
        let data = try await http.data("https://api.weather.gov/stations/\(s.id)/observations?start=\(start)", accept: "application/geo+json")
        return ObservedWeather(stationID: s.id, name: s.name, latitude: s.latitude, longitude: s.longitude,
                               observations: try NWSParser.observations(data), current: try NWSParser.currentWeather(data), checkedAt: .now)
    }

    /// The same station's last 3 hours added to `w`: one request of about 2 KB, for the "Beach" row.
    func latestWeather(_ w: ObservedWeather, now: Date) async throws -> ObservedWeather {
        let data = try await http.data("https://api.weather.gov/stations/\(w.stationID)/observations?start=\((now - 3 * 3600).formatted(.iso8601))",
                                       accept: "application/geo+json")
        return w.adding(ObservedWeather(stationID: w.stationID, name: w.name, latitude: w.latitude, longitude: w.longitude,
                                        observations: try NWSParser.observations(data), current: try NWSParser.currentWeather(data), checkedAt: now), now: now)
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

    /// The API gives °C and km/h.
    static func currentWeather(_ data: Data) throws -> ObservedWeather.Current? {
        struct R: Decodable {
            struct F: Decodable {
                struct V: Decodable { let value: Double? }
                struct P: Decodable { let timestamp: String; let textDescription: String?; let temperature: V?; let windSpeed: V?; let windGust: V? }
                let properties: P
            }
            let features: [F]?
        }
        let all = (try JSONDecoder().decode(R.self, from: data).features ?? []).compactMap { f in
            DateParsing.iso8601(f.properties.timestamp).map { (time: $0, p: f.properties) }
        }.sorted { $0.time > $1.time }
        guard let newest = all.first?.time else { return nil }
        let recent = all.filter { newest.timeIntervalSince($0.time) <= 90 * 60 }.map(\.p)
        // Wind and gust come from one report, so an old gust isn't shown with a new wind.
        let wind = recent.first { $0.windSpeed?.value != nil }
        let c = ObservedWeather.Current(
            time: newest, temperatureF: recent.lazy.compactMap { $0.temperature?.value }.first.map { $0 * 9 / 5 + 32 },
            windMPH: wind?.windSpeed?.value.map { $0 / 1.609344 }, gustMPH: wind?.windGust?.value.map { $0 / 1.609344 },
            weather: recent.lazy.compactMap { $0.textDescription }.first { !$0.isEmpty })
        return c.temperatureF == nil && c.windMPH == nil && c.weather == nil ? nil : c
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
