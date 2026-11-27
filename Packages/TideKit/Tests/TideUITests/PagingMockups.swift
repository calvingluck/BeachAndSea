import SwiftUI
import Testing
import TideKit
@testable import TideUI

/// MOCKUPS ONLY (not used by the app): tap-to-page widgets, for the user to approve before coding.
/// Run on the iPhone simulator so text follows Dynamic Type:
/// TEST_RUNNER_RENDER_DIR=<dir> xcodebuild test -scheme TideKit-Package -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:TideUITests

/// Page number in the bottom-right corner ("1/3"); tapping it turns the page. It grows less than the text.
private struct PageNumber: View {
    let page: Int, of: Int
    var body: some View {
        Text("\(page)/\(of)")
            .font(.caption.weight(.bold))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Color.secondary.opacity(0.18), in: Capsule())
            .fixedSize()
    }
}

/// A row whose content uses the space to the left of the page number.
private struct LastRow<Content: View>: View {
    let page: Int, of: Int
    @ViewBuilder let content: Content
    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            content.frame(maxWidth: .infinity, alignment: .leading)
            PageNumber(page: page, of: of)
        }
    }
}

private struct WarnRow: View {
    let w: BeachWarning
    var big = false
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            SeverityBadge(w)
            Text(w.kind.shortLabel).fontWeight(.bold).fixedSize(horizontal: false, vertical: true)
        }
        .font(big ? .headline : .caption2)
        .lineLimit(2)   // long names wrap instead of "…"
    }
}

/// Small Beach page 1 (normal text, too many warnings).
private struct SmallPage1: View {
    let d: Display
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1); Spacer(); RoughBadge(sea: d.seaState, compact: true) }
            HStack { TrendLabel(d: d, font: .subheadline, showWord: false); Spacer(); Text("r\(d.ratioText)").font(.subheadline.weight(.bold)).foregroundStyle(.red) }
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) { ForEach(0..<2, id: \.self) { CompactEventRow(e: d.nextEvents[$0]) } }
                VStack(alignment: .leading, spacing: 1) { ForEach(2..<4, id: \.self) { CompactEventRow(e: d.nextEvents[$0]) } }
            }
            WarnRow(w: d.warnings[0])
            Spacer(minLength: 0)
            LastRow(page: 1, of: 3) { WarnRow(w: d.warnings[1]) }
        }
    }
}

/// Later small pages: warnings, then the sea readings page 1 dropped.
private struct SmallMore: View {
    let d: Display
    let warnings: [BeachWarning]
    var sea = false
    let page: Int, of: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(d.stationName).font(.caption.weight(.semibold)).foregroundStyle(Contrast.secondary).lineLimit(1)
            if sea {
                Label(d.wavesSummary, systemImage: "water.waves").font(.caption.weight(.medium))
                Label("Wind 15 kt NW", systemImage: "wind").font(.caption.weight(.medium))
                Spacer(minLength: 0)
                LastRow(page: page, of: of) { Text("Gusts 22 kt").font(.caption.weight(.medium)) }
            } else {
                ForEach(warnings.dropLast()) { WarnRow(w: $0) }
                Spacer(minLength: 0)
                if let last = warnings.last { LastRow(page: page, of: of) { WarnRow(w: last) } }
            }
        }
    }
}

/// Very large text: one item per page; its last line shares the row with the page number.
private struct BigPage<Content: View, Last: View>: View {
    let page: Int, of: Int
    @ViewBuilder let content: Content
    @ViewBuilder let last: Last
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            content
            Spacer(minLength: 0)
            LastRow(page: page, of: of) { last }
        }
    }
}

