import Foundation

/// The user's boat, one setting shared by every location and widget.
public struct Boat: Codable, Hashable, Sendable {
    /// Typical sailing boats of each size; the figures are representative, not any one design.
    public enum Preset: String, Codable, CaseIterable, Sendable, Identifiable {
        case dinghy, daysailer, cruiser, bluewater, largeYacht

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .dinghy: "12 ft dinghy / kayak"
            case .daysailer: "20 ft daysailer"
            case .cruiser: "30 ft cruiser"
            case .bluewater: "45 ft bluewater cruiser"
            case .largeYacht: "80 ft large sailing yacht"
            }
        }

        public var boat: Boat {
            switch self {
            case .dinghy: Boat(preset: self, lengthFeet: 12, beamFeet: 4.5, displacementPounds: 250)
            case .daysailer: Boat(preset: self, lengthFeet: 20, beamFeet: 7, displacementPounds: 2_000)
            case .cruiser: Boat(preset: self, lengthFeet: 30, beamFeet: 10, displacementPounds: 9_000)
            case .bluewater: Boat(preset: self, lengthFeet: 45, beamFeet: 13.5, displacementPounds: 28_000)
            case .largeYacht: Boat(preset: self, lengthFeet: 80, beamFeet: 19, displacementPounds: 110_000)
            }
        }
    }

    /// Nil when the user typed their own figures.
    public var preset: Preset?
    /// Length overall.
    public var lengthFeet: Double
    public var beamFeet: Double
    public var displacementPounds: Double

    public init(preset: Preset? = nil, lengthFeet: Double, beamFeet: Double, displacementPounds: Double) {
        self.preset = preset
        self.lengthFeet = lengthFeet
        self.beamFeet = beamFeet
        self.displacementPounds = displacementPounds
    }

    /// Short name for widgets: "30 ft cruiser", or "32 ft boat" for custom figures.
    public var title: String {
        if let preset, preset.boat == self { return preset.title }
        return "\(Int(lengthFeet.rounded())) ft boat"
    }

    /// Capsize Screening Formula (USYRU/SNAME "Safety from Capsizing", 1985):
    /// beam ÷ (displacement in lb ÷ 64)^⅓. 2.0 or less is the usual guideline for going offshore.
    public var capsizeScreening: Double? {
        guard beamFeet > 0, displacementPounds > 0 else { return nil }
        return beamFeet / pow(displacementPounds / 64, 1.0 / 3.0)
    }

    public static let capsizeScreeningLimit = 2.0
}

/// What the yacht-capsize research says about the current sea, optionally for the user's boat.
public struct BoatGuide: Sendable {
    /// Largest of about 1,000 waves (2–3 hours at sea) relative to the significant height (WVHT),
    /// from the Rayleigh distribution of wave heights: √(ln 1000 ÷ 2) ≈ 1.86.
    public static let largestWaveFactor = 1.86
    /// Southampton (Wolfson Unit) model tests, Claughton & Handley 1984: a breaking wave 30% of hull
    /// length (trough to crest) capsized some of the yachts tested; 60% capsized all of them.
    public static let capsizeSome = 0.30
    public static let capsizeAll = 0.60
    /// Deep-water wave length (ft) = 5.12 × period² (IMO MSC.1/Circ.1228 §1.5: λ = 1.56 T² m).
    public static let feetPerSecondSquared = 5.12
    /// IMO MSC.1/Circ.1228 §3.1.2: stability can drop sharply on a crest for wave lengths 0.6–2.3 × ship length.
    public static let followingSeaBand = 0.6...2.3

    public enum Status: Int, Comparable, Sendable {
        case ok, caution, danger
        public static func < (a: Status, b: Status) -> Bool { a.rawValue < b.rawValue }
        public var label: String {
            switch self {
            case .ok: "OK"
            case .caution: "CAUTION"
            case .danger: "DANGER"
            }
        }
    }

    /// WVHT, ft.
    public var waveHeightFeet: Double
    /// NDBC's .spec steepness: SWELL, AVERAGE, STEEP, VERY_STEEP (nil when the buoy doesn't report it).
    public var steepness: String?
    /// The period used for the following-sea band: wind waves when reported, otherwise the average period.
    public var bandPeriod: Double?
    public var bandPeriodIsWindWaves: Bool

    public init(waveHeightFeet: Double, steepness: String? = nil, windWavePeriod: Double? = nil, averagePeriod: Double? = nil) {
        self.waveHeightFeet = waveHeightFeet
        self.steepness = steepness.flatMap { $0 == "N/A" ? nil : $0 }
        bandPeriodIsWindWaves = windWavePeriod != nil
        bandPeriod = windWavePeriod ?? averagePeriod
    }

    public init?(observations: BuoyObservations?) {
        guard let obs = observations, let h = obs.waveHeightFeetForRatio ?? obs.waveHeightFeet?.value else { return nil }
        self.init(waveHeightFeet: h, steepness: obs.steepness,
                  windWavePeriod: obs.windWavePeriod?.value, averagePeriod: obs.averagePeriod?.value)
    }

    public var largestWaveFeet: Double { waveHeightFeet * Self.largestWaveFactor }
    /// Boats shorter than this could be capsized if the largest waves break.
    public var minimumLengthFeet: Double { largestWaveFeet / Self.capsizeSome }
    /// Boats shorter than this were all overwhelmed in the tests if the largest waves break.
    public var overwhelmedLengthFeet: Double { largestWaveFeet / Self.capsizeAll }

    /// True when NDBC calls the sea steep: breaking waves likely.
    public var breakingLikely: Bool? {
        guard let s = steepness?.uppercased() else { return nil }
        return s == "STEEP" || s == "VERY_STEEP"
    }

    /// Largest wave as a fraction of the boat's length.
    public func fraction(of boat: Boat) -> Double { largestWaveFeet / boat.lengthFeet }

    /// Widgets use height alone (the user's decision): breaking can't be ruled out near bars and shoals.
    public func status(for boat: Boat) -> Status {
        let f = fraction(of: boat)
        return f >= Self.capsizeAll ? .danger : f >= Self.capsizeSome ? .caution : .ok
    }

    public var bandWaveLengthFeet: Double? { bandPeriod.map { Self.feetPerSecondSquared * $0 * $0 } }
    /// Boat lengths (ft) for which this wave length is 0.6–2.3 × the boat's length.
    public var followingSeaBoatLengths: ClosedRange<Double>? {
        bandWaveLengthFeet.map { ($0 / Self.followingSeaBand.upperBound)...($0 / Self.followingSeaBand.lowerBound) }
    }
    public func inFollowingSeaBand(_ boat: Boat) -> Bool { followingSeaBoatLengths?.contains(boat.lengthFeet) ?? false }
}
