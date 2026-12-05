import SwiftUI
import TideKit

// The small Beach widget's pages (session 13, user's design): page 1 the graph with the top warning's
// symbol and as many tide times as fit; then the other tide times, waves and wind; the warnings last
// ("+N more"; a tap opens the app with all of them).

enum SmallBeach {
    /// Page 1's layouts, best first: (tide times, the graph's minimum height, time labels). Page 2 measures
    /// the same list to know how many tide times page 1 shows.
    static let options: [(tides: Int, minGraph: CGFloat, times: Bool)] = [
        (4, 40, true), (2, 36, true), (1, 30, true), (0, 30, true), (0, 16, false),
    ]

    /// Page 1 with `tides` tide times; `button` is nil when only measuring.
    @MainActor static func first(_ d: Display, tides k: Int, minGraph: CGFloat, times: Bool, button: AnyView?) -> some View {
        let events = Array(d.nextEvents.prefix(k))
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                if let w = d.warnings.first { SeverityBadge(w).font(.caption) }
            }
            // The tide height never gets cut off: if both don't fit, the run-up index is left out.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize(); Spacer(minLength: 0); SmallRunUp(d: d) }
                HStack(spacing: 4) { TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize(); Spacer(minLength: 0) }
            }
            if !events.isEmpty {
                // Two to a row, in reading order; fixed width, so a row too wide for the widget doesn't fit.
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 1) {
                    ForEach(Array(stride(from: 0, to: events.count, by: 2)), id: \.self) { i in
                        GridRow {
                            CompactEventRow(e: events[i])
                            if i + 1 < events.count { CompactEventRow(e: events[i + 1]) }
                        }
                    }
                }
                .fixedSize()
            }
            ChartSlot(tag: times ? 1 : 0)
                .frame(minHeight: minGraph, maxHeight: .infinity)
                .padding(.top, 2)
                .padding(.horizontal, SmallSeaView.graphBleed)
                .overlay(alignment: .bottomTrailing) {
                    if let button { button.background(.background, in: Capsule()) }
                }
        }
        .font(.caption2.weight(.medium))
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// Page 1: the graph, the top warning's symbol and the tide times that fit.
struct SmallBeachGraphPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        FirstFitting {
            ForEach(SmallBeach.options.indices, id: \.self) { i in
                let o = SmallBeach.options[i]
                SmallBeach.first(d, tides: o.tides, minGraph: o.minGraph, times: o.times,
                                 button: pager.button(pager.page % count, count))
            }
        }
        .chartHost { tag in TideChart(d: d, compact: true, small: true, times: tag == 1) }
    }
}

/// A later page that starts where page 1's tide times stopped. Page 1's layouts are measured (never shown)
/// at the same size, and the first that fits says how many tide times it shows; only page 1's fit counts.
struct AfterSmallBeachGraph<Content: View>: View {
    let d: Display
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        let options = SmallBeach.options
        MatchFirstPage(count: options.count) {
            ForEach(options.indices, id: \.self) { i in
                SmallBeach.first(d, tides: options[i].tides, minGraph: options[i].minGraph, times: options[i].times, button: nil)
                    .hidden()
            }
            ForEach(options.indices, id: \.self) { i in content(options[i].tides) }
        }
    }
}

/// Subviews: `count` measured layouts, then `count` contents. Shows the content of the first layout that
/// fits (the last if none does), as `FirstFitting` would choose on page 1.
private struct MatchFirstPage: Layout {
    let count: Int

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 * count else { return }
        let p = ProposedViewSize(bounds.size)
        let chosen = (0..<count).first { i in
            let size = subviews[i].sizeThatFits(p)
            return size.width <= bounds.width + 0.5 && size.height <= bounds.height + 0.5
        } ?? count - 1
        let away = CGPoint(x: bounds.minX - 10_000, y: bounds.minY)
        for i in 0..<count { subviews[i].place(at: away, proposal: .zero) }
        for i in 0..<count {
            subviews[count + i].place(at: i == chosen ? bounds.origin : away, proposal: i == chosen ? p : .zero)
        }
    }
}

/// The last page: as many warnings as fit, then "+N more" (session 13).
struct SmallWarningsPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        FirstFitting {
            ForEach(Array(stride(from: d.warnings.count, through: 1, by: -1)), id: \.self) { k in
                VStack(alignment: .leading, spacing: 3) {
                    Text(d.stationName).font(.caption.weight(.semibold)).foregroundStyle(Contrast.secondary).lineLimit(1)
                    PagedWarnings(d: d, range: 0..<k, pager: pager, count: count, short: true, rest: true)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
