import SwiftUI
import TideKit

// Small and medium Sea widgets above 100% text (user's rule, session 7): page 1 is the graph, as large
// as possible, with one row of values and "1/N" at the far right; every line of text follows on the
// next pages.

enum SeaZoom {
    /// Every line of text, in reading order.
    @MainActor static func lines(_ d: Display, graph: SeaGraph, size: WidgetSize, boat: Boat?) -> [AnyView] {
        var out: [AnyView] = [
            AnyView(Text(d.stationName).font(.subheadline.weight(.semibold)).minimumScaleFactor(0.8)),
            AnyView(SeaSourceLabel(d: d, graph: graph, wraps: true)),
        ]
        if graph == .waves, d.seaState.isRough { out.append(AnyView(RoughBadge(sea: d.seaState, compact: true))) }
        out += MediumStats(d: d, graph: graph).items.map(\.view)
        if graph == .weather, !d.fogSpans.isEmpty { out.append(AnyView(RainFogLine(d: d, fog: true, rain: false))) }
        out.append(AnyView(Text("┄ forecast").font(.caption2).foregroundStyle(Contrast.secondary)))
        // The topic's status line, then each of its alerts on its own line.
        let topic = TopicLine(d: d, graph: graph, boat: boat)
        if graph == .waves {
            out.append(AnyView(BoatLine(d: d, boat: boat, compact: false, title: graph.title).minimumScaleFactor(0.8)))
        } else {
            out.append(AnyView(HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(graph.title).fontWeight(.heavy).foregroundStyle(Contrast.secondary)
                if let w = topic.word { Text(w.text).fontWeight(.heavy).foregroundStyle(w.color).accentable() }
            }.font(.caption.weight(.semibold))))
            // "next 24 h 46–50°F", "fog" or "peak G 35 kt 17:00", each on its own line, wrapping if needed.
            if topic.word == nil || graph == .weather, d.topicAlerts(graph).isEmpty, let detail = topic.detail {
                for part in detail.components(separatedBy: " · ") {
                    out.append(AnyView(Text(part).font(.caption).foregroundStyle(Contrast.secondary).lineLimit(2)))
                }
            }
        }
        for a in d.topicAlerts(graph) {
            out.append(AnyView(HStack(alignment: .firstTextBaseline, spacing: 3) {
                SeverityBadge(a.severity, red: a.red)
                // Alert names wrap rather than being cut off.
                Text(a.label).fontWeight(.semibold).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if let st = a.start {
                    Text(Calendar.current.isDate(st, inSameDayAs: d.date) ? Fmt.time(st) : Fmt.weekday(st)).foregroundStyle(Contrast.secondary)
                }
            }.font(.caption)))
        }
        return out
    }

    /// Most pages a widget can show (the graph page plus text pages).
    static let maxPages = 12
}