/// Medium Beach page 1: the normal layout; the last warning line shares its row with "1/2".
private struct MediumPage1: View {
    let d: Display
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack { Text(d.stationName).font(.subheadline.weight(.semibold)); Spacer(); RoughBadge(sea: d.seaState) }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    TrendLabel(d: d, font: .subheadline)
                    ForEach(0..<3, id: \.self) { EventRow(e: d.nextEvents[$0], now: d.date) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                Divider()
                VStack(alignment: .leading, spacing: 1) {
                    BuoySourceLabel(station: d.waveStation, time: d.waveTime, now: d.date)
                    HStack(spacing: 6) { Stat(label: "WVHT", value: "6.2", unit: "ft", emphasize: true); Stat(label: "DPD", value: "9", unit: "s", emphasize: true) }
                    HStack(spacing: 6) { Text("Ratio 1.44").font(.caption.weight(.bold)).foregroundStyle(.red); Stat(label: "APD", value: "6.8", unit: "s") }
                    HStack(spacing: 6) { Stat(label: "GST", value: "22", unit: "kt", emphasize: true); Stat(label: "WSPD", value: "15", unit: "kt NW") }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            WarningLine(w: d.warnings[0], now: d.date)
            LastRow(page: 1, of: 2) { WarningLine(w: d.warnings[1], now: d.date) }
        }
    }
}

private struct MediumPage2: View {
    let d: Display
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(d.stationName).font(.subheadline.weight(.semibold)).foregroundStyle(Contrast.secondary)
            ForEach(Array(d.warnings.dropFirst(2).dropLast())) { WarningLine(w: $0, now: d.date) }
            Spacer(minLength: 0)
            LastRow(page: 2, of: 2) { WarningLine(w: d.warnings.last!, now: d.date) }
        }
    }
}

/// Very large text, small widget: shape on its own line, words stacked, start time only if not yet in effect.
private struct StackedWarning: View {
    let w: BeachWarning
    let now: Date
    let page: Int, of: Int
    /// In effect now: no time. Starts later: "from 17:00" today, "from Sat" another day.
    var start: String? {
        guard let s = w.start, s > now else { return nil }
        return Calendar.current.isDate(s, inSameDayAs: now) ? Fmt.time(s) : Fmt.weekday(s)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SeverityBadge(w).font(.headline)
            Text(w.kind.shortLabel.replacingOccurrences(of: " ", with: "\n"))
                .font(.headline.weight(.bold)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            LastRow(page: page, of: of) { Text(start ?? " ").font(.body) }
        }
    }
}

/// Very large text, medium widget: one warning per page, start time only if not yet in effect.
private struct WideWarning: View {
    let w: BeachWarning
    let now: Date
    let page: Int, of: Int
    var body: some View {
        let start = StackedWarning(w: w, now: now, page: page, of: of).start
        VStack(alignment: .leading, spacing: 2) {
            WarnRow(w: w, big: true)
            Spacer(minLength: 0)
            LastRow(page: page, of: of) { Text(start ?? " ").font(.body) }
        }
    }
}

/// Mixed case for very large text: narrower than capitals ("Sneaker Waves" vs "SNEAKER WAVES").
private func mixed(_ w: BeachWarning) -> String {
    w.kind.shortLabel.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
}

/// In effect: no time. Later today: start time. Another day: start day.
private func startText(_ w: BeachWarning, now: Date) -> String? {
    guard let s = w.start, s > now else { return nil }
    return Calendar.current.isDate(s, inSameDayAs: now) ? Fmt.time(s) : Fmt.weekday(s)
}

private struct MixedRow: View {
    let w: BeachWarning
    let now: Date
    var showTime = true
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            SeverityBadge(w)
            Text(mixed(w)).fontWeight(.bold)
            if showTime, let t = startText(w, now: now) { Text(t).fontWeight(.regular) }
        }
        .font(.headline)
        .lineLimit(1)
    }
}

