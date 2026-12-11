import Charts
import SwiftUI
import TideKit

// MARK: - Small

public struct SmallTideView: View {
    /// Replaces the system's 16 pt widget margins (see `SeaWidgetEntryView`).
    public static let margin: CGFloat = 11

    let d: Display
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, pager: WidgetPager = .first) {
        self.d = d
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [BeachPage.main(d.warnings.count)] : WidgetPlan.beach(warnings: d.warnings.count, size: .small, type: typeSize)
        Group {
            if pages.count == 1 && !pager.isDisabled {
                // One page: tide times on the left, waves and wind on the right (the user's layout).
                // At 100% text it shrinks to fit (iPhone SE); above 100% the wind drops, then it pages.
                // No warnings: the medium widget's tide graph below the text, where it fits at full size (session 7).
                // The graph is drawn once, in the version on screen (`ChartSlot`; session 12, as the Sea widgets
                // in session 10): building it in every version risked the widget's memory limit.
                FirstFitting {
                    // With time labels where they fit, else without (iPhone and iPad mini sizes).
                    if d.warnings.isEmpty { oneColumn(wind: true, chart: true) }
                    if d.warnings.isEmpty { oneColumn(wind: true, chart: true, times: false) }
                    FitOrShrink(shrink: typeSize <= .large) {
                        oneColumn(wind: true)
                    } fallback: {
                    ViewThatFits {
                        oneColumn(wind: false)
                        BeachPageView(d: d, size: .small, pages: [.main(d.warnings.count), .seas], pager: pager) { k in pagedMain(k, count: 2) }
                    }
                    }
                }
                .chartHost { tag in TideChart(d: d, compact: true, small: true, times: tag == 1) }
            } else {
                BeachPageView(d: d, size: .small, pages: pages, pager: pager) { k in
                    if pages.count == 1 { content } else { pagedMain(k, count: pages.count) }
                }
            }
        }
        .dynamicTypeSize(...WidgetSize.small.textCeiling)
        .spoken(Speech().summary(d, length: .brief))
    }

    /// Page 1 when paging: the first two warnings (wrapping, never cut off); the sea lines move to the last page.
    /// Above 100% text, page 1 puts the tide first: as many of the four tide times as fit (user, session 12).
    @ViewBuilder private func pagedMain(_ k: Int, count: Int) -> some View {
        if typeSize > .large {
            FirstFitting {
                ForEach([4, 3, 2, 1], id: \.self) { n in pagedMain(k, count: count, events: n) }
            }
        } else {
            pagedMain(k, count: count, events: 2)
        }
    }

    private func pagedMain(_ k: Int, count: Int, events n: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            top(events: n)
            if k > 0 {
                PagedWarnings(d: d, range: 0..<min(k, d.warnings.count), pager: pager, count: count, short: true, rest: typeSize > .large)
            } else {
                // No warnings: the wave line sits beside the page number.
                PagedRow(pager: pager, count: count) {
                    Label(d.wavesSummary, systemImage: "water.waves").font(.caption2.weight(.medium)).lineLimit(1)
                        .opacity(d.wavesStale ? 0.45 : 1)
                }
            }
        }
        .monospacedDigit()
    }

    private func top(events n: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }
            // The tide height never gets cut off: if both don't fit, the run-up index is left out.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                    SmallRunUp(d: d)
                }
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                }
            }
            eventColumns(Array(d.nextEvents.prefix(n)), font: .caption2)
            Spacer(minLength: 0)
        }
        .lineLimit(1)
    }

    /// The one-page layout: header, then four tide times in a column on the left and waves and wind on
    /// the right (two lines each), then the warning.
    private func oneColumn(wind: Bool, chart: Bool = false, times: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }
            // The tide height never gets cut off: if both don't fit, the run-up index is left out.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                    SmallRunUp(d: d)
                }
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                }
            }
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in CompactEventRow(e: e) }
                }
                .fixedSize()
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 1) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 2) { Image(systemName: "water.waves").frame(width: 14); Text("\(Fmt.num(d.seaState.waveHeightFeet ?? d.waves?.waveHeightFeet?.value, 1)) ft") }
                        Text(d.seaState.dominantPeriod.map { "@ \(Fmt.num($0)) s" } ?? " ").padding(.leading, 16)
                    }
                    .opacity(d.wavesStale ? 0.45 : 1)
                    if wind { windLines }
                }
                .fixedSize()
            }
            .font(.caption2.weight(.medium))
            .monospacedDigit()
            if chart {
                ChartSlot(tag: times ? 1 : 0)
                    .frame(minHeight: times ? 34 : 18, maxHeight: .infinity)
                    .padding(.top, 2)
                    .padding(.horizontal, SmallSeaView.graphBleed)
            } else {
                Spacer(minLength: 0)
            }
            ForEach(Array(d.warnings.prefix(1))) { ShortWarningRow(w: $0, bold: true) }
        }
        .lineLimit(1)
    }

    /// "≈ G 22 / 15kt NW", or "≈ 12 kt / NE" when the buoy reports no gusts.
    private var windLines: some View {
        let m = d.wind
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 2) {
                Image(systemName: "wind").frame(width: 14)
                Text(m?.gustKnots.map { "G \(Fmt.num($0.value))" } ?? "\(Fmt.num(m?.windSpeedKnots?.value)) kt")
            }
            Text(m?.gustKnots != nil ? "\(Fmt.num(m?.windSpeedKnots?.value))kt \(Fmt.compass(m?.windDirection?.value))" : Fmt.compass(m?.windDirection?.value))
                .padding(.leading, 16)
        }
        .fixedSize()
        .opacity(d.windStale ? 0.45 : 1)
    }

    private var content: some View {
        // As many warning lines as fit (up to 3); the last one shown carries the "+N" for the rest.
        ViewThatFits(in: .vertical) {
            content(warningLines: 3)
            content(warningLines: 2)
            content(warningLines: 1)
        }
    }

    private func content(warningLines: Int) -> some View {
        VStack(alignment: .leading, spacing: warningLines > 1 ? 1 : 2) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }
            // The tide height never gets cut off: if both don't fit, the run-up index is left out.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                    SmallRunUp(d: d)
                }
                HStack(spacing: 4) {
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                    Spacer(minLength: 0)
                }
            }
            .minimumScaleFactor(0.8)
            // Next 4 events: 1–2 in the left column, 3–4 in the right, at the standard size. If they
            // don't fit, the widget pages instead (see body).
            eventColumns(Array(d.nextEvents.prefix(4)), font: .caption2).fixedSize(horizontal: true, vertical: false)
            let shown = Array(d.warnings.prefix(warningLines))
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, w in
                HStack(spacing: 3) {
                    SeverityBadge(w)
                    Text(w.kind.shortLabel).fontWeight(i == 0 ? .bold : .semibold)
                    if i == shown.count - 1, d.warnings.count > shown.count {
                        Text("+\(d.warnings.count - shown.count)").foregroundStyle(Contrast.secondary)
                    }
                }
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Image(systemName: "water.waves").font(.caption2)
                Text(d.wavesSummary).font(.caption2.weight(.medium))
            }
            .opacity(d.wavesStale ? 0.45 : 1)
            HStack(spacing: 4) {
                Image(systemName: "wind").font(.caption2)
                Text("G\(Fmt.num(d.wind?.gustKnots?.value)) \(Fmt.num(d.wind?.windSpeedKnots?.value))kt \(Fmt.compass(d.wind?.windDirection?.value))")
                    .font(.caption2.weight(.medium))
            }
            .opacity(d.windStale ? 0.45 : 1)
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    private func eventColumns(_ events: [TideEvent], font: Font) -> some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach([0, 2], id: \.self) { start in
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(events.indices.filter { $0 >= start && $0 < start + 2 }, id: \.self) { i in
                        CompactEventRow(e: events[i], font: font)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Medium

public struct MediumTideView: View {
    let d: Display
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, pager: WidgetPager = .first) {
        self.d = d
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [BeachPage.main(d.warnings.count)] : WidgetPlan.beach(warnings: d.warnings.count, size: .medium, type: typeSize)
        Group {
            if pages.count == 1 && !pager.isDisabled {
                // One page: the tide and run-up chart, 3 tide times, Air and Sea (session 7). At 100% text
                // it shrinks to fit; above that the text layout pages instead (the 4th tide time and the
                // temperatures move to page 2).
                // The chart is drawn once, in the version on screen (`ChartSlot`, session 12).
                FitOrShrink(shrink: typeSize <= .large) {
                    if typeSize <= .large { chartLayout(warningLines: 1) } else { layout(compact: false, warningLines: 1) }
                } fallback: {
                    BeachPageView(d: d, size: .medium, pages: [.main(d.warnings.count), .extras], pager: pager) { k in
                        if typeSize > .large { tideFirst(warningLines: max(k, 1), pages: 2) } else { layout(compact: true, warningLines: max(k, 1), pages: 2) }
                    }
                }
                .chartHost { TideChart(d: d, compact: true) }
            } else {
                BeachPageView(d: d, size: .medium, pages: pages, pager: pager) { k in
                    if pages.count == 1 {
                        content
                    } else if typeSize <= .large {
                        FitOrShrink(shrink: true) { chartLayout(warningLines: k, pages: pages.count) } fallback: { layout(compact: true, warningLines: k, pages: pages.count) }
                            .chartHost { TideChart(d: d, compact: true) }
                    } else {
                        tideFirst(warningLines: k, pages: pages.count)
                    }
                }
            }
        }
        .dynamicTypeSize(...WidgetSize.medium.textCeiling)
        .spoken(Speech().summary(d, length: .brief))
    }

    private var content: some View {
        // Medium widgets range from 292×141 pt (iPhone SE/mini) to 364×170 pt. Use the full
        // layout when it fits, with as many warning lines as fit (up to 3); otherwise drop the
        // 4th tide event and the temperature row, preferring warning lines.
        ViewThatFits(in: .vertical) {
            chartLayout(warningLines: 1)
            layout(compact: false, warningLines: 3)
            layout(compact: false, warningLines: 2)
            // A second warning matters more than the 4th tide event and the temperatures.
            layout(compact: true, warningLines: 3)
            layout(compact: true, warningLines: 2)
            layout(compact: false, warningLines: 1)
            layout(compact: true, warningLines: 1)
        }
        .chartHost { TideChart(d: d, compact: true) }
    }

    /// The tide and run-up chart on the left; the tide now, the next 4 tide times (user, session 7) and the run-up
    /// index on the right; warnings with Air and Sea along the bottom (user-approved, session 7).
    private func chartLayout(warningLines: Int, pages: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // The tide now sits beside the name, as on the large widget, to leave room for four tide times.
            HStack(spacing: 6) {
                Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    TrendLabel(d: d, font: .subheadline, showWord: true).fixedSize()
                    TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                }
                .layoutPriority(1)
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: 8) {
                ChartSlot()
                    .frame(minWidth: 120, maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in
                        EventRow(e: e, now: d.date)
                    }
                    RunUpLine(d: d)
                }
                .frame(width: 128, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
            if pages > 1 {
                PagedWarnings(d: d, range: 0..<min(warningLines, d.warnings.count), pager: pager, count: pages, shortTitles: true, rest: typeSize > .large)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    BottomSlot(d: d, maxWarningLines: warningLines)
                    Spacer(minLength: 0)
                    HStack(spacing: 6) {
                        Stat(label: "Air", value: Fmt.num(d.wind?.airTempF?.value ?? d.waves?.airTempF?.value), unit: "°")
                        Stat(label: "Sea", value: Fmt.num(d.waves?.waterTempF?.value ?? d.wind?.waterTempF?.value), unit: "°")
                    }
                    .fixedSize()
                }
            }
        }
    }

    /// Above 100% text, page 1: the tide now and as many of the four tide times as fit, then the warning
    /// and "+N more"; waves and wind are on page 2 (user, session 12).
    private func tideFirst(warningLines: Int, pages: Int) -> some View {
        FirstFitting {
            ForEach([4, 3, 2, 1], id: \.self) { n in
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                        ViewThatFits(in: .horizontal) {
                            TrendLabel(d: d, font: .subheadline, showWord: true).fixedSize()
                            TrendLabel(d: d, font: .subheadline, showWord: false).fixedSize()
                        }
                        .layoutPriority(1)
                        Spacer(minLength: 0)
                    }
                    ForEach(Array(d.nextEvents.prefix(n).enumerated()), id: \.offset) { _, e in EventRow(e: e, now: d.date) }
                    Spacer(minLength: 0)
                    PagedWarnings(d: d, range: 0..<min(warningLines, d.warnings.count), pager: pager, count: pages, shortTitles: true, rest: true)
                }
            }
        }
    }

    private func layout(compact: Bool, warningLines: Int, pages: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    TrendLabel(d: d, font: .subheadline)
                    // Paged: 2 tide times here, the later 2 (with Air and Sea) on the last page.
                    ForEach(Array(d.nextEvents.prefix(pages > 1 ? 2 : compact ? 3 : 4).enumerated()), id: \.offset) { _, e in
                        EventRow(e: e, now: d.date)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 1) {
                    BuoySourceLabel(station: d.waveStation, time: d.waveTime, now: d.date)
                    Group {
                        HStack(spacing: 6) {
                            Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? d.waves?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true)
                            Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true)
                        }
                        HStack(spacing: 6) {
                            // Same coloring as the small widget's "r" and the large widget's DPD÷WVHT.
                            Text("Ratio \(d.ratioText)")
                                .font(.caption.weight(d.seaState.isRough ? .bold : .medium))
                                .foregroundStyle(d.seaState.isRough ? .red : .secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Stat(label: "APD", value: Fmt.num(d.waves?.averagePeriod?.value, 1), unit: "s")
                        }
                    }
                    .opacity(d.wavesStale ? 0.45 : 1)
                    HStack(spacing: 6) {
                        Stat(label: "GST", value: Fmt.num(d.wind?.gustKnots?.value), unit: "kt", emphasize: true)
                        Stat(label: "WSPD", value: Fmt.num(d.wind?.windSpeedKnots?.value), unit: "kt \(Fmt.compass(d.wind?.windDirection?.value))")
                    }
                    .opacity(d.windStale ? 0.45 : 1)
                    if !compact {
                        HStack(spacing: 6) {
                            Stat(label: "Air", value: Fmt.num(d.wind?.airTempF?.value ?? d.waves?.airTempF?.value), unit: "°")
                            Stat(label: "Sea", value: Fmt.num(d.waves?.waterTempF?.value ?? d.wind?.waterTempF?.value), unit: "°")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            if pages > 1 {
                PagedWarnings(d: d, range: 0..<min(warningLines, d.warnings.count), pager: pager, count: pages, shortTitles: true, rest: typeSize > .large)
            } else {
                BottomSlot(d: d, maxWarningLines: warningLines)
            }
        }
    }
}

