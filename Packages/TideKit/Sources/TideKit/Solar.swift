import Foundation

/// Solar position using the NOAA Solar Calculator equations (Meeus).
/// Accurate to about a minute for sunrise/sunset at non-polar latitudes.
public enum Solar {
    /// Standard sunrise/sunset altitude: upper limb on the horizon, including atmospheric refraction.
    public static let horizonAltitude = -0.833

    /// Sun elevation in degrees above the horizon. Longitude is east-positive (Pacific coast is negative).
    public static func elevation(at date: Date, latitude: Double, longitude: Double) -> Double {
        let rad = Double.pi / 180
        let jd = date.timeIntervalSince1970 / 86400 + 2440587.5
        let jc = (jd - 2451545) / 36525

        let l0 = (280.46646 + jc * (36000.76983 + jc * 0.0003032)).truncatingRemainder(dividingBy: 360)
        let m = 357.52911 + jc * (35999.05029 - 0.0001537 * jc)
        let e = 0.016708634 - jc * (0.000042037 + 0.0000001267 * jc)
        let c = sin(m * rad) * (1.914602 - jc * (0.004817 + 0.000014 * jc))
            + sin(2 * m * rad) * (0.019993 - 0.000101 * jc)
            + sin(3 * m * rad) * 0.000289
        let trueLong = l0 + c
        let omega = 125.04 - 1934.136 * jc
        let appLong = trueLong - 0.00569 - 0.00478 * sin(omega * rad)
        let meanObliq = 23 + (26 + (21.448 - jc * (46.815 + jc * (0.00059 - jc * 0.001813))) / 60) / 60
        let obliq = meanObliq + 0.00256 * cos(omega * rad)
        let decl = asin(sin(obliq * rad) * sin(appLong * rad)) / rad

        let y = pow(tan(obliq / 2 * rad), 2)
        let eqTime = 4 / rad * (y * sin(2 * l0 * rad)
            - 2 * e * sin(m * rad)
            + 4 * e * y * sin(m * rad) * cos(2 * l0 * rad)
            - 0.5 * y * y * sin(4 * l0 * rad)
            - 1.25 * e * e * sin(2 * m * rad)) // minutes

        let secondsIntoUTCDay = date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86400)
        let minutesUTC = (secondsIntoUTCDay < 0 ? secondsIntoUTCDay + 86400 : secondsIntoUTCDay) / 60
        var trueSolar = (minutesUTC + eqTime + 4 * longitude).truncatingRemainder(dividingBy: 1440)
        if trueSolar < 0 { trueSolar += 1440 }
        let hourAngle = trueSolar / 4 < 0 ? trueSolar / 4 + 180 : trueSolar / 4 - 180

        let cosZenith = sin(latitude * rad) * sin(decl * rad)
            + cos(latitude * rad) * cos(decl * rad) * cos(hourAngle * rad)
        let zenith = acos(min(1, max(-1, cosZenith))) / rad
        return 90 - zenith
    }

    public static func isSunUp(at date: Date, latitude: Double, longitude: Double) -> Bool {
        elevation(at: date, latitude: latitude, longitude: longitude) > horizonAltitude
    }

    /// Most recent sunrise at or before `date` (searching back up to 36 h).
    public static func sunrise(before date: Date, latitude: Double, longitude: Double) -> Date? {
        crossing(from: date, direction: -1, rising: true, latitude: latitude, longitude: longitude)
    }

    /// Next sunset at or after `date` (searching forward up to 36 h).
    public static func sunset(after date: Date, latitude: Double, longitude: Double) -> Date? {
        crossing(from: date, direction: 1, rising: false, latitude: latitude, longitude: longitude)
    }

    /// Next sunrise after `date`.
    public static func sunrise(after date: Date, latitude: Double, longitude: Double) -> Date? {
        crossing(from: date, direction: 1, rising: true, latitude: latitude, longitude: longitude)
    }

    private static func crossing(from date: Date, direction: Double, rising: Bool, latitude: Double, longitude: Double) -> Date? {
        let step: TimeInterval = 300 * direction
        func up(_ d: Date) -> Bool { isSunUp(at: d, latitude: latitude, longitude: longitude) }
        var t = date
        var prev = up(t)
        for _ in 0..<(36 * 12) {
            let next = t + step
            let now = up(next)
            if now != prev {
                // Earlier/later instants in chronological order
                var a = min(t, next), b = max(t, next)
                let upAtB = up(b)
                // rising: down -> up going forward in time
                if upAtB == rising {
                    for _ in 0..<20 {
                        let mid = a + b.timeIntervalSince(a) / 2
                        if up(mid) == upAtB { b = mid } else { a = mid }
                    }
                    return b
                }
            }
            t = next
            prev = now
        }
        return nil
    }
}
