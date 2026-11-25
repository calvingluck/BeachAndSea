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
