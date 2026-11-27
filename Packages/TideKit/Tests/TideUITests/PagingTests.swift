import SwiftUI
import Testing
import TideKit
@testable import TideUI

@Suite struct PagingTests {
    @Test func normalTextPagesOnlyWhenWarningsOverflow() {
        #expect(WidgetPlan.beach(warnings: 1, size: .small, type: .large) == [.main(1)])
        #expect(WidgetPlan.beach(warnings: 5, size: .small, type: .large) == [.main(2), .warnings(2..<5), .seas])
        #expect(WidgetPlan.beach(warnings: 6, size: .small, type: .xLarge) == [.main(1), .warnings(1..<3), .warnings(3..<5), .warnings(5..<6), .seas])
        #expect(WidgetPlan.beach(warnings: 1, size: .medium, type: .large) == [.main(1)])
        #expect(WidgetPlan.beach(warnings: 5, size: .medium, type: .large) == [.main(2), .warnings(2..<5), .extras])
        #expect(WidgetPlan.beach(warnings: 3, size: .large, type: .large) == [.main(3)])
        #expect(WidgetPlan.beach(warnings: 5, size: .large, type: .large) == [.main(3), .warnings(3..<5)])
        #expect(WidgetPlan.beach(warnings: 4, size: .extraLarge, type: .large) == [.main(4)])
    }

    @Test func veryLargeTextPagesWarningsThenTideThenSea() {
        #expect(WidgetPlan.beach(warnings: 2, size: .small, type: .xxxLarge)
                == [.bigWarnings(0..<1), .bigWarnings(1..<2), .bigTide, .bigSeas, .bigWind])
        #expect(WidgetPlan.beach(warnings: 5, size: .medium, type: .accessibility5)
                == [.bigWarnings(0..<2), .bigWarnings(2..<4), .bigWarnings(4..<5), .bigTide, .bigSeas, .bigWind])
        #expect(WidgetPlan.beach(warnings: 0, size: .large, type: .xxLarge) == [.main(0)])
        #expect(WidgetPlan.beach(warnings: 0, size: .large, type: .accessibility1) == [.bigTide, .bigSeas, .bigWind])
        // The large widget's chart collapses from XXL; small and medium hold until Largest standard.
        #expect(WidgetPlan.beach(warnings: 0, size: .medium, type: .xxLarge) == [.main(0)])
    }

    @Test func seaPages() {
        #expect(WidgetPlan.sea(graph: .wind, size: .small, type: .large) == [.normal])
        #expect(WidgetPlan.sea(graph: .wind, size: .small, type: .xxxLarge) == [.bigValues(.wind), .bigChart(.wind)])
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

