import Foundation
import Testing
@testable import TideKit

@Suite struct TideListsTests {
    private let now = Scene.now

    /// A tide every 6 hours from 13 hours ago, highs first; `heights` overrides some.
    private func events(_ count: Int, _ heights: [Int: Double] = [:]) -> [TideEvent] {
        (0..<count).map { i in
            TideEvent(time: now + Double(i) * 6 * 3600 - 13 * 3600, height: heights[i] ?? (i % 2 == 0 ? 4 : 1), kind: i % 2 == 0 ? .high : .low)
        }
    }

    private func tide(_ events: [TideEvent], extremes: [TideEvent]?) -> StationSnapshot.TideData {
        .init(fetchedAt: now, events: events, curve: TideCurve(points: []), minusTides: [], minusTideSearchEnd: now + 90 * 86400, extremes: extremes)
    }

    @Test func previousAndNextTen() {
        let e = events(40), t = TideLists(tide(e, extremes: []), now: now)
        #expect(t.previous == [e[1], e[2]])
        #expect(t.next == Array(e[3..<13]))
        #expect(t.lows.isEmpty && t.highs.isEmpty)
        #expect(t.searchEnd == now + 90 * 86400)
    }

    /// Only tides still ahead count: the next three below −2 ft, and the three highest in time order.
    @Test func unusualTides() {
        let e = events(60, [1: -2.5, 5: -2.0, 7: -2.1, 21: -2.2, 23: -3, 25: -2.4, 2: 9, 6: 5, 14: 7, 30: 8, 40: 6])
        let t = TideLists(tide(Array(e.prefix(10)), extremes: TideLists.extremes(e, now: now)), now: now)
        #expect(t.lows == [e[7], e[21], e[23]])
        #expect(t.highs == [e[14], e[30], e[40]])
        // An older snapshot: only the tides it has, and it says how far they go.
        let old = TideLists(tide(Array(e.prefix(10)), extremes: nil), now: now)
        #expect(old.lows == [e[7]] && old.searchEnd == e[9].time)
        #expect(old.highs.isEmpty)
    }

    @Test func spokenWithDates() {
        let e = events(20, [7: -2.1]), t = TideLists(tide(e, extremes: [e[7], e[8]]), now: now), lines = Scene.speech.tideLists(t)
        if ProcessInfo.processInfo.environment["PRINT_SPOKEN"] != nil { print(lines.joined(separator: "\n")) }
        #expect(lines.first == "Previous tides.")
        let low = lines.firstIndex(of: "Next low tides below minus 2 feet.") ?? 0
        #expect(lines[low + 1] == Scene.speech.datedTideEvent(e[7]))
        #expect(lines[low + 2].hasPrefix("No others before "))
        #expect(Array(lines.suffix(2)) == ["Highest tides in the next 3 months.", Scene.speech.datedTideEvent(e[8])])
        #expect(lines[1].range(of: #"^Low tide 1 foot, [A-Z][a-z]+day, [A-Z][a-z]+ \d+ at "#, options: .regularExpression) != nil)
    }
}