// MARK: - Large

public struct LargeTideView: View {
    let d: Display
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, pager: WidgetPager = .first) {
        self.d = d
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [BeachPage.main(d.warnings.count)] : WidgetPlan.beach(warnings: d.warnings.count, size: .large, type: typeSize)
        Group {
            if pages.count == 1 && !pager.isDisabled {
                // Up to 110% text everything fits on one page; at 120–135% tide and warnings go on
                // page 1 and the buoy readings on page 2 (user: "one or two pages", session 6).
                if typeSize <= .xLarge {
                    // One page if the chart keeps a readable height (always on iPhone); the shorter
                    // iPad mini widget goes to two pages instead of crushing the chart.
                    FirstFitting {
                        content(d.warnings.count, pages: 1)
                        BeachPageView(d: d, size: .large, pages: [.main(d.warnings.count), .buoys], pager: pager) { k in
                            fitted(k, pages: 2)
                        }
                    }
                } else {
                    BeachPageView(d: d, size: .large, pages: [.main(d.warnings.count), .buoys], pager: pager) { k in
                        fitted(k, pages: 2)
                    }
                }
            } else if pages.contains(.buoys) {
                BeachPageView(d: d, size: .large, pages: pages, pager: pager) { k in fitted(k, pages: pages.count) }
            } else {
                BeachPageView(d: d, size: .large, pages: pages, pager: pager) { k in content(k, pages: pages.count) }
            }
        }
        .dynamicTypeSize(...WidgetSize.large.textCeiling)
            .spoken(Speech().summary(d, length: .brief), chart: TideChartDescriptor(d: d))
    }

    /// Page 1 above 100%: the graph and as many warnings as fit beside it, with "+N more" for the rest
    /// (user's rule, session 12). A crushed graph counts as not fitting.
    private func fitted(_ k: Int, pages: Int) -> some View {
        FirstFitting {
            ForEach(Array(stride(from: max(min(k, d.warnings.count), 1), through: 1, by: -1)), id: \.self) { n in
                content(n, pages: pages, buoys: false, rest: true)
            }
        }
    }

    private func content(_ k: Int, pages: Int, buoys: Bool = true, rest: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                // The tide height is never cut off; above 120% "falling" is left out so the name fits.
                TrendLabel(d: d, font: .subheadline, showWord: typeSize < .xxLarge).fixedSize()
                    .layoutPriority(1)
                Spacer(minLength: 0)
            }

            // A minimum height: a page that would crush the chart counts as not fitting. Above 100% the graph
            // keeps more of its height and fewer warnings are listed, the rest as "+N more" (session 12).
            TideChart(d: d)
                .frame(minHeight: rest ? 110 : 60, maxHeight: .infinity)

            // Four tide times across, or two to a row on one line each ("L 17:22 2.8 ft").
            ViewThatFits(in: .horizontal) {
                EventGrid(events: Array(d.nextEvents.prefix(4)), perRow: 4)
                EventGrid(events: Array(d.nextEvents.prefix(4)), perRow: 2, inline: true)
                EventGrid(events: Array(d.nextEvents.prefix(4)), perRow: 2)
            }

            Divider()
            if buoys {
                BuoyPanel(d: d)
                Divider()
            }
            if pages > 1 {
                PagedWarnings(d: d, range: 0..<min(k, d.warnings.count), pager: pager, count: pages, rest: rest)
            } else {
                BottomSlot(d: d, maxWarningLines: 3)
            }
        }
    }
}

