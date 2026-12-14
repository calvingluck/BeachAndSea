import Foundation
import TideKit

public enum Fmt {
    /// "3:42p"
    public static func time(_ d: Date) -> String {
        let s = d.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)).minute())
        return s.replacingOccurrences(of: " AM", with: "a").replacingOccurrences(of: " PM", with: "p")
            .replacingOccurrences(of: "\u{202F}AM", with: "a").replacingOccurrences(of: "\u{202F}PM", with: "p")
    }

    /// "Mon 3:42p", or just "3:42p" when it's today.
    public static func dayTime(_ d: Date, relativeTo now: Date) -> String {
        Calendar.current.isDate(d, inSameDayAs: now) ? time(d) : "\(weekday(d)) \(time(d))"
    }

    /// "02", "8a": the hour alone, for short spans ("fog 02–08").
    public static func hour(_ d: Date) -> String { d.formatted(.dateTime.hour(.twoDigits(amPM: .narrow))) }

    public static func weekday(_ d: Date) -> String { d.formatted(.dateTime.weekday(.abbreviated)) }

    /// "Sat Jun 14"
    public static func day(_ d: Date) -> String { d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) }

    /// "5.1", "−0.6" (true minus sign)
    public static func feet(_ v: Double, digits: Int = 1) -> String {
        let s = String(format: "%.\(digits)f", abs(v))
        return (v < 0 && s != String(format: "%.\(digits)f", 0.0) ? "−" : "") + s
    }

    /// "38m ago", "2h ago"
    public static func age(_ d: Date, now: Date) -> String {
        let mins = max(0, Int(now.timeIntervalSince(d) / 60))
        return mins >= 120 ? "\(mins / 60)h ago" : "\(mins)m ago"
    }

    public static func num(_ v: Double?, _ digits: Int = 0) -> String {
        guard let v else { return "—" }
        return String(format: "%.\(digits)f", v)
    }

    public static func compass(_ deg: Double?) -> String { deg.map(Units.compass) ?? "" }

    /// "Mon 10p – Tue 4p", "until Tue 4p", "from Mon 10p"
    public static func span(_ start: Date?, _ end: Date?, now: Date) -> String {
        switch (start, end) {
        case let (s?, e?) where s > now: "\(dayTime(s, relativeTo: now)) – \(dayTime(e, relativeTo: now))"
        case let (_, e?): "until \(dayTime(e, relativeTo: now))"
        case let (s?, nil) where s > now: "from \(dayTime(s, relativeTo: now))"
        default: ""
        }
    }
}
