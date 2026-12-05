import SwiftUI
import TideKit

// Small and medium Sea widgets above 100% text (user's rule, session 7): page 1 is the graph, as large
// as possible, with one row of values and "1/N" at the far right; every line of text follows on the
// next pages.

enum SeaZoom {
    /// The text pages' lines in reading order. The topic's alerts (`alerts`) are never split over pages:
    /// as many as fit where they start, then "+N more" (`more[k - 1]` is "+k more"; session 13).
    struct Lines {
        var lines: [AnyView] = []
        var alerts: Range<Int> = 0..<0
        var more: [AnyView] = []
        /// Lines left out rather than starting a page of their own (the "┄ forecast" key).
        var optional: Set<Int> = []
        /// The status line(s): kept on the same page as the first alert.
        var status: Range<Int> = 0..<0
    }

    /// Session 13 (user's order): the place name and the values not already on page 1, then the status line
    /// and the alerts at the end. Small: only the values the 100% widget shows (no buoy line, no key).
    /// Medium: the buoy line, the other values and "┄ forecast".
    @MainActor static func lines(_ d: Display, graph: SeaGraph, size: WidgetSize, boat: Boat?) -> Lines {
        var out = Lines()
        let small = size == .small
        let rough = graph == .waves && d.seaState.isRough
        // Small: a smaller gray name (caption2, session 13), so the values, status and an alert fit on one page.
        let name = small
            ? Text(d.stationName).font(.caption2.weight(.semibold)).foregroundStyle(Contrast.secondary)
            : Text(d.stationName).font(.subheadline.weight(.semibold))
        let nameView = name.minimumScaleFactor(0.8)
        if !small && rough {
            out.lines.append(AnyView(HStack(spacing: 6) { nameView; RoughBadge(sea: d.seaState, compact: true) }))
        } else {
            out.lines.append(AnyView(nameView))
        }
        // Page 2 (user, session 13): the values and the key; page 1 already has the top alert's symbol.
        if small && rough { out.lines.append(AnyView(RoughBadge(sea: d.seaState, compact: true))) }
        if !small { out.lines.append(AnyView(SeaSourceLabel(d: d, graph: graph, wraps: true))) }
        out.lines += valueLines(d, graph: graph, small: small)
        if !small {
            out.optional.insert(out.lines.count)
            out.lines.append(AnyView(Text("┄ forecast").font(.caption2).foregroundStyle(Contrast.secondary)))
        }
        // Then, at the end, the topic's status line and its alerts.
        let statusStart = out.lines.count
        let topic = TopicLine(d: d, graph: graph, boat: boat)
        if graph == .waves {
            out.lines.append(AnyView(BoatLine(d: d, boat: boat, compact: false, title: graph.title).minimumScaleFactor(0.8)))
        } else {
            let alerts = d.topicAlerts(graph)
            // The title only with a status word or alerts (session 13): alone it says nothing new.
            if topic.word != nil || !alerts.isEmpty {
                out.lines.append(AnyView(HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(graph.title).fontWeight(.heavy).foregroundStyle(Contrast.secondary)
                    if let w = topic.word { Text(w.text).fontWeight(.heavy).foregroundStyle(w.color).accentable() }
                }.font(.caption.weight(.semibold))))
            }
            // "next 24 h 46–50°F" or "peak G 35 kt 17:00", wrapping if needed (no "fog": the graph shows it).
            if topic.word == nil || graph == .weather, alerts.isEmpty, let detail = topic.detail {
                // Small: "24 h 46–50°F", so it fits on page 2 at every text size (user, session 13).
                let text = small && detail.hasPrefix("next 24 h") ? String(detail.dropFirst("next ".count)) : detail
                out.lines.append(AnyView(Text(text).font(.caption).foregroundStyle(Contrast.secondary).lineLimit(2)))
            }
        }
        out.status = statusStart..<out.lines.count
        let alerts = d.topicAlerts(graph)
        let first = out.lines.count
        for a in alerts {
            out.lines.append(AnyView(HStack(alignment: .firstTextBaseline, spacing: 3) {
                SeverityBadge(a.severity, red: a.red)
                // Alert names wrap rather than being cut off.
                Text(a.label).fontWeight(.semibold).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if let st = a.start {
                    Text(Calendar.current.isDate(st, inSameDayAs: d.date) ? Fmt.time(st) : Fmt.weekday(st)).foregroundStyle(Contrast.secondary)
                }
            }.font(.caption)))
        }
        out.alerts = first..<out.lines.count
        out.more = (0..<max(0, alerts.count - 1)).map { k in
            AnyView(Text("+\(k + 1) more").font(.caption.weight(.semibold)).foregroundStyle(Contrast.secondary))
        }
        return out
    }

    /// The values that aren't on page 1. Small: page 1 has the first value (HT, WSPD, Air), and these are
    /// the rest of what the 100% widget shows. Medium: page 1 has its whole row, so only the key's others.
    @MainActor private static func valueLines(_ d: Display, graph: SeaGraph, small: Bool) -> [AnyView] {
        let stats = MediumStats(d: d, graph: graph).items.map(\.view)
        let ratio = d.seaState.ratio != nil
        switch (graph, small) {
        case (.waves, true): return Array(stats.dropFirst().prefix(ratio ? 2 : 1))   // DPD, Ratio
        case (.waves, false): return Array(stats.dropFirst(ratio ? 3 : 2))         // Sea
        case (.wind, true): return [stats[1]]                                  // GST
        case (.wind, false): return [stats[2]]                                 // WDIR with degrees
        case (.weather, true):                                                 // Sea, Feels
            return [stats[0]] + (d.feelsLikeNow != nil ? [stats[2]] : [])
        case (.weather, false):                                                // PRES, rain
            return Array(stats.dropFirst(d.feelsLikeNow != nil ? 3 : 2))
        }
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
        let z = SeaZoom.lines(d, graph: graph, size: size, boat: boat)
        let lines = z.lines + z.more
        // Every possible page number, so the layout can show the right "k/N" once it knows N.
        let buttons = (2...SeaZoom.maxPages).flatMap { n in (0..<n).map { (page: $0, count: n) } }
        TextPagesLayout(page: max(0, pager.page), lineCount: z.lines.count, alerts: z.alerts, moreCount: z.more.count, optional: z.optional,
                        status: z.status,
                        buttons: buttons.map { ($0.page, $0.count) }, spacing: size == .small ? 1 : 4) {
            graphPage
            // One ForEach with unique IDs (duplicate IDs among siblings crash): lines, "+N more", page numbers.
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
            Group {
            if size == .small {
                // Small (session 13): the first value and the top alert's symbol, sized for the widest value
                // ("HT 25 ft", "Air 105 °F"); the unit goes before the symbol does, then the label (the value
                // keeps its graph line's color).
                ViewThatFits(in: .horizontal) {
                    smallRow(units: true)
                    smallRow(units: false)
                    smallRow(units: true, label: false)
                }
            } else {
                // Medium: as many values as fit, then the top alert's symbol, which always stays (session 13).
                ViewThatFits(in: .horizontal) {
                    ForEach(Array(stride(from: firstRow.count, through: 1, by: -1)), id: \.self) { c in
                        HStack(spacing: 5) { ForEach(0..<c, id: \.self) { firstRow[$0] }; topSymbol }.fixedSize()
                    }
                    topSymbol
                }
            }
            }
            .lineLimit(1)
            .padding(.trailing, TextPagesLayout.pagerReserve)
            .frame(minHeight: 28, alignment: .leading)
        }
    }

    /// The small widget's page-1 row: the first value, sized for its widest possible value, then the
    /// symbol of the topic's top alert.
    private func smallRow(units: Bool, label showLabel: Bool = true) -> some View {
        let w = d.waves, m = d.wind
        let (label, value, widest, unit, color): (String, String, String, String, Color) = switch graph {
        case .waves: ("HT", Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), "25", "ft", SeaColor.wvht)
        case .wind: ("WSPD", Fmt.num(m?.windSpeedKnots?.value), "99", "kt", SeaColor.wspd)
        case .weather: ("Air", Fmt.num((m?.airTempF ?? w?.airTempF)?.value), "105", "°F", SeaColor.atmp)
        }
        return HStack(spacing: 5) {
            ZStack(alignment: .leading) {
                Stat(label: showLabel ? label : "", value: widest, unit: units ? unit : "", emphasize: true, color: color).hidden()
                Stat(label: showLabel ? label : "", value: value, unit: units ? unit : "", emphasize: true, color: color,
                     valueColor: showLabel ? nil : color)
            }
            topSymbol
        }
        .fixedSize()
    }

    /// The symbol of the topic's top alert, if any.
    @ViewBuilder private var topSymbol: some View {
        if let a = d.topicAlerts(graph).first { SeverityBadge(a.severity, red: a.red).font(.caption) }
    }

    /// Page 1's row: as many of the main values as fit.
    private var firstRow: [AnyView] {
        let w = d.waves, m = d.wind
        switch graph {
        case .waves:
            var out = [AnyView(Stat(label: "HT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)),
                       AnyView(Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd))]
            if d.seaState.ratio != nil { out.append(AnyView(RatioStat(d: d))) }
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
/// The alerts stay together: as many as fit where they start, then "+N more" (session 13).
/// Subviews: the graph page, the lines, the "+k more" lines (k = 1…), then a page-number button for
/// every (page, count) pair; the ones not needed are placed out of sight.
struct TextPagesLayout: Layout {
    let page: Int
    let lineCount: Int
    var alerts: Range<Int> = 0..<0
    var moreCount = 0
    var optional: Set<Int> = []
    var status: Range<Int> = 0..<0
    let buttons: [(Int, Int)]
    static let pagerReserve: CGFloat = 48
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    /// The subview indices (into lines + more) on each text page. `height` leaves out the page number's row;
    /// a page's last line may still use that row when it's short enough to sit beside the number (`side`).
    private func pages(_ views: LayoutSubviews, width: CGFloat, height: CGFloat, full: CGFloat, side: CGFloat) -> [[Int]] {
        func h(_ i: Int) -> CGFloat { views[views.startIndex + i].sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        func narrow(_ i: Int) -> Bool { views[views.startIndex + i].sizeThatFits(.unspecified).width <= side }
        /// Room for a line that ends at `bottom`: the full height when the line can sit beside the number.
        func fits(_ bottom: CGFloat, last i: Int) -> Bool { bottom <= height || (bottom <= full && narrow(i)) }
        var out: [[Int]] = [], cur: [Int] = [], y: CGFloat = 0
        var closed = false   // a line beside the page number ends the page
        func newPage() { out.append(cur); cur = []; y = 0; closed = false }
        var i = 0
        while i < lineCount {
            if i == alerts.lowerBound, !alerts.isEmpty {
                let n = alerts.count
                let more = { (k: Int) in lineCount + (n - k) - 1 }
                // The most alerts that fit in what's left of this page, with "+N more" for the rest.
                func fitsAlerts(_ k: Int, from top: CGFloat) -> Bool {
                    var bottom = top
                    for j in 0..<k {
                        bottom += h(alerts.lowerBound + j)
                        if j < k - 1 || k < n { guard bottom <= height else { return false } }
                        bottom += spacing
                    }
                    if k < n { bottom += h(more(k)); return fits(bottom, last: more(k)) }
                    return fits(bottom - spacing, last: alerts.upperBound - 1)
                }
                var k = closed ? 0 : (1...n).reversed().first { fitsAlerts($0, from: y) } ?? 0
                if k == 0, !cur.isEmpty { newPage(); k = (1...n).reversed().first { fitsAlerts($0, from: 0) } ?? 1 }
                k = max(k, 1)
                for j in 0..<k { cur.append(alerts.lowerBound + j); y += h(alerts.lowerBound + j) + spacing }
                if k < n { cur.append(more(k)); y += h(more(k)) + spacing }
                if y - spacing > height { closed = true }
                i = alerts.upperBound
                continue
            }
            // The status line starts a new page unless it and the first alert (with "+N more") fit here.
            if i == status.lowerBound, !status.isEmpty, !cur.isEmpty {
                // Every line but the last must end above the page number's row.
                var block = Array(status)
                if !alerts.isEmpty { block.append(alerts.lowerBound) }
                if alerts.count > 1 { block.append(lineCount) }
                var bottom = y, ok = !closed
                for (n, j) in block.enumerated() where ok {
                    bottom += h(j)
                    ok = n == block.count - 1 ? fits(bottom, last: j) : bottom <= height
                    bottom += spacing
                }
                if !ok { newPage() }
            }
            // An optional line (the key) only on the first text page.
            if optional.contains(i), !out.isEmpty { i += 1; continue }
            let lh = h(i)
            if !cur.isEmpty, closed || !fits(y + lh, last: i) {
                if optional.contains(i) { i += 1; continue }
                newPage()
            }
            cur.append(i)
            y += lh + spacing
            if y - spacing > height { closed = true }
            i += 1
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 1 + lineCount + moreCount + buttons.count else { return }
        let graph = subviews[0]
        let lines = subviews[1..<(1 + lineCount + moreCount)]
        let pagers = subviews[(1 + lineCount + moreCount)..<subviews.count]
        let pagerSize = pagers.first?.sizeThatFits(.unspecified) ?? CGSize(width: 40, height: 24)
        // Lines may end right where the page number's row starts (half a point allowed for rounding).
        let textPages = pages(lines, width: bounds.width, height: bounds.height - pagerSize.height + 0.5,
                              full: bounds.height, side: bounds.width - pagerSize.width - 8)
        let count = min(SeaZoom.maxPages, 1 + textPages.count)
        let current = page % count
        let away = CGPoint(x: bounds.maxX + 10_000, y: bounds.maxY + 10_000)

        if current == 0 {
            graph.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        } else {
            graph.place(at: away, proposal: .zero)
        }
        let shown = current == 0 ? [] : textPages[current - 1]
        var y = bounds.minY
        for (i, line) in lines.enumerated() where !shown.contains(i) { line.place(at: away, proposal: .zero) }
        for i in shown {
            let line = lines[lines.startIndex + i]
            let h = line.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil)).height
            line.place(at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: bounds.width, height: h))
            y += h + spacing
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
