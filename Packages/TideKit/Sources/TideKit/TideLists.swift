import Foundation

/// The tides on the Beach widget's details screen (user, December 25, 2026): the previous high and low, the next ten,
/// and the three lowest and three highest in the 3-month search (fixed limits would suit only some beaches).
public struct TideLists: Sendable {
    /// The last high and the last low, in time order.
    public let previous: [TideEvent]
    public let next: [TideEvent]
    /// In time order; empty until the 3-month search is in.
    public let lowest: [TideEvent]
    public let highest: [TideEvent]

    public init(_ tide: StationSnapshot.TideData, now: Date) {
        let events = tide.events.sorted { $0.time < $1.time }
        previous = [TideEvent.Kind.high, .low].compactMap { k in events.last { $0.kind == k && $0.time <= now } }.sorted { $0.time < $1.time }
        next = events.upcoming(after: now, limit: 10)
        lowest = Self.most(.low, tide.extremes ?? [], after: now, limit: 3)
        highest = Self.most(.high, tide.extremes ?? [], after: now, limit: 3)
    }

    /// The lowest lows or the highest highs still ahead, in time order.
    static func most(_ kind: TideEvent.Kind, _ events: [TideEvent], after now: Date, limit: Int) -> [TideEvent] {
        let ahead = events.filter { $0.kind == kind && $0.time > now }.sorted { kind == .low ? $0.height < $1.height : $0.height > $1.height }
        return ahead.prefix(limit).sorted { $0.time < $1.time }
    }

    /// Ten of each, so the lists stay full while the phone is offline for some days.
    static func extremes(_ events: [TideEvent], now: Date) -> [TideEvent] {
        most(.low, events, after: now, limit: 10) + most(.high, events, after: now, limit: 10)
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
        [("Previous tides.", t.previous), ("Next ten tides.", t.next), ("Lowest tides in the next \(Self.tidePoolMonths) months.", t.lowest),
         ("Highest tides in the next \(Self.tidePoolMonths) months.", t.highest)]
            .flatMap { title, events in events.isEmpty ? [] : [title] + events.map(datedTideEvent) }
    }
}
