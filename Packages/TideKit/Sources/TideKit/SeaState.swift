import Foundation

/// Sea roughness per the BD Outdoors rule of thumb: unless the waves are over 8 ft,
/// conditions are fine if the period (seconds) is at least twice the wave height (feet).
public struct SeaState: Codable, Hashable, Sendable {
    public enum Condition: String, Codable, Sendable {
        case rough, ok, calm, unknown
    }

    public static let maxWaveHeightFeet = 8.0
    public static let minRatio = 2.0

    public var waveHeightFeet: Double?
    public var dominantPeriod: Double?
    /// DPD (s) ÷ WVHT (ft). Nil when either is missing or the height is zero.
    public var ratio: Double?
    public var condition: Condition

    public init(waveHeightFeet: Double?, dominantPeriod: Double?) {
        self.waveHeightFeet = waveHeightFeet
        self.dominantPeriod = dominantPeriod

        guard let h = waveHeightFeet else {
            ratio = nil
            condition = .unknown
            return
        }
        if h <= 0 {
            ratio = nil
            condition = .calm
            return
        }
        let r = dominantPeriod.map { $0 / h }
        ratio = r
        if h > Self.maxWaveHeightFeet {
            condition = .rough
        } else if let r {
            condition = r < Self.minRatio ? .rough : .ok
        } else {
            condition = .unknown
        }
    }

    public init(observations: BuoyObservations?) {
        if let pair = observations?.wavePair {
            self.init(waveHeightFeet: Units.feet(fromMeters: pair.heightMeters), dominantPeriod: pair.dominantPeriod)
        } else {
            // Height alone can still trip the > 8 ft rule.
            self.init(waveHeightFeet: observations?.waveHeightFeet?.value, dominantPeriod: nil)
        }
    }

    public var isRough: Bool { condition == .rough }
}
