import Foundation

/// The tides on the Beach widget's details screen (user, December 25, 2026): the previous high and low, the next ten,
/// the next three below −2 ft and the three highest in the 3-month search (a fixed limit for high tides would suit
/// only some beaches).
public struct TideLists: Sendable {
    /// Feet from mean lower low water (MLLW); `lows` are below it.
    public static let lowLimit = -2.0

    /// The last high and the last low, in time order.
    public let previous: [TideEvent]
    public let next: [TideEvent]
    public let lows: [TideEvent]
    /// The three highest, in time order; empty until the 3-month search is in.
    public let highs: [TideEvent]
    /// How far ahead `lows` were searched.
    public let searchEnd: Date

    public init(_ tide: StationSnapshot.TideData, now: Date) {
        let events = tide.events.sorted { $0.time < $1.time }
        previous = [TideEvent.Kind.high, .low].compactMap { k in events.last { $0.kind == k && $0.time <= now } }.sorted { $0.time < $1.time }
        next = events.upcoming(after: now, limit: 10)
        // Snapshots saved before 1.1 only have two weeks of tides until the next refresh.
        let far = tide.extremes ?? Self.extremes(events, now: now)
        lows = far.filter { $0.kind == .low }.upcoming(after: now, limit: 3)
        highs = Self.highest(tide.extremes ?? [], after: now, limit: 3)
        searchEnd = tide.extremes == nil ? events.last?.time ?? now : tide.minusTideSearchEnd
    }

    static func highest(_ events: [TideEvent], after now: Date, limit: Int) -> [TideEvent] {
        Array(events.filter { $0.kind == .high && $0.time > now }.sorted { $0.height > $1.height }.prefix(limit)).sorted { $0.time < $1.time }
    }

    /// The next ten low ones and the ten highest, so the list stays full while the phone is offline for some days.
    static func extremes(_ events: [TideEvent], now: Date) -> [TideEvent] {
        events.filter { $0.kind == .low && $0.height < lowLimit }.upcoming(after: now, limit: 10)
            + highest(events, after: now, limit: 10)
    }
}

public extension Speech {
    /// "Low tide minus 2 feet, Friday, December 25 at 7:27 PM."
    func datedTideEvent(_ e: TideEvent) -> String {
        "\(e.kind == .high ? "High" : "Low") tide \(feet(e.height)), \(weekdayDate(e.time)) at \(clock(e.time))."
    }

    /// "Friday, December 25"
    func weekdayDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        f.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return plainSpaces(f.string(from: d))
    }

    /// Everything on the Tides list, in the order it's shown.
    func tideLists(_ t: TideLists) -> [String] {
        ["Previous tides."] + t.previous.map(datedTideEvent) + ["Next ten tides."] + t.next.map(datedTideEvent)
            + ["Next low tides below \(feet(TideLists.lowLimit))."] + t.lows.map(datedTideEvent)
            + (t.lows.count < 3 ? [noMoreTides(t, any: t.lows.isEmpty)] : [])
            + (t.highs.isEmpty ? [] : ["Highest tides in the next \(Self.tidePoolMonths) months."] + t.highs.map(datedTideEvent))
    }

    /// "None before March 25, 2027." or, after one or two, "No others before March 25, 2027."
    func noMoreTides(_ t: TideLists, any none: Bool) -> String { "\(none ? "None" : "No others") before \(longDate(t.searchEnd))." }
}