/// Medium, very large text: two warnings per page; the second shares its row with the page number.
private struct MediumTwo: View {
    let a: BeachWarning, b: BeachWarning
    let now: Date
    let page: Int, of: Int
    var body: some View {
        // Each warning gets a full-width line; the second one's start time (if any) goes on the bottom
        // line beside the page number.
        VStack(alignment: .leading, spacing: 2) {
            MixedRow(w: a, now: now)
            Spacer(minLength: 0)
            // The second warning (and its start time) may wrap onto the line beside the page number.
            LastRow(page: page, of: of) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    SeverityBadge(b)
                    (Text(mixed(b)).fontWeight(.bold) + Text(startText(b, now: now).map { " " + $0 } ?? ""))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.headline)
            }
        }
    }
}

/// Small, very large text, mixed case: shape on its own line, words stacked.
private struct SmallMixed: View {
    let w: BeachWarning
    let now: Date
    let page: Int, of: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SeverityBadge(w).font(.headline)
            Text(mixed(w)).font(.headline.weight(.bold)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            LastRow(page: page, of: of) { Text(startText(w, now: now) ?? " ").font(.body) }
        }
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil))
@MainActor struct PagingMockups {
    let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RENDER_DIR"] ?? "/tmp")

    func render<V: View>(_ v: V, _ size: CGSize, _ name: String, type: DynamicTypeSize, padding: CGFloat = 16) {
        let framed = v.padding(padding)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, type)
        let r = ImageRenderer(content: framed)
        r.scale = 2
        #if canImport(UIKit)
        guard let png = r.uiImage?.pngData() else { return }
        try? png.write(to: dir.appendingPathComponent("page-\(name).png"))
        #endif
    }

    @Test func mockups() {
        let now = Date.now
        let d = StationSnapshot.preview(now: now).display(at: now)
        let small = CGSize(width: 158, height: 158), medium = CGSize(width: 364, height: 170)
        let w = d.warnings
        let m = SmallTideView.margin

        // 1. Small Beach, default text, 5 warnings: 3 pages.
        render(SmallPage1(d: d), small, "small-default-1", type: .large, padding: m)
        render(SmallMore(d: d, warnings: Array(w.dropFirst(2)), page: 2, of: 3), small, "small-default-2", type: .large, padding: m)
        render(SmallMore(d: d, warnings: [], sea: true, page: 3, of: 3), small, "small-default-3", type: .large, padding: m)

        // 2. Small Beach with text set to Accessibility 3, shown at the small widget's ceiling (Accessibility 1).
        let cap = DynamicTypeSize.accessibility1
        render(BigPage(page: 1, of: 7) { WarnRow(w: w[0], big: true) } last: { Text("until Sat 14:14").font(.body) }, small, "small-ax3-1", type: cap, padding: m)
        render(BigPage(page: 2, of: 7) { WarnRow(w: w[1], big: true) } last: { Text("until 17:14").font(.body) }, small, "small-ax3-2", type: cap, padding: m)
        render(BigPage(page: 6, of: 7) {
            Text("↓ 5.9 ft").font(.headline.weight(.bold))
        } last: { Text("▼12:26 2.8").font(.body.weight(.semibold)).foregroundStyle(.blue) }, small, "small-ax3-6", type: cap, padding: m)
        render(BigPage(page: 7, of: 7) {
            Text("ROUGH").font(.headline.weight(.heavy)).foregroundStyle(.red)
            Text("Waves 6.2 ft").font(.body.weight(.semibold))
        } last: { Text("every 9 s").font(.body) }, small, "small-ax3-7", type: cap, padding: m)

        // v3: very large text with the user's rule (no "until"; start time or day only if not yet in effect).
        let later = BeachWarning(id: "g", kind: .gale, title: "Gale Warning", start: Calendar.current.startOfDay(for: now) + 86400 + 10 * 3600, end: now + 40 * 3600)
        let today = BeachWarning(id: "s", kind: .storm, title: "Storm Warning", start: now + 2 * 3600, end: now + 20 * 3600)
        let sc = DynamicTypeSize.xxxLarge, mc = DynamicTypeSize.accessibility2
        render(StackedWarning(w: w[0], now: now, page: 1, of: 7), small, "v3-small-1", type: sc, padding: m)
        render(StackedWarning(w: today, now: now, page: 2, of: 7), small, "v3-small-2", type: sc, padding: m)
        render(StackedWarning(w: later, now: now, page: 3, of: 7), small, "v3-small-3", type: sc, padding: m)
        render(BigPage(page: 6, of: 7) {
            Text("↓ 5.9 ft").font(.headline.weight(.bold))
            Text("▼ 12:26").font(.body.weight(.semibold)).foregroundStyle(.blue)
        } last: { Text("2.8 ft").font(.body.weight(.semibold)).foregroundStyle(.blue) }, small, "v3-small-6", type: sc, padding: m)
        render(WideWarning(w: w[0], now: now, page: 1, of: 7), medium, "v3-medium-1", type: mc)
        render(WideWarning(w: today, now: now, page: 2, of: 7), medium, "v3-medium-2", type: mc)
        render(WideWarning(w: later, now: now, page: 3, of: 7), medium, "v3-medium-3", type: mc)

        // v4: mixed case; medium fits two warnings per page.
        render(MediumTwo(a: w[0], b: today, now: now, page: 1, of: 5), medium, "v4-medium-1", type: mc)
        render(MediumTwo(a: later, b: w[1], now: now, page: 2, of: 5), medium, "v4-medium-2", type: mc)
        render(SmallMixed(w: w[0], now: now, page: 1, of: 7), small, "v4-small-1", type: sc, padding: m)
        render(SmallMixed(w: today, now: now, page: 2, of: 7), small, "v4-small-2", type: sc, padding: m)
        render(SmallMixed(w: later, now: now, page: 3, of: 7), small, "v4-small-3", type: sc, padding: m)

        // Ceiling trials for the small widget.
        for (tag, t) in [("xxxl", DynamicTypeSize.xxxLarge), ("ax1", .accessibility1)] {
            render(BigPage(page: 1, of: 7) { WarnRow(w: w[0], big: true) } last: { Text("until Sat 14:14").font(.body) }, small, "trial-small-\(tag)-1", type: t, padding: m)
            render(BigPage(page: 6, of: 7) { Text("↓ 5.9 ft").font(.headline.weight(.bold)) } last: { Text("▼12:26 2.8").font(.body.weight(.semibold)).foregroundStyle(.blue) }, small, "trial-small-\(tag)-6", type: t, padding: m)
        }
        // Ceiling trials for the medium widget.
        for (tag, t) in [("ax1", DynamicTypeSize.accessibility1), ("ax2", .accessibility2)] {
            render(BigPage(page: 1, of: 7) { WarnRow(w: w[0], big: true) } last: { Text("until Sat 14:14").font(.body) }, medium, "trial-medium-\(tag)-1", type: t)
            render(BigPage(page: 6, of: 7) { Text("↓ Tide 5.9 ft").font(.headline.weight(.bold)) } last: { Text("▼ Low 12:26  2.8 ft").font(.body.weight(.semibold)).foregroundStyle(.blue) }, medium, "trial-medium-\(tag)-6", type: t)
        }

        // 3. Medium Beach, default text, 5 warnings: 2 pages.
        render(MediumPage1(d: d), medium, "medium-default-1", type: .large)
        render(MediumPage2(d: d), medium, "medium-default-2", type: .large)

        // 4. Medium Beach at Accessibility 3 (its ceiling): one item per page.
        let ax = DynamicTypeSize.accessibility3
        render(BigPage(page: 1, of: 7) { WarnRow(w: w[0], big: true) } last: { Text("until Sat 14:14").font(.body) }, medium, "medium-ax3-1", type: ax)
        render(BigPage(page: 6, of: 7) {
            Text("↓ Tide 5.9 ft").font(.headline.weight(.bold))
        } last: { Text("▼ Low 12:26  2.8 ft").font(.body.weight(.semibold)).foregroundStyle(.blue) }, medium, "medium-ax3-6", type: ax)
    }
}