// MARK: - Extra large (iPad and Mac; also the Apple TV Top Shelf card)

public struct ExtraLargeTideView: View {
    let d: Display
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, pager: WidgetPager = .first) {
        self.d = d
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [BeachPage.main(d.warnings.count)] : WidgetPlan.beach(warnings: d.warnings.count, size: .extraLarge, type: typeSize)
        Group {
            if pages.count == 1 && !pager.isDisabled && typeSize > .xLarge {
                // 120–135% text: tide and warnings on page 1, buoy readings on page 2.
                BeachPageView(d: d, size: .extraLarge, pages: [.main(d.warnings.count), .buoys], pager: pager) { k in
                    fitted(k, pages: 2)
                }
            } else if pages.contains(.buoys) {
                BeachPageView(d: d, size: .extraLarge, pages: pages, pager: pager) { k in fitted(k, pages: pages.count) }
            } else {
                BeachPageView(d: d, size: .extraLarge, pages: pages, pager: pager) { k in content(k, pages: pages.count) }
            }
        }
        .dynamicTypeSize(...WidgetSize.extraLarge.textCeiling)
            .spoken(Speech().summary(d, length: .brief), chart: TideChartDescriptor(d: d))
            // Warning and bar details as bright as their titles (user, December 10, 2026).
            .environment(\.brightWarningDetail, true)
    }

    /// Page 1 above 110%: the graph and as many warnings as fit beside it, with "+N more" (session 12).
    private func fitted(_ k: Int, pages: Int) -> some View {
        FirstFitting {
            ForEach(Array(stride(from: max(min(k, d.warnings.count), 1), through: 1, by: -1)), id: \.self) { n in
                content(n, pages: pages, buoys: false, rest: true)
            }
        }
    }

    private func content(_ k: Int, pages: Int, buoys: Bool = true, rest: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(d.stationName).font(.headline).lineLimit(1)
                    // The tide height is never cut off; above 110% "falling" is left out.
                    TrendLabel(d: d, font: .subheadline, showWord: typeSize < .xLarge).fixedSize()
                        .layoutPriority(1)
                    Spacer(minLength: 0)
                }
                TideChart(d: d)
                    .frame(maxHeight: .infinity)
                HStack(spacing: 8) {
                    ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(e.kind == .high ? "H" : "L") \(Fmt.time(e.time))")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
                            Text("\(Fmt.feet(e.height)) ft").font(.caption2).foregroundStyle(e.height < 0 ? .orange : .primary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)

            Divider()

            if pages > 1 {
                VStack(alignment: .leading, spacing: 5) {
                    if buoys {
                        BuoyPanel(d: d, spelled: true, lineColors: true)
                        Divider()
                    }
                    Spacer(minLength: 0)
                    PagedWarnings(d: d, range: 0..<min(k, d.warnings.count), pager: pager, count: pages, rest: rest)
                }
                .frame(maxWidth: .infinity)
            } else {
                // As many warning lines as fit, up to 6.
                ViewThatFits(in: .vertical) {
                    ForEach([6, 5, 4, 3, 2, 1], id: \.self) { n in
                        VStack(alignment: .leading, spacing: 5) {
                            BuoyPanel(d: d, spelled: true, lineColors: true)
                            Divider()
                            BottomSlot(d: d, maxWarningLines: n)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// The large widget's next tide times: H/L and time above the height.
struct EventGrid: View {
    let events: [TideEvent]
    let perRow: Int
    /// Time and height on one line.
    var inline = false

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 3) {
            ForEach(Array(stride(from: 0, to: events.count, by: perRow)), id: \.self) { start in
                GridRow {
                    ForEach(Array(events[start..<min(start + perRow, events.count)].enumerated()), id: \.offset) { _, e in
                        let layout = inline ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 5)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                        layout {
                            Text("\(e.kind == .high ? "H" : "L") \(Fmt.time(e.time))")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
                            Text("\(Fmt.feet(e.height)) ft").font(.caption2).foregroundStyle(e.height < 0 ? .orange : .primary)
                        }
                        .fixedSize()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// Buoy readings two to a row, for the large widget's second page at larger text.
struct BuoyPanelTwoColumn: View {
    let d: Display
    /// Leaves out MWD, VIS and dew point, for short widgets (iPad mini).
    var compact = false

    var body: some View {
        let w = d.waves, m = d.wind
        let p = m?.pressureHPa ?? w?.pressureHPa, t = m?.pressureTendency ?? w?.pressureTendency
        VStack(alignment: .leading, spacing: 3) {
            BuoySourceLabel(station: d.waveStation, time: nil, now: d.date)
            if let ws = d.windStation, ws.id != d.waveStation?.id { BuoySourceLabel(station: ws, time: nil, now: d.date) }
            Text("r\(d.ratioText)")
                .font(.caption.weight(d.seaState.isRough ? .bold : .regular))
                .foregroundStyle(d.seaState.isRough ? .red : .secondary)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 2) {
                GridRow {
                    Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true)
                    Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true)
                }
                .opacity(d.wavesStale ? 0.45 : 1)
                GridRow {
                    Stat(label: "APD", value: Fmt.num(w?.averagePeriod?.value, 1), unit: "s")
                    if !compact { Stat(label: "MWD", value: Fmt.compass(w?.meanWaveDirection?.value).isEmpty ? "—" : Fmt.compass(w?.meanWaveDirection?.value)) }
                }
                .opacity(d.wavesStale ? 0.45 : 1)
                if w?.swellHeightFeet != nil {
                    Stat(label: "Swell", value: "\(Fmt.num(w?.swellHeightFeet?.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s", unit: w?.swellDirection ?? "")
                        .gridCellColumns(2)
                }
                if w?.windWaveHeightFeet != nil {
                    Stat(label: "Wind waves", value: "\(Fmt.num(w?.windWaveHeightFeet?.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s", unit: w?.windWaveDirection ?? "")
                        .gridCellColumns(2)
                }
                GridRow {
                    Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true)
                    Stat(label: "WSPD", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt")
                }
                .opacity(d.windStale ? 0.45 : 1)
                GridRow {
                    Stat(label: "WDIR", value: Fmt.compass(m?.windDirection?.value).isEmpty ? "—" : Fmt.compass(m?.windDirection?.value))
                    if compact {
                        Stat(label: "PRES", value: Fmt.num(p?.value), unit: t.map { ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? "")
                    } else {
                        Stat(label: "VIS", value: Fmt.num(m?.visibilityNM?.value, 1))
                    }
                }
                .opacity(d.windStale ? 0.45 : 1)
                if !compact {
                    Stat(label: "PRES", value: Fmt.num(p?.value), unit: t.map { ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? "")
                        .gridCellColumns(2)
                }
                GridRow {
                    Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F")
                    Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°F")
                }
                if !compact { Stat(label: "Dew", value: Fmt.num((m?.dewPointF ?? w?.dewPointF)?.value), unit: "°F") }
            }
        }
    }
}

struct BuoyPanel: View {
    let d: Display
    /// Extra-large widgets and TV cards: NDBC's full names, two to a row (session 12).
    var spelled = false
    /// Extra-large layouts, Beach and Sea (December 10, 2026, user's request): labels as bright as the values, and each value
    /// in the color of its graph line; values with no line of their own stay white.
    var lineColors = false

    var body: some View {
        if spelled { spelledOut } else { short }
    }

    /// "Wave Height 6.2 ft", "Dominant Wave Period 9 s"…: the names the app's Buoy readings use (`BuoyFields`).
    private var spelledOut: some View {
        let w = d.waves, m = d.wind
        let p = m?.pressureHPa ?? w?.pressureHPa, t = m?.pressureTendency ?? w?.pressureTendency
        let dir: (Double?) -> String = { Fmt.compass($0).isEmpty ? "—" : Fmt.compass($0) }
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                BuoySourceLabel(station: d.waveStation, time: nil, now: d.date)
                if let ws = d.windStation, ws.id != d.waveStation?.id {
                    BuoySourceLabel(station: ws, time: nil, now: d.date)
                }
                Spacer(minLength: 0)
                Stat(label: "Ratio", value: d.ratioText, valueColor: d.seaState.isRough ? .red : nil, brightLabel: lineColors)
            }
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 1) {
                GridRow {
                    Stat(label: "Wave Height", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, valueColor: lineColors ? SeaColor.Value.wvht : nil, brightLabel: lineColors)
                    Stat(label: "Dominant Wave Period", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, valueColor: lineColors ? SeaColor.Value.dpd : nil, brightLabel: lineColors)
                }
                .opacity(d.wavesStale ? 0.45 : 1)
                GridRow {
                    Stat(label: "Average Wave Period", value: Fmt.num(w?.averagePeriod?.value, 1), unit: "s", valueColor: lineColors ? SeaColor.Value.apd : nil, brightLabel: lineColors)
                    Stat(label: "Mean Wave Direction", value: dir(w?.meanWaveDirection?.value), brightLabel: lineColors)
                }
                .opacity(d.wavesStale ? 0.45 : 1)
                if w?.swellHeightFeet != nil || w?.windWaveHeightFeet != nil {
                    GridRow {
                        Stat(label: "Swell", value: "\(Fmt.num(w?.swellHeightFeet?.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s", unit: w?.swellDirection ?? "", brightLabel: lineColors)
                        Stat(label: "Wind Waves", value: "\(Fmt.num(w?.windWaveHeightFeet?.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s", unit: w?.windWaveDirection ?? "", brightLabel: lineColors)
                    }
                    .opacity(d.wavesStale ? 0.45 : 1)
                }
                GridRow {
                    Stat(label: "Wind Gust", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, valueColor: lineColors ? SeaColor.Value.gst : nil, brightLabel: lineColors)
                    Stat(label: "Wind Speed", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", valueColor: lineColors ? SeaColor.Value.wspd : nil, brightLabel: lineColors)
                }
                .opacity(d.windStale ? 0.45 : 1)
                GridRow {
                    Stat(label: "Wind Direction", value: dir(m?.windDirection?.value), brightLabel: lineColors)
                    Stat(label: "Visibility", value: Fmt.num(m?.visibilityNM?.value, 1), unit: m?.visibilityNM == nil ? "" : "nmi", brightLabel: lineColors)
                }
                .opacity(d.windStale ? 0.45 : 1)
                GridRow {
                    Stat(label: "Air Temperature", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", valueColor: lineColors ? SeaColor.Value.atmp : nil, brightLabel: lineColors)
                    Stat(label: "Sea Temperature", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°F", valueColor: lineColors ? SeaColor.Value.wtmp : nil, brightLabel: lineColors)
                }
                // The widest pair, outside the columns so it only needs the whole width.
                HStack(spacing: 10) {
                    Stat(label: "Sea Level Pressure", value: Fmt.num(p?.value), unit: "hPa" + (t.map { " " + ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? ""), brightLabel: lineColors)
                    Stat(label: "Dew Point", value: Fmt.num((m?.dewPointF ?? w?.dewPointF)?.value), unit: "°F", brightLabel: lineColors)
                }
                .gridCellColumns(2)
            }
        }
    }

    private var short: some View {
        let w = d.waves, m = d.wind
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                // Buoy IDs and the ratio only (session 8: no age or steepness, so the row fits).
                BuoySourceLabel(station: d.waveStation, time: nil, now: d.date)
                if let ws = d.windStation, ws.id != d.waveStation?.id {
                    BuoySourceLabel(station: ws, time: nil, now: d.date)
                }
                Spacer(minLength: 0)
                Text("r\(d.ratioText)")
                    .font(.caption2.weight(d.seaState.isRough ? .bold : .regular))
                    .foregroundStyle(d.seaState.isRough ? .red : .secondary)
            }
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 1) {
                GridRow {
                    Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true)
                    Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true)
                    Stat(label: "APD", value: Fmt.num(w?.averagePeriod?.value, 1), unit: "s")
                    Stat(label: "MWD", value: Fmt.compass(w?.meanWaveDirection?.value).isEmpty ? "—" : Fmt.compass(w?.meanWaveDirection?.value))
                }
                .opacity(d.wavesStale ? 0.45 : 1)
                if w?.swellHeightFeet != nil || w?.windWaveHeightFeet != nil {
                    GridRow {
                        Stat(label: "Swell", value: "\(Fmt.num(w?.swellHeightFeet?.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s", unit: w?.swellDirection ?? "")
                            .gridCellColumns(2)
                        Stat(label: "Wind waves", value: "\(Fmt.num(w?.windWaveHeightFeet?.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s", unit: w?.windWaveDirection ?? "")
                            .gridCellColumns(2)
                    }
                    .opacity(d.wavesStale ? 0.45 : 1)
                }
                GridRow {
                    Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true)
                    Stat(label: "WSPD", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt")
                    Stat(label: "WDIR", value: Fmt.compass(m?.windDirection?.value).isEmpty ? "—" : Fmt.compass(m?.windDirection?.value))
                    Stat(label: "VIS", value: Fmt.num(m?.visibilityNM?.value, 1))
                }
                .opacity(d.windStale ? 0.45 : 1)
                GridRow {
                    let p = m?.pressureHPa ?? w?.pressureHPa
                    let t = m?.pressureTendency ?? w?.pressureTendency
                    // Drop the 3-hour tendency when the column is too narrow (e.g. iPad mini).
                    ViewThatFits(in: .horizontal) {
                        Stat(label: "PRES", value: Fmt.num(p?.value), unit: t.map { ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? "")
                        Stat(label: "PRES", value: Fmt.num(p?.value))
                    }
                    Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F")
                    Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°F")
                    Stat(label: "Dew", value: Fmt.num((m?.dewPointF ?? w?.dewPointF)?.value), unit: "°F")
                }
            }
        }
    }
}

/// The small Beach widget's run-up index beside the tide height: "RU 21↑" (user's wording, session 8).
struct SmallRunUp: View {
    let d: Display

    var body: some View {
        if let r = d.runUp, let last = r.latest {
            Text("RU \(Fmt.num(last.value))\(r.isRising ? "↑" : "")")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Contrast.runUp)
                .monospacedDigit()
                .opacity(d.wavesStale ? 0.45 : 1)
                .fixedSize()
        }
    }
}

// MARK: - Chart

struct TideChart: View {
    let d: Display
    /// Medium widget: fewer labels and no run-up caption (the text column beside it has the number).
    var compact = false
    /// Small widget (session 8): the plot spans the full width, with its scale numbers drawn inside it.
    var small = false
    /// Time labels along the bottom (the small widget leaves them out when it's short of room).
    var times = true

    /// 24 hours behind "now" and 24 ahead, so the run-up index (measured only) has a day of history
    /// (user-approved, session 7; was 6 h back and 30 h ahead).
    static let past: TimeInterval = 24 * 3600
    static let future: TimeInterval = 24 * 3600

    var body: some View {
        let from = d.date - Self.past, to = d.date + Self.future
        // Every third point (18 minutes) of the 6-minute curve (session 13): the curve is a smooth cosine,
        // so it looks the same, and 480 points drawn twice (area and line) made the widgets slow to draw
        // and to save (iOS CPU and disk-write reports). The app uses the same (user, session 13: full detail
        // would add an estimated 0.2–0.5 s on the slowest supported devices, with no visible difference).
        let all = (d.curve?.points ?? []).filter { $0.time >= from && $0.time <= to }
        let pts = all.indices.filter { $0 % 3 == 0 || $0 == all.count - 1 }.map { all[$0] }
        let events = d.nextEvents.filter { $0.time <= to }
        let minY = min(-2.5, (all.map(\.height).min() ?? 0) - 0.5)
        let maxY = (all.map(\.height).max() ?? 8) + 1
        let run = d.runUp
        let runPts = (run?.points ?? []).filter { $0.time >= from }
        let runFc = (run?.forecast ?? []).filter { $0.time <= to }
        // The index's own scale on the right, 0 to a round number above its highest value.
        let rMax = max(60, (((runPts + runFc).map(\.value).max() ?? 0) * 1.15 / 20).rounded(.up) * 20)
        let toY: (Double) -> Double = { minY + $0 / rMax * (maxY - minY) }
        let rTicks = stride(from: 20.0, to: rMax + 0.1, by: rMax > 100 ? 50 : 20).map { $0 }

        Chart {
            ForEach(pts, id: \.time) { p in
                AreaMark(x: .value("Time", p.time), yStart: .value("Base", minY), yEnd: .value("Height", p.height))
                    .foregroundStyle(.linearGradient(colors: [Contrast.teal.opacity(0.5), .blue.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Time", p.time), y: .value("Height", p.height), series: .value("Series", "tide"))
                    .foregroundStyle(Contrast.teal)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            RuleMark(y: .value("Minus tide", MinusTideFinder.defaultThreshold))
                .foregroundStyle(.orange.opacity(0.8))
                .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                // Labeled, so the line doesn't rely on its orange color.
                .annotation(position: .top, alignment: .trailing, spacing: 1) {
                    // Small widget: no room beside the scale numbers; the line is dashed.
                    if !small { Text("−2 ft").font(.caption2.weight(.semibold)).foregroundStyle(.orange) }
                }
            RuleMark(x: .value("Now", d.date))
                .foregroundStyle(Color.gray.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 0.75))
            if let h = d.height {
                PointMark(x: .value("Now", d.date), y: .value("Height", h))
                    .foregroundStyle(.primary)
                    .symbolSize(30)
            }
            ForEach(events, id: \.time) { e in
                // ▲ highs, ▼ lows: shape as well as color.
                PointMark(x: .value("Time", e.time), y: .value("Height", e.height))
                    .symbol {
                        Image(systemName: e.kind == .high ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
                    }
            }
            // The sneaker-wave run-up index, measured only: it stops at "now" with a ◆.
            ForEach(runPts, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Run-up", toY(p.value)), series: .value("Series", "run-up"))
                    .foregroundStyle(Contrast.runUp)
                    .lineStyle(StrokeStyle(lineWidth: 1.6))
            }
            // Its forecast (WaveWatch III swell, or the NWS waves), dashed like every other forecast.
            ForEach(runFc, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Run-up", toY(p.value)), series: .value("Series", "run-up forecast"))
                    .foregroundStyle(Contrast.runUp)
                    .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [3, 2]))
            }
            if let last = runPts.last {
                PointMark(x: .value("Time", last.time), y: .value("Run-up", toY(last.value)))
                    .symbol {
                        Image(systemName: "diamond.fill").font(.system(size: compact ? 6 : 8, weight: .bold)).foregroundStyle(Contrast.runUp)
                    }
                    .annotation(position: .trailing, alignment: .center, spacing: 3) {
                        if !compact {
                            Text("Run-up \(Fmt.num(last.value))\(run?.isRising == true ? "↑" : "")")
                                .font(.caption2.weight(.bold)).foregroundStyle(Contrast.runUp)
                                .padding(.horizontal, 2)
                                .background(.background.opacity(0.8), in: RoundedRectangle(cornerRadius: 3))
                        }
                    }
            }
        }
        .chartYScale(domain: minY...maxY)
        .chartXScale(domain: from...to)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: compact ? 12 : 6)) { _ in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                if times { AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .narrow))) }
            }
        }
        .chartYAxis {
            if small {
                AxisMarks(position: .leading, values: SeaChart.ticks(minY, maxY)) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                }
            } else {
            AxisMarks(position: .leading, values: .automatic(desiredCount: compact ? 3 : 4)) { v in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                AxisValueLabel {
                    // "ft" on the tide scale tells it apart from the run-up scale without color.
                    if let y = v.as(Double.self) { Text(compact ? Fmt.num(y) : "\(Fmt.num(y)) ft").foregroundStyle(Contrast.teal) }
                }
            }
            if !runPts.isEmpty {
                AxisMarks(position: .trailing, values: rTicks.map(toY)) { v in
                    AxisValueLabel {
                        if let y = v.as(Double.self) {
                            Text(Fmt.num((y - minY) / (maxY - minY) * rMax)).foregroundStyle(Contrast.runUp)
                        }
                    }
                }
            }
            }
        }
        .chartOverlay { proxy in
            if small {
                GeometryReader { geo in
                    if let pf = proxy.plotFrame {
                        let plot = geo[pf]
                        ForEach(SeaChart.ticks(minY, maxY), id: \.self) { v in
                            if let y = proxy.position(forY: v) {
                                InsetTick(text: Fmt.num(v), color: Contrast.teal, trailing: false)
                                    .position(x: plot.minX + 20, y: plot.minY + min(max(y, 6), plot.height - 6))
                            }
                        }
                        if !runPts.isEmpty {
                            ForEach(SeaChart.ticks(0, rMax), id: \.self) { v in
                                if let y = proxy.position(forY: toY(v)) {
                                    InsetTick(text: Fmt.num(v), color: Contrast.runUp, trailing: true)
                                        .position(x: plot.maxX - 20, y: plot.minY + min(max(y, 6), plot.height - 6))
                                }
                            }
                        }
                    }
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if d.tideIsInterpolated, !small {
                // Clear of the run-up scale's labels on the right.
                Text("interpolated from hi/lo").font(.system(size: compact ? 8 : 10)).foregroundStyle(Contrast.secondary)
                    .padding(.trailing, runPts.isEmpty ? 0 : 24)
            }
        }
        .overlay(alignment: .bottomLeading) {
            // Bottom left, above the time labels: the top has the "interpolated" note and the high tides.
            if !compact, let run, !runPts.isEmpty {
                Text("◆ run-up (\(run.source == .swell ? "swell" : "whole sea"), exp.)")
                    .font(.caption2.weight(.semibold)).foregroundStyle(Contrast.runUp)
                    .padding(.horizontal, 3)
                    .background(.background.opacity(0.75), in: RoundedRectangle(cornerRadius: 3))
                    // Clear of the "−2 ft" scale label and the time labels. On Apple TV text is about 2.15× larger,
                    // and the widget's offsets left the label over the first times (December 10, 2026).
                    #if os(tvOS)
                    .padding(.leading, 64).padding(.bottom, 44)
                    #else
                    .padding(.leading, 30).padding(.bottom, 20)
                    #endif
            }
        }
    }
}

