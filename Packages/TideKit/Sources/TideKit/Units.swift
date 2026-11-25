import Foundation

public enum Units {
    public static func feet(fromMeters m: Double) -> Double { m * 3.280839895 }
    public static func knots(fromMetersPerSecond v: Double) -> Double { v * 1.943844492 }
    public static func fahrenheit(fromCelsius c: Double) -> Double { c * 9 / 5 + 32 }

    /// 16-point compass name for a bearing in degrees true.
    public static func compass(_ degrees: Double) -> String {
        let names = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                     "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return names[Int((normalized / 22.5).rounded()) % 16]
    }
}

public enum Geo {
    /// Great-circle distance in nautical miles.
    public static func distanceNM(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let r = 3440.065 // Earth radius, nmi
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180
        let dp = (lat2 - lat1) * .pi / 180, dl = (lon2 - lon1) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }
}

public extension BuoyObservations {
    private func v(_ key: String) -> BuoyReading? { latest[key] }

    var waveHeightFeet: BuoyReading? { v("WVHT").map { .init(value: Units.feet(fromMeters: $0.value), time: $0.time) } }
    var dominantPeriod: BuoyReading? { v("DPD") }
    var averagePeriod: BuoyReading? { v("APD") }
    var meanWaveDirection: BuoyReading? { v("MWD") }
    var windDirection: BuoyReading? { v("WDIR") }
    var windSpeedKnots: BuoyReading? { v("WSPD").map { .init(value: Units.knots(fromMetersPerSecond: $0.value), time: $0.time) } }
    var gustKnots: BuoyReading? { v("GST").map { .init(value: Units.knots(fromMetersPerSecond: $0.value), time: $0.time) } }
    var pressureHPa: BuoyReading? { v("PRES") }
    var pressureTendency: BuoyReading? { v("PTDY") }
    var airTempF: BuoyReading? { v("ATMP").map { .init(value: Units.fahrenheit(fromCelsius: $0.value), time: $0.time) } }
    var waterTempF: BuoyReading? { v("WTMP").map { .init(value: Units.fahrenheit(fromCelsius: $0.value), time: $0.time) } }
    var dewPointF: BuoyReading? { v("DEWP").map { .init(value: Units.fahrenheit(fromCelsius: $0.value), time: $0.time) } }
    var visibilityNM: BuoyReading? { v("VIS") }
    var tideFeet: BuoyReading? { v("TIDE") }

    // From the .spec (spectral summary) file
    var swellHeightFeet: BuoyReading? { v("SwH").map { .init(value: Units.feet(fromMeters: $0.value), time: $0.time) } }
    var swellPeriod: BuoyReading? { v("SwP") }
    var windWaveHeightFeet: BuoyReading? { v("WWH").map { .init(value: Units.feet(fromMeters: $0.value), time: $0.time) } }
    var windWavePeriod: BuoyReading? { v("WWP") }
    var swellDirection: String? { latestText["SwD"]?.value }
    var windWaveDirection: String? { latestText["WWD"]?.value }
    var steepness: String? { latestText["STEEPNESS"]?.value }

    var waveHeightFeetForRatio: Double? { wavePair.map { Units.feet(fromMeters: $0.heightMeters) } }

    /// Merge another file's readings (e.g. the .spec file) into this one, keeping the newer value per field.
    func merging(_ other: BuoyObservations) -> BuoyObservations {
        var copy = self
        for (k, r) in other.latest where (copy.latest[k]?.time ?? .distantPast) < r.time { copy.latest[k] = r }
        for (k, r) in other.latestText where (copy.latestText[k]?.time ?? .distantPast) < r.time { copy.latestText[k] = r }
        return copy
    }
}
