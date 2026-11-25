import Foundation

/// Finds the nearest beach, offline. `coast.json` holds the outlines of the NWS coastal marine zones
/// (made by Tools/make_coast.py), merged and simplified to ~300 m with rivers, small bays and the Great
/// Lakes removed. Seen from land, the nearest edge is the shoreline.
public struct Coast: Sendable {
    public struct Beach: Hashable, Sendable {
        public var latitude: Double
        public var longitude: Double
        public var distanceNM: Double
    }

    struct Ring: Sendable {
        var lon: [Double]
        var lat: [Double]
    }

    /// One entry per region; its rings include islands, so containment is even-odd over all of them.
    let regions: [[Ring]]

    public static let shared = Coast.load()

    private static func load() -> Coast {
        guard let url = Bundle.module.url(forResource: "coast", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String: [[Int]]].self, from: data) else { return Coast(regions: []) }
        return Coast(regions: raw.values.map { $0.map(ring) })
    }

    private static func ring(_ deltas: [Int]) -> Ring {
        var r = Ring(lon: [], lat: [])
        var x = 0, y = 0
        for i in stride(from: 0, to: deltas.count - 1, by: 2) {
            x += deltas[i]
            y += deltas[i + 1]
            r.lon.append(Double(x) / 1000)
            r.lat.append(Double(y) / 1000)
        }
        return r
    }

    /// Nearest shoreline point. A point already in coastal water (or on the sand, given the
    /// simplification) is its own answer.
    public func nearestBeach(latitude: Double, longitude: Double) -> Beach? {
        // Local flat projection centred on the point: degrees of latitude.
        let k = cos(latitude * .pi / 180)
        func px(_ lon: Double) -> Double {
            var d = lon - longitude
            if d > 180 { d -= 360 } else if d < -180 { d += 360 }
            return d * k
        }
        var best = Double.infinity, bestX = 0.0, bestY = 0.0
        for region in regions {
            var inside = false
            for r in region where r.lon.count > 1 {
                var ax = px(r.lon[0]), ay = r.lat[0] - latitude
                for i in 1..<r.lon.count {
                    let bx = px(r.lon[i]), by = r.lat[i] - latitude
                    defer { ax = bx; ay = by }
                    if abs(bx - ax) > 90 { continue } // wraps around the far side of the globe
                    if (ay > 0) != (by > 0), ax + (bx - ax) * (-ay) / (by - ay) > 0 { inside.toggle() }
                    let dx = bx - ax, dy = by - ay, len = dx * dx + dy * dy
                    let t = len > 0 ? max(0, min(1, -(ax * dx + ay * dy) / len)) : 0
                    let x = ax + t * dx, y = ay + t * dy, d = x * x + y * y
                    if d < best { best = d; bestX = x; bestY = y }
                }
            }
            if inside { return Beach(latitude: latitude, longitude: longitude, distanceNM: 0) }
        }
        guard best.isFinite else { return nil }
        let lat = latitude + bestY
        let lon = longitude + bestX / k
        return Beach(latitude: lat, longitude: lon, distanceNM: Geo.distanceNM(lat1: latitude, lon1: longitude, lat2: lat, lon2: lon))
    }
}

public extension Array where Element == TideStation {
    func nearest(toLatitude lat: Double, longitude lon: Double, withinNM maxNM: Double = 100, limit: Int) -> [(TideStation, Double)] {
        map { ($0, Geo.distanceNM(lat1: lat, lon1: lon, lat2: $0.latitude, lon2: $0.longitude)) }
            .filter { $0.1 <= maxNM }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map { $0 }
    }

    /// The tide station to use for a beach: the nearest one, but each mile a station sits inland (up a river,
    /// where tides run late and small) counts as three more. A station with official 6-minute predictions
    /// wins over one with only highs and lows if it scores within 2 nm.
    func best(forLatitude lat: Double, longitude lon: Double, coast: Coast = .shared) -> TideStation? {
        let scored = nearest(toLatitude: lat, longitude: lon, limit: 20).map { s, d in
            (s, d + 3 * (coast.nearestBeach(latitude: s.latitude, longitude: s.longitude)?.distanceNM ?? 0))
        }.sorted { $0.1 < $1.1 }
        guard let first = scored.first else { return nil }
        return scored.first { $0.0.isReference && $0.1 <= first.1 + 2 }?.0 ?? first.0
    }
}
