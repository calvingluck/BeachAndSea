import SwiftUI
import Testing
import TideKit
@testable import TideUI

@Suite struct PagingTests {
    @Test func normalTextPagesOnlyWhenWarningsOverflow() {
        // Small (session 13): the graph page, then tide times, waves and wind, then the warnings last.
        #expect(WidgetPlan.beach(warnings: 0, size: .small, type: .large) == [.graph, .seas])
        #expect(WidgetPlan.beach(warnings: 1, size: .small, type: .large) == [.graph, .seas, .warnings(0..<1)])
        #expect(WidgetPlan.beach(warnings: 5, size: .small, type: .large) == [.graph, .seas, .warnings(0..<5)])
        #expect(WidgetPlan.beach(warnings: 6, size: .small, type: .xLarge) == [.graph, .tideTimes, .seas, .warnings(0..<6)])
        #expect(WidgetPlan.beach(warnings: 1, size: .medium, type: .large) == [.main(1)])
        #expect(WidgetPlan.beach(warnings: 5, size: .medium, type: .large) == [.main(2), .warnings(2..<5), .extras])
        #expect(WidgetPlan.beach(warnings: 3, size: .large, type: .large) == [.main(3)])
        #expect(WidgetPlan.beach(warnings: 5, size: .large, type: .large) == [.main(3), .warnings(3..<5)])
        #expect(WidgetPlan.beach(warnings: 4, size: .extraLarge, type: .large) == [.main(4)])
    }

    /// Larger text (session 12): graph first and "+N more" on small and medium; the small widget's warnings
    /// come last (session 13).
    @Test func largerTextPagesGraphFirst() {
        #expect(WidgetPlan.beach(warnings: 2, size: .small, type: .xxxLarge) == [.graph, .tideTimes, .seas, .warnings(0..<2)])
        #expect(WidgetPlan.beach(warnings: 0, size: .small, type: .xxxLarge) == [.graph, .tideTimes, .seas])
        #expect(WidgetPlan.beach(warnings: 5, size: .medium, type: .accessibility5) == [.graph, .bigTide, .bigSeas])
        #expect(WidgetPlan.beach(warnings: 0, size: .large, type: .xxLarge) == [.main(0)])
        #expect(WidgetPlan.beach(warnings: 0, size: .large, type: .accessibility1) == [.bigTide, .bigSeas])
        #expect(WidgetPlan.beach(warnings: 0, size: .medium, type: .xxLarge) == [.graph, .extras])
        #expect(WidgetPlan.beach(warnings: 5, size: .large, type: .xLarge) == [.main(5), .buoys])
    }

    /// The page counts with 5 warnings at 110 / 120 / 135% (user's rules, session 12; small session 13):
    /// small 4, medium 2/2/3, large and extra-large 2.
    @Test func pageCountsWithFiveWarnings() {
        let counts: (WidgetSize) -> [Int] = { size in
            [DynamicTypeSize.xLarge, .xxLarge, .xxxLarge].map { WidgetPlan.beach(warnings: 5, size: size, type: $0).count }
        }
        #expect(counts(.small) == [4, 4, 4])
        #expect(counts(.medium) == [2, 2, 3])
        #expect(counts(.large) == [2, 2, 2])
        #expect(counts(.extraLarge) == [2, 2, 2])
    }

    @Test func seaPages() {
        #expect(WidgetPlan.sea(graph: .wind, size: .small, type: .large) == [.normal])
        #expect(WidgetPlan.sea(graph: nil, size: .large, type: .accessibility2).count == 7)
    }

    @Test func ceilings() {
        #expect(WidgetSize.small.textCeiling == .xxxLarge)
        #expect(WidgetSize.medium.textCeiling == .accessibility2)
        #expect(WidgetSize.large.textCeiling == .accessibility2)
    }

    @Test func veryLargeTextWarningTimes() {
        let now = Date.now
        let inEffect = BeachWarning(id: "1", kind: .gale, title: "Gale Warning", start: now - 60, end: now + 3600)
        let later = BeachWarning(id: "2", kind: .gale, title: "Gale Warning", start: now + 2 * 86400, end: now + 3 * 86400)
        #expect(inEffect.startText(now: now) == nil)
        #expect(later.startText(now: now) == Fmt.weekday(now + 2 * 86400))
        #expect(BeachWarning(id: "3", kind: .highWind, title: "High Wind Warning").mixedLabel == "High Wind Warning")
        #expect(BeachWarning(id: "4", kind: .coastalFloodAdvisory, title: "").mixedLabel == "Coastal Flood Adv")
    }
}