// MARK: - Sample data for previews

public extension StationSnapshot {
    static func preview(now: Date = .now, rough: Bool = true, warnings: Bool = true) -> StationSnapshot {
        let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.625, longitude: -124.045, isReference: true)
        var s = StationSnapshot(station: st)
        // From a day back: the Beach graph shows 24 hours before "now".
        let base = now - 2 * 3600 - 4 * 6.2 * 3600
        let highs: [Double] = [6.8, 9.2, 7.2], lows: [Double] = [2.8, -0.5, 3.1]
        var ev: [TideEvent] = []
        for i in 0..<16 {
            let isHigh = i % 2 == 0
            let h = isHigh ? highs[(i / 2) % 3] : lows[(i / 2) % 3]
            ev.append(TideEvent(time: base + Double(i) * 6.2 * 3600, height: h, kind: isHigh ? .high : .low))
        }
        let curve = TideCurve(events: ev)
        s.tide = .init(fetchedAt: now, events: ev, curve: curve,
                       minusTides: [MinusTideOpportunity(lowTime: now + 40 * 86400, lowHeight: -2.3, belowStart: now + 40 * 86400 - 2400, belowEnd: now + 40 * 86400 + 2400, daylightStart: now + 40 * 86400 - 1200, daylightEnd: now + 40 * 86400 + 2400)],
                       minusTideSearchEnd: now + 92 * 86400)
        let t = now - 38 * 60
        let obs = BuoyObservations(stationID: "46050", latest: [
            "WVHT": .init(value: rough ? 1.9 : 0.9, time: t), "DPD": .init(value: rough ? 9 : 12, time: t), "APD": .init(value: 6.8, time: t),
            "MWD": .init(value: 295, time: t), "WDIR": .init(value: 310, time: t), "WSPD": .init(value: 7.7, time: t), "GST": .init(value: 11.3, time: t),
            "PRES": .init(value: 1014.2, time: t), "PTDY": .init(value: -1.3, time: t), "ATMP": .init(value: 16, time: t), "WTMP": .init(value: 13.3, time: t),
            "DEWP": .init(value: 11, time: t), "SwH": .init(value: 1.5, time: t), "SwP": .init(value: 12.9, time: t), "WWH": .init(value: 1.0, time: t), "WWP": .init(value: 6.7, time: t),
        ], latestText: ["SwD": .init(value: "W", time: t), "WWD": .init(value: "SW", time: t), "STEEPNESS": .init(value: "AVERAGE", time: t)],
           wavePair: .init(heightMeters: rough ? 1.9 : 0.9, dominantPeriod: rough ? 9 : 12, time: t))
        let buoy = BuoyStation(id: "46050", name: "Stonewall Bank", latitude: 44.679, longitude: -124.535, type: "buoy")
        s.buoy = .init(fetchedAt: now, waveStation: buoy, waveDistanceNM: 21, windStation: buoy, windDistanceNM: 21, waves: obs, wind: obs)
        s.warnings = .init(fetchedAt: now, items: warnings ? [
            BeachWarning(id: "1", kind: .sneakerWave, title: "Sneaker waves (Beach Hazards Statement)", start: now - 3600, end: now + 30 * 3600),
            BeachWarning(id: "4", kind: .highWind, title: "High Wind Warning", start: now - 600, end: now + 9 * 3600),
            BeachWarning(id: "5", kind: .coastalFloodAdvisory, title: "Coastal Flood Advisory", start: now - 600, end: now + 20 * 3600),
            BeachWarning(id: "2", kind: .gale, title: "Gale Warning", start: now + 5 * 3600, end: now + 23 * 3600),
            BeachWarning(id: "3", kind: .bar, title: "Yaquina Bay bar", detail: "Restricted – ALL recreational", start: now - 1800),
        ] : [], bar: nil)
        return s
    }
}
