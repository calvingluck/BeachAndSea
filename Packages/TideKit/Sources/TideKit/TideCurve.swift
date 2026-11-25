import Foundation

/// A continuous tide curve built from 6-minute predictions, or interpolated from highs/lows
/// (cosine interpolation) for subordinate stations that only publish hi/lo times.
public struct TideCurve: Codable, Hashable, Sendable {
    public private(set) var points: [TidePoint]
    public var isInterpolated: Bool

    public static let step: TimeInterval = 6 * 60

    public init(points: [TidePoint]) {
        self.points = points.sorted { $0.time < $1.time }
        self.isInterpolated = false
    }

    /// Cosine interpolation between consecutive high/low events, sampled every 6 minutes.
    public init(events: [TideEvent], step: TimeInterval = TideCurve.step) {
        let sorted = events.sorted { $0.time < $1.time }
        var pts: [TidePoint] = []
        for (a, b) in zip(sorted, sorted.dropFirst()) {
            let span = b.time.timeIntervalSince(a.time)
            guard span > 0 else { continue }
            var t = a.time
            while t < b.time {
                let f = t.timeIntervalSince(a.time) / span
                let h = a.height + (b.height - a.height) * (1 - cos(.pi * f)) / 2
                pts.append(TidePoint(time: t, height: h))
                t += step
            }
        }
        if let last = sorted.last { pts.append(TidePoint(time: last.time, height: last.height)) }
        self.points = pts
        self.isInterpolated = true
    }

    public var start: Date? { points.first?.time }
    public var end: Date? { points.last?.time }

    /// Linear interpolation between samples. Nil outside the curve.
    public func height(at date: Date) -> Double? {
        guard let first = points.first, let last = points.last,
              date >= first.time, date <= last.time else { return nil }
        var lo = 0, hi = points.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if points[mid].time <= date { lo = mid } else { hi = mid }
        }
        let a = points[lo], b = points[hi]
        let span = b.time.timeIntervalSince(a.time)
        guard span > 0 else { return a.height }
        return a.height + (b.height - a.height) * date.timeIntervalSince(a.time) / span
    }

    public func isRising(at date: Date) -> Bool? {
        guard let h0 = height(at: date) else { return nil }
        if let h1 = height(at: date + 600) { return h1 > h0 }
        if let hm = height(at: date - 600) { return h0 > hm }
        return nil
    }

    /// Subset of the curve within a window.
    public func slice(from: Date, to: Date) -> TideCurve {
        var c = self
        c.points = points.filter { $0.time >= from && $0.time <= to }
        return c
    }
}

public extension Array where Element == TideEvent {
    func upcoming(after date: Date, limit: Int) -> [TideEvent] {
        Array(filter { $0.time > date }.sorted { $0.time < $1.time }.prefix(limit))
    }
}
