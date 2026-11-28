import Foundation

/// Experimental sneaker-wave indicator: period (s) × √height (ft).
///
/// Wave run-up on a beach scales roughly with √(H·L), and deep-water wavelength L grows with
/// the square of the period, so run-up ∝ T·√H. Long-period swell scores high even when it's
/// small, which is when sneaker waves happen. There are no thresholds yet: the user is
/// comparing it with NWS sneaker-wave statements over the 2026–27 winter. Informational only;
/// never let it outrank or replace an NWS alert.
public struct RunUpIndex: Hashable, Sendable {
    public var heightFeet: Double
    public var period: Double
    public var time: Date?

    public var value: Double { period * heightFeet.squareRoot() }

    public init?(heightFeet: Double?, period: Double?, time: Date? = nil) {
        guard let heightFeet, let period, heightFeet > 0, period > 0 else { return nil }
        self.heightFeet = heightFeet
        self.period = period
        self.time = time
    }
}

public extension BuoyObservations {
    /// From the swell component of the .spec file (SwH, SwP). Sneaker waves come from swell, not wind waves.
    var swellRunUpIndex: RunUpIndex? {
        RunUpIndex(heightFeet: swellHeightFeet?.value, period: swellPeriod?.value, time: swellHeightFeet?.time)
    }

    /// From the overall sea (WVHT, DPD from the same row).
    var seaRunUpIndex: RunUpIndex? {
        RunUpIndex(heightFeet: waveHeightFeetForRatio, period: wavePair?.dominantPeriod, time: wavePair?.time)
    }
}

/// The run-up index over time, for the Beach graph: from swell when the buoy splits it out, else from the
/// whole sea (user's choice, session 7). The two aren't mixed on one line: their values differ.
public struct RunUpSeries: Sendable {
    public enum Source: String, Sendable {
        case swell, sea
    }

    /// A rise of more than this over `window` gets the ↑ marker ("an idea, not yet a rule").
    public static let riseThreshold = 5.0
    public static let window: TimeInterval = 6 * 3600

    public var source: Source
    /// Oldest first.
    public var points: [BuoyReading]
    /// Hourly forecast for the next 24 hours (user-approved, session 7): from the WaveWatch III swell
    /// forecast when `source` is swell, else from the NWS wave height and period.
    public var forecast: [BuoyReading] = []

    /// The highest forecast value.
    public var forecastPeak: BuoyReading? { forecast.max { $0.value < $1.value } }

    public var latest: BuoyReading? { points.last }

    /// The reading closest to `window` before the latest one (within an hour of it).
    public var earlier: BuoyReading? {
        guard let last = points.last else { return nil }
        let target = last.time - Self.window
        return points.filter { abs($0.time.timeIntervalSince(target)) <= 3600 }
            .min { abs($0.time.timeIntervalSince(target)) < abs($1.time.timeIntervalSince(target)) }
    }

    /// Latest minus `earlier`, rounded the way it's shown.
    public var change: Double? {
        guard let last = latest, let e = earlier else { return nil }
        return last.value.rounded() - e.value.rounded()
    }

    public var isRising: Bool { (change ?? 0) > Self.riseThreshold }
    public var isFalling: Bool { (change ?? 0) < -Self.riseThreshold }

    public init(source: Source, points: [BuoyReading]) {
        self.source = source
        self.points = points
    }

    /// Pairs each height with the period from the same buoy row (within 10 minutes).
    static func pair(heights: [BuoyReading], periods: [BuoyReading]) -> [BuoyReading] {
        heights.compactMap { h in
            guard let p = periods.min(by: { abs($0.time.timeIntervalSince(h.time)) < abs($1.time.timeIntervalSince(h.time)) }),
                  abs(p.time.timeIntervalSince(h.time)) <= 600,
                  let idx = RunUpIndex(heightFeet: h.value, period: p.value, time: h.time) else { return nil }
            return BuoyReading(value: idx.value, time: h.time)
        }
    }

    /// Swell first; the whole sea when no buoy nearby reports swell. `since` trims old history.
    public static func make(swell: BuoyObservations?, waves: BuoyObservations?, since: Date, until: Date) -> RunUpSeries? {
        func trim(_ pts: [BuoyReading]) -> [BuoyReading] { pts.filter { $0.time >= since && $0.time <= until } }
        let swellObs = swell ?? waves
        var swellPts = trim(pair(heights: swellObs?.series("SwH") ?? [], periods: swellObs?.series("SwP") ?? []))
        if swellPts.isEmpty, let i = swellObs?.swellRunUpIndex, let t = i.time, t >= since, t <= until {
            swellPts = [BuoyReading(value: i.value, time: t)]  // snapshots saved before swell history was kept
        }
        if !swellPts.isEmpty { return RunUpSeries(source: .swell, points: swellPts) }
        var seaPts = trim(pair(heights: waves?.series("WVHT") ?? [], periods: waves?.series("DPD") ?? []))
        if seaPts.isEmpty, let i = waves?.seaRunUpIndex, let t = i.time, t >= since, t <= until {
            seaPts = [BuoyReading(value: i.value, time: t)]
        }
        return seaPts.isEmpty ? nil : RunUpSeries(source: .sea, points: seaPts)
    }
}

public extension StationSnapshot.Display {
    /// The run-up index for the last 24 hours (plus a little, for the 6-hour change) and the next 24.
    var runUp: RunUpSeries? {
        guard var r = RunUpSeries.make(swell: swell, waves: waves, since: date - 30 * 3600, until: date) else { return nil }
        let (hKey, pKey) = r.source == .swell ? ("W3SwH", "W3SwP") : ("WVHT", "DPD")
        let h = seaForecast?.series(hKey, from: date, to: date + 24 * 3600) ?? []
        let p = seaForecast?.series(pKey, from: date, to: date + 24 * 3600) ?? []
        r.forecast = h.compactMap { hr in
            guard let pr = p.first(where: { $0.time == hr.time }), let i = RunUpIndex(heightFeet: hr.value, period: pr.value, time: hr.time) else { return nil }
            return BuoyReading(value: i.value, time: hr.time)
        }
        return r
    }
}
