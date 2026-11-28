import Foundation

/// Finds tide-pooling opportunities: stretches where the tide is at or below the
/// threshold (default −2.0 ft MLLW) while the sun is above the horizon.
/// It's fine to walk out in the dark — what matters is the sun being up while the water is at −2 or lower.
public enum MinusTideFinder {
    public static let defaultThreshold = -2.0
    public static let searchDays = 92 // ~3 months

    public static func find(
        in curve: TideCurve,
        latitude: Double,
        longitude: Double,
        threshold: Double = defaultThreshold,
        from start: Date,
        until end: Date
    ) -> [MinusTideOpportunity] {
        var results: [MinusTideOpportunity] = []
        var run: [TidePoint] = []

        func flush() {
            defer { run.removeAll(keepingCapacity: true) }
            guard let first = run.first, let last = run.last, last.time >= start else { return }
            let lit = run.filter { Solar.isSunUp(at: $0.time, latitude: latitude, longitude: longitude) }
            guard let litFirst = lit.first, let litLast = lit.last else { return }
            let low = run.min { $0.height < $1.height }!
            let litLow = lit.min { $0.height < $1.height }!
            results.append(MinusTideOpportunity(
                lowTime: low.time, lowHeight: low.height,
                belowStart: first.time, belowEnd: last.time,
                daylightStart: litFirst.time, daylightEnd: litLast.time,
                daylightLowTime: litLow.time, daylightLowHeight: litLow.height
            ))
        }

        for p in curve.points where p.time <= end {
            if p.height <= threshold {
                run.append(p)
            } else if !run.isEmpty {
                flush()
            }
        }
        if !run.isEmpty { flush() }
        return results
    }
}