struct SeaZoomedView: View {
    let d: Display
    let graph: SeaGraph
    let size: WidgetSize
    let boat: Boat?
    let pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let lines = SeaZoom.lines(d, graph: graph, size: size, boat: boat)
        // Every possible page number, so the layout can show the right "k/N" once it knows N.
        let buttons = (2...SeaZoom.maxPages).flatMap { n in (0..<n).map { (page: $0, count: n) } }
        TextPagesLayout(page: max(0, pager.page), lineCount: lines.count, buttons: buttons.map { ($0.page, $0.count) }) {
            graphPage
            // One ForEach with unique IDs (duplicate IDs among siblings crash): lines, then page numbers.
            ForEach(0..<(lines.count + buttons.count), id: \.self) { i in
                // Each wrapped in a frame, so every entry is exactly one subview for the layout.
                if i < lines.count {
                    lines[i].fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    pager.button(buttons[i - lines.count].page, buttons[i - lines.count].count).fixedSize().frame(alignment: .trailing)
                }
            }
        }
        .monospacedDigit()
        .lineLimit(2)
    }

    /// Page 1: the graph as large as possible, then one row of values; the page number sits at its right.
    private var graphPage: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Axis numbers grow less than the text, so the graph keeps its room.
            SeaChart(d: d, graph: graph, axes: true)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(maxHeight: .infinity)
            ViewThatFits(in: .horizontal) {
                ForEach(Array(stride(from: firstRow.count, through: 1, by: -1)), id: \.self) { c in
                    HStack(spacing: 5) { ForEach(0..<c, id: \.self) { firstRow[$0] } }.fixedSize()
                }
                Color.clear.frame(width: 1, height: 1)
            }
            .lineLimit(1)
            .padding(.trailing, TextPagesLayout.pagerReserve)
            .frame(minHeight: 28, alignment: .leading)
        }
    }

    /// Page 1's row: as many of the main values as fit.
    private var firstRow: [AnyView] {
        let w = d.waves, m = d.wind
        switch graph {
        case .waves:
            var out = [AnyView(Stat(label: "HT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)),
                       AnyView(Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd))]
            if let r = d.runUp, let last = r.latest {
                out.append(AnyView(Stat(label: "RU", value: Fmt.num(last.value) + (r.isRising ? "↑" : ""), emphasize: true, color: SeaColor.runUp)))
            }
            return out
        case .wind:
            return [AnyView(Stat(label: Fmt.compass(m?.windDirection?.value).isEmpty ? "WSPD" : Fmt.compass(m?.windDirection?.value),
                                 value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)),
                    AnyView(Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst))]
        case .weather:
            var out = [AnyView(Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.atmp)),
                       AnyView(Stat(label: "Sea", value: Fmt.num(d.seaTempF?.value), unit: "°F", emphasize: true, color: SeaColor.wtmp))]
            if let f = d.feelsLikeNow { out.append(AnyView(Stat(label: "Feels", value: Fmt.num(f.value), unit: "°F", color: Contrast.feelsLikeText))) }
            return out
        }
    }
}

/// Pages of text measured at the widget's real size: lines (wrapped as needed) fill each page from the
/// top and never get cut off; the page number goes in the bottom-right corner. Page 1 is the graph.
/// Subviews: the graph page, the lines, then a page-number button for every (page, count) pair; the
/// ones not needed are placed out of sight.
struct TextPagesLayout: Layout {
    let page: Int
    let lineCount: Int
    let buttons: [(Int, Int)]
    static let pagerReserve: CGFloat = 48
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    /// The lines on each text page.
    private func pages(_ lines: LayoutSubviews, width: CGFloat, height: CGFloat) -> [Range<Int>] {
        var out: [Range<Int>] = []
        var start = 0, y: CGFloat = 0
        for (i, line) in lines.enumerated() {
            let h = line.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            if i > start, y + h > height {
                out.append(start..<i)
                start = i
                y = 0
            }
            y += h + spacing
        }
        if start < lines.count { out.append(start..<lines.count) }
        return out
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 1 + lineCount + buttons.count else { return }
        let graph = subviews[0]
        let lines = subviews[1..<(1 + lineCount)]
        let pagers = subviews[(1 + lineCount)..<subviews.count]
        let pagerSize = pagers.first?.sizeThatFits(.unspecified) ?? CGSize(width: 40, height: 24)
        let textPages = pages(lines, width: bounds.width, height: bounds.height - pagerSize.height - spacing)
        let count = min(SeaZoom.maxPages, 1 + textPages.count)
        let current = page % count
        let away = CGPoint(x: bounds.maxX + 10_000, y: bounds.maxY + 10_000)

        if current == 0 {
            graph.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        } else {
            graph.place(at: away, proposal: .zero)
        }
        let shown = current == 0 ? 0..<0 : textPages[current - 1]
        var y = bounds.minY
        for (i, line) in lines.enumerated() {
            if shown.contains(i) {
                let h = line.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
                line.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: h))
                y += h + spacing
            } else {
                line.place(at: away, proposal: .zero)
            }
        }
        for (i, b) in pagers.enumerated() {
            if buttons[i] == (current, count) {
                b.place(at: CGPoint(x: bounds.maxX, y: bounds.maxY), anchor: .bottomTrailing, proposal: .unspecified)
            } else {
                b.place(at: away, proposal: .zero)
            }
        }
    }
}
