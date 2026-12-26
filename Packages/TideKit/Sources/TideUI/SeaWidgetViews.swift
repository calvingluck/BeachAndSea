import Charts
import SwiftUI
import TideKit

/// What a small or medium Sea widget graphs (chosen in Edit Widget). Large sizes show all three.
// SeaGraph (waves, wind, weather) lives in TideKit, shared with the spoken summaries.

/// Line colors, shared by the graphs and the colored labels that replace a legend.
public enum SeaColor {
    static let wvht = Contrast.teal, dpd = Color.indigo, apd = Color.purple.opacity(0.7)
    static let wspd = Color.cyan, gst = Color.orange, wspd10 = Color.blue.opacity(0.6), wspd20 = Color.mint.opacity(0.7)
    static let wtmp = Color.blue, atmp = Color.orange, pres = Color.gray
    static let feel = Contrast.feelsLike, rain = Contrast.rain, ratio = Contrast.ratio, runUp = Contrast.runUp

    /// Values in the extra-large Sea panel, in their graph line's color (December 10, 2026): the same hue,
    /// darker on light backgrounds so the numbers stay readable (about 4.5:1 or more).
    public enum Value {
        public static let wvht = Contrast.teal
        public static let dpd = Contrast.adaptive(light: 0x4B48C8, dark: 0x7D7AFF)
        public static let apd = Contrast.adaptive(light: 0x8E3CC0, dark: 0xBF5AF2)
        public static let wspd = Contrast.adaptive(light: 0x00708F, dark: 0x64D2FF)
        public static let gst = Contrast.adaptive(light: 0xA85400, dark: 0xFF9F0A)
        public static let atmp = gst
        public static let wtmp = Contrast.adaptive(light: 0x0056C7, dark: 0x409CFF)
    }
}

/// Graph window: measured history to the left of "now", NWS forecast to the right.
let seaPast: TimeInterval = 24 * 3600
let seaFuture: TimeInterval = 24 * 3600

// MARK: - Small

public struct SmallSeaView: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, graph: SeaGraph, boat: Boat?, pager: WidgetPager = .first) {
        self.d = d
        self.graph = graph
        self.boat = boat
        self.pager = pager
    }

    public var body: some View {
        Group {
            if typeSize > .large && !pager.isDisabled {
                // Above 100% text: page 1 is the graph with one row of values; the rest of the text follows.
                SeaZoomedView(d: d, graph: graph, size: .small, boat: boat, pager: pager)
            } else {
                FitOrShrink(shrink: true) { content } fallback: { content }
                    // No ratio lane on the small widgets: too crowded (user, session 12).
                    .chartHost { SeaChart(d: d, graph: graph, axes: true, inset: true) }
            }
        }
        .dynamicTypeSize(...WidgetSize.small.textCeiling)
        .spoken(Speech().graph(graph, d, boat: boat), chart: SeaChartDescriptor(d: d, graph: graph, boat: boat))
    }

    private var content: some View {
        // Weather: "Feels" goes to the bottom right (when the line has no alerts) if it doesn't fit on top.
        // FirstFitting measures at the widget's real size: the value line is fixed-width, so a line too
        // wide for the widget makes the first layout fail.
        FirstFitting {
            layout(feelsOnTop: true)
            if graph == .weather { layout(feelsOnTop: false) }
        }
    }

    /// How far the small graphs reach past the text margins: to 4 pt from the widget's edges.
    static let graphBleed: CGFloat = 4 - SmallTideView.margin

    /// The graph as large as possible (the medium widget's graph, with axes), one line of values above it
    /// and the topic's line below (user's layout, session 7).
    private func layout(feelsOnTop: Bool) -> some View {
        let topic = TopicLine(d: d, graph: graph, boat: boat, compact: true)
        return VStack(alignment: .leading, spacing: 2) {
            // The title rows as before session 7's rework (user's request, session 8).
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState, compact: true) }
            }
            SmallHeadline(d: d, graph: graph, feels: feelsOnTop)
            // The graph runs to 4 pt from the widget's edges (session 8).
            ChartSlot()
                .frame(maxHeight: .infinity)
                .padding(.horizontal, SmallSeaView.graphBleed)
            HStack(spacing: 4) {
                if graph == .waves { BoatLine(d: d, boat: boat, compact: true, title: graph.title) } else { topic }
                Spacer(minLength: 0)
                if graph == .weather, !feelsOnTop, topic.quiet, let f = d.feelsLikeNow {
                    Stat(label: "Feels", value: Fmt.num(f.value), unit: "°F", color: Contrast.feelsLikeText).fixedSize()
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// The small Sea widgets' value line: Waves "HT 5.2 ft DPD 12 s r1.44" ("DPD" becomes "P", then the
/// units go, if it doesn't fit), Wind as before, Weather "Air 50 °F Sea 57 °F Feels 54 °F" (user's layout, sessions 7–8).
struct SmallHeadline: View {
    let d: Display
    let graph: SeaGraph
    let feels: Bool

    var body: some View {
        switch graph {
        case .waves:
            // "DPD" becomes "P", then the units go (user's choices, session 8). Each option is as wide as its
            // widest possible values (HT 25 ft, DPD 25 s, r8.88), so it doesn't switch as readings change.
            // The ratio replaced the run-up index (session 12).
            ViewThatFits(in: .horizontal) {
                wavesSized(period: "DPD")
                wavesSized(period: "P")
                wavesSized(period: "P", units: false)
            }
            .opacity(d.wavesStale ? 0.45 : 1)
        case .wind:
            // No direction on the small widget (session 8).
            HStack(spacing: 5) {
                Stat(label: "WSPD", value: Fmt.num(d.wind?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)
                Stat(label: "GST", value: Fmt.num(d.wind?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)
            }
            .fixedSize()
            .opacity(d.windStale ? 0.45 : 1)
        case .weather:
            let w = d.waves, m = d.wind
            HStack(spacing: 5) {
                Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.atmp)
                Stat(label: "Sea", value: Fmt.num(d.seaTempF?.value), unit: "°F", emphasize: true, color: SeaColor.wtmp)
                if feels, let f = d.feelsLikeNow { Stat(label: "Feels", value: Fmt.num(f.value), unit: "°F", color: Contrast.feelsLikeText) }
            }
            .fixedSize()
        }
    }

    private func wavesSized(period: String, units: Bool = true) -> some View {
        ZStack(alignment: .leading) {
            waves(period: period, units: units, widest: true).hidden()
            waves(period: period, units: units, widest: false)
        }
        .fixedSize()
    }

    private func waves(period: String, units: Bool, widest: Bool) -> some View {
        // Whole feet from 10 ft ("HT 25 ft"), tenths below (user's choice, session 8).
        let ht = d.seaState.waveHeightFeet ?? d.waves?.waveHeightFeet?.value
        return HStack(spacing: 5) {
            Stat(label: "HT", value: widest ? "25" : Fmt.num(ht, (ht ?? 0) >= 9.95 ? 0 : 1), unit: units ? "ft" : "", emphasize: true, color: SeaColor.wvht)
            Stat(label: period, value: widest ? "25" : Fmt.num(d.seaState.dominantPeriod), unit: units ? "s" : "", emphasize: true, color: SeaColor.dpd)
            if widest || d.seaState.ratio != nil { RatioStat(d: d, label: "r", widest: widest) }
        }
        .fixedSize()
    }
}

/// DPD ÷ WVHT in the Sea Waves widgets (session 12): "r1.44" or "Ratio 1.44", the label in the ratio
/// lane's yellow, the value red when rough. Two decimals below 10, whole numbers from 10.
struct RatioStat: View {
    let d: Display
    var label = "Ratio"
    var widest = false

    static func text(_ r: Double?) -> String { Fmt.num(r, (r ?? 0) >= 9.995 ? 0 : 2) }

    var body: some View {
        Stat(label: label, value: widest ? "8.88" : Self.text(d.seaState.ratio), emphasize: true, color: SeaColor.ratio,
             valueColor: !widest && d.seaState.isRough ? .red : nil)
            .opacity(d.wavesStale ? 0.45 : 1)
    }
}

// MARK: - Medium

public struct MediumSeaView: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, graph: SeaGraph, boat: Boat?, pager: WidgetPager = .first) {
        self.d = d
        self.graph = graph
        self.boat = boat
        self.pager = pager
    }

    public var body: some View {
        Group {
            if typeSize > .large && !pager.isDisabled {
                SeaZoomedView(d: d, graph: graph, size: .medium, boat: boat, pager: pager)
            } else {
                content
            }
        }
        .dynamicTypeSize(...WidgetSize.medium.textCeiling)
        .spoken(Speech().graph(graph, d, boat: boat), chart: SeaChartDescriptor(d: d, graph: graph, boat: boat))
    }

    /// The title row as before session 7's rework (place name, buoy, ROUGH); then the graph, as wide and
    /// tall as possible, with the key beside it on the right, only as wide as its widest possible values;
    /// then the topic line (user's layout, session 8). When the key doesn't fit, "┄ forecast" goes first,
    /// then the less important values; alerts use two lines only where they fit; then it all shrinks.
    private var content: some View {
        let n = MediumStats(d: d, graph: graph).items.count
        return FirstFitting {
            layout(values: n, key: true, twoLines: true)
            layout(values: n, key: true, twoLines: false)
            // No alerts: the key may run down beside the bottom line, to keep "┄ forecast".
            if d.topicAlerts(graph).isEmpty { tallKey(values: n) }
            ForEach(Array(stride(from: n, through: 1, by: -1)), id: \.self) { c in
                layout(values: c, key: false, twoLines: false)
            }
            FitOrShrink(shrink: true) {
                layout(values: 1, key: false, twoLines: false)
            } fallback: {
                layout(values: 1, key: false, twoLines: false)
            }
        }
        // No ratio lane on the medium widgets: too crowded (user, session 12).
        .chartHost { SeaChart(d: d, graph: graph, axes: true) }
    }

    private var title: some View {
        HStack(spacing: 6) {
            Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
            SeaSourceLabel(d: d, graph: graph)
            Spacer(minLength: 0)
            if graph == .waves { RoughBadge(sea: d.seaState) }
        }
    }

    /// The key from below the title to the bottom; the graph and the topic line share the left column.
    private func tallKey(values: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            title
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    ChartSlot()
                        .frame(minWidth: 120, maxWidth: .infinity, minHeight: 58, maxHeight: .infinity)
                    TopicLine(d: d, graph: graph, boat: boat)
                        .fixedSize(horizontal: false, vertical: true)
                }
                MediumStats(d: d, graph: graph, count: values, showKey: true).keyColumn
            }
            .frame(maxHeight: .infinity)
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    private func layout(values: Int, key: Bool, twoLines: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            title
            HStack(alignment: .top, spacing: 6) {
                ChartSlot()
                    .frame(minWidth: 120, maxWidth: .infinity, minHeight: 58, maxHeight: .infinity)
                MediumStats(d: d, graph: graph, count: values, showKey: key).keyColumn
            }
            .frame(maxHeight: .infinity)
            TopicLine(d: d, graph: graph, boat: boat, twoLines: twoLines)
                .fixedSize(horizontal: false, vertical: true)
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

// MARK: - Large

public struct LargeSeaView: View {
    let d: Display
    let boat: Boat?
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, boat: Boat?, pager: WidgetPager = .first) {
        self.d = d
        self.boat = boat
        self.pager = pager
    }

    public var body: some View {
        SeaPageView(d: d, size: .large, pages: pager.isDisabled ? [.normal] : WidgetPlan.sea(graph: nil, size: .large, type: typeSize), boat: boat, pager: pager) { content }
            .dynamicTypeSize(...WidgetSize.large.textCeiling)
            .spoken(Speech().seaWidget(d, boat: boat), chart: SeaChartDescriptor(d: d, graph: .waves, boat: boat))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                SeaSourceLabel(d: d, graph: .waves)
                Spacer(minLength: 0)
                RoughBadge(sea: d.seaState)
            }
            ForEach(SeaGraph.allCases, id: \.self) { g in
                VStack(alignment: .leading, spacing: 1) {
                    SeaHeadline(d: d, graph: g, compact: false)
                    // No ratio and run-up lanes here: with three graphs and the boat they leave the wind and
                    // weather graphs unreadable on a phone (they're on the large Sea Waves and the iPad widgets).
                    SeaChart(d: d, graph: g, axes: true)
                        .frame(maxHeight: .infinity)
                }
            }
            SeaKey()
            Divider()
            BoatBlock(d: d, boat: boat, detailed: false)
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

// MARK: - Extra large (iPad and Mac; also the Apple TV Top Shelf card)

public struct ExtraLargeSeaView: View {
    let d: Display
    let boat: Boat?
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, boat: Boat?, pager: WidgetPager = .first) {
        self.d = d
        self.boat = boat
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [SeaPage.normal] : WidgetPlan.sea(graph: nil, size: .extraLarge, type: typeSize)
        Group {
            if pages.first == .graphs {
                // 110%: the graphs and readings, then the boat check and key. 120%–135%: the graphs, the
                // readings, then the boat check and key, each at full width (session 12).
                switch pages[pager.page % pages.count] {
                case .graphs: pages.count == 2 ? AnyView(graphsPage(count: pages.count)) : AnyView(graphsOnly(count: pages.count))
                case .readings: AnyView(readingsPage(count: pages.count))
                default: AnyView(boatPage(count: pages.count))
                }
            } else {
                SeaPageView(d: d, size: .extraLarge, pages: pages, boat: boat, pager: pager) { content }
            }
        }
            .dynamicTypeSize(...WidgetSize.extraLarge.textCeiling)
            .spoken(Speech().seaWidget(d, boat: boat), chart: SeaChartDescriptor(d: d, graph: .waves, boat: boat))
    }

    /// The key goes under the boat when it fits there, else under the graphs. Each graph is drawn once,
    /// in the version on screen (`ChartSlot`, tagged by graph).
    private var content: some View {
        FirstFitting {
            layout(keyRight: true)
            layout(keyRight: false)
        }
        .chartHost { tag in SeaChart(d: d, graph: SeaGraph.allCases[tag], axes: true).lineLimit(1) }
    }

    private func graphsPage(count: Int) -> some View {
        layout(keyRight: false, boatShown: false, keyShown: false, count: count)
            .chartHost { tag in SeaChart(d: d, graph: SeaGraph.allCases[tag], axes: true).dynamicTypeSize(...DynamicTypeSize.xLarge).lineLimit(1) }
    }

    private func titleRow(count: Int) -> some View {
        HStack(spacing: 6) {
            Text(d.stationName).font(.headline).lineLimit(1)
            Spacer(minLength: 0)
            RoughBadge(sea: d.seaState)
            pager.button(pager.page % count, count)
        }
    }

    /// The three graphs across the whole widget.
    private func graphsOnly(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            titleRow(count: count)
            // Side by side, so each graph gets the full height (stacked, they were too short at 135%).
            HStack(alignment: .top, spacing: 10) {
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(g.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(Contrast.secondary)
                        SeaNameKey(graph: g, stacked: true)
                        ChartSlot(tag: SeaGraph.allCases.firstIndex(of: g) ?? 0).frame(minHeight: 30, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .lineLimit(1)
        .chartHost { tag in SeaChart(d: d, graph: SeaGraph.allCases[tag], axes: true).dynamicTypeSize(...DynamicTypeSize.xLarge).lineLimit(1) }
    }

    /// The readings panel across the whole widget.
    private func readingsPage(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            titleRow(count: count)
            BuoyPanel(d: d, spelled: true, lineColors: true)
            Spacer(minLength: 0)
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    /// The boat check alone, wrapping at full size.
    private func boatPage(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                Spacer(minLength: 0)
                RoughBadge(sea: d.seaState)
            }
            BoatBlock(d: d, boat: boat, detailed: true, wraps: true)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                SeaKey(short: true)
                Spacer(minLength: 0)
                pager.button(pager.page % count, count)
            }
        }
        .monospacedDigit()
    }

    private func layout(keyRight: Bool, boatShown: Bool = true, keyShown: Bool = true, count: Int? = nil) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(d.stationName).font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    RoughBadge(sea: d.seaState)
                    if let count { pager.button(pager.page % count, count) }
                }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    VStack(alignment: .leading, spacing: 1) {
                        // Full names as a key; the values are in the panel on the right (user, session 12).
                        SeaNameKey(graph: g)
                        ChartSlot(tag: SeaGraph.allCases.firstIndex(of: g) ?? 0)
                            .frame(minHeight: 30, maxHeight: .infinity)
                            .layoutPriority(g == .waves ? 1 : 0)
                    }
                }
                if keyShown && !keyRight { SeaKey(short: true) }
            }
            .frame(maxWidth: .infinity)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                BuoyPanel(d: d, spelled: true, lineColors: true)
                if boatShown {
                    Divider()
                    BoatBlock(d: d, boat: boat, detailed: true)
                }
                Spacer(minLength: 0)
                // The rest of the graph key, in the room under the boat (session 12).
                if keyShown && keyRight { SeaKey(short: true) }
            }
            .frame(maxWidth: .infinity)
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

// MARK: - Pieces

/// The line patterns used on the graphs, for the large sizes (where there's room to explain them).
struct SeaKey: View {
    /// The extra-large widget: the headings name the main lines, so this names the rest in full,
    /// wrapping rather than shrinking (session 12).
    var short = false

    var body: some View {
        if short {
            WrapLayout(spacing: 8, lineSpacing: 0) {
                ForEach(["▬ measured", "┄ forecast", "⋯ Average Wave Period", "⋯ Wind Speed at 10 m, 20 m", "▼ Feels Like", "⋯ Sea Level Pressure"], id: \.self) {
                    Text($0).lineLimit(1)
                }
            }
            .font(.caption2)
            // As bright as the panel's labels (user, December 10, 2026: easier to read).
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
        } else {
            long
        }
    }

    private var long: some View {
        Text("▬ measured  ┄ forecast  ○ DPD, air  ▲ gust  ⋯ APD, 10/20 m, pressure")
            .font(.caption2)
            .foregroundStyle(Contrast.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityHidden(true)
    }
}

struct SeaSourceLabel: View {
    let d: Display
    let graph: SeaGraph
    var wraps = false

    var body: some View {
        switch graph {
        case .waves: BuoySourceLabel(station: d.waveStation, time: d.waveTime, now: d.date, wraps: wraps)
        case .wind: BuoySourceLabel(station: d.windStation, time: d.windTime, now: d.date, wraps: wraps)
        case .weather:
            let obs = d.wind?.airTempF != nil ? (d.windStation, d.wind?.airTempF?.time) : (d.waveStation, d.waves?.airTempF?.time)
            BuoySourceLabel(station: obs.0, time: obs.1, now: d.date, wraps: wraps)
        }
    }
}

/// The current values in one line above a graph.
/// The extra-large widget's graph heading: the two main lines' full names in their colors, with their
/// markers, and no values (they're in the buoy panel beside it): "WAVES ▬ Wave Height ○ Dominant Wave Period".
/// The dotted lines are named in the key at the bottom (`SeaKey(short:)`). Session 12.
struct SeaNameKey: View {
    let graph: SeaGraph
    /// One name per line, without the graph's title (the side-by-side graphs page, session 12).
    var stacked = false

    private var names: [(String, String, Color)] {
        switch graph {
        case .waves: [("▬", "Wave Height", SeaColor.wvht), ("○", "Dominant Wave Period", SeaColor.dpd)]
        case .wind: [("▬", "Wind Speed", SeaColor.wspd), ("▲", "Wind Gust", SeaColor.gst)]
        case .weather: [("▬", "Sea Temperature", SeaColor.wtmp), ("○", "Air Temperature", SeaColor.atmp)]
        }
    }

    private func row(title: Bool) -> some View {
        HStack(spacing: 8) {
            if title { Text(graph.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(Contrast.secondary) }
            ForEach(names, id: \.1) { n in
                Text("\(n.0) \(n.1)").font(.caption2.weight(.semibold)).foregroundStyle(n.2)
            }
        }
        .fixedSize()
    }

    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(names, id: \.1) { n in
                    Text("\(n.0) \(n.1)").font(.caption2.weight(.semibold)).foregroundStyle(n.2).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            line
        }
    }

    private var line: some View {
        // The graph's name goes first if the line doesn't fit; the names never shrink or get cut.
        ViewThatFits(in: .horizontal) {
            row(title: true)
            row(title: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Lays its children out left to right, starting a new line when the next one doesn't fit.
struct WrapLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    private func rows(_ width: CGFloat, _ subviews: Subviews) -> [[(Int, CGSize)]] {
        var rows: [[(Int, CGSize)]] = [[]]
        var x: CGFloat = 0
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].isEmpty, x + spacing + size.width > width {
                rows.append([])
                x = 0
            }
            x += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append((i, size))
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let r = rows(width, subviews)
        let height = r.map { $0.map(\.1.height).max() ?? 0 }.reduce(0, +) + lineSpacing * CGFloat(max(r.count - 1, 0))
        let used = r.map { row in row.map(\.1.width).reduce(0, +) + spacing * CGFloat(max(row.count - 1, 0)) }.max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(bounds.width, subviews) {
            var x = bounds.minX
            let h = row.map(\.1.height).max() ?? 0
            for (i, size) in row {
                subviews[i].place(at: CGPoint(x: x, y: y + h / 2), anchor: .leading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += h + lineSpacing
        }
    }
}

struct SeaHeadline: View {
    let d: Display
    let graph: SeaGraph
    let compact: Bool
    /// Large Weather: shows "Feels" or not, at its full width (the widget decides where Feels goes).
    var feels: Bool? = nil

    var body: some View {
        if let feels {
            line(feels: feels).fixedSize(horizontal: true, vertical: false).opacity(stale ? 0.45 : 1)
        } else {
            // "Feels" is the first to go when the line is too long (it's also in the graph and the stats).
            ViewThatFits(in: .horizontal) {
                line(feels: true)
                line(feels: false)
            }
            .opacity(stale ? 0.45 : 1)
        }
    }

    private func line(feels: Bool) -> some View {
        let w = d.waves, m = d.wind
        return HStack(spacing: compact ? 5 : 8) {
            if !compact { Text(graph.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(Contrast.secondary) }
            switch graph {
            case .waves:
                Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)
                Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", color: SeaColor.dpd)
                if !compact, let apd = w?.averagePeriod { Stat(label: "APD", value: Fmt.num(apd.value, 1), unit: "s", color: SeaColor.apd) }
            case .wind:
                Stat(label: Fmt.compass(m?.windDirection?.value).isEmpty ? "WSPD" : Fmt.compass(m?.windDirection?.value),
                     value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)
                Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)
                if !compact {
                    if m?.windSpeed10mKnots != nil { Stat(label: "10m", value: Fmt.num(m?.windSpeed10mKnots?.value), unit: "kt", color: SeaColor.wspd10) }
                    if m?.windSpeed20mKnots != nil { Stat(label: "20m", value: Fmt.num(m?.windSpeed20mKnots?.value), unit: "kt", color: SeaColor.wspd20) }
                }
            case .weather:
                // The small widget shows air temperature only.
                if !compact { Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°", emphasize: true, color: SeaColor.wtmp) }
                Stat(label: compact ? "Air temp" : "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: compact ? "°F" : "°", emphasize: true, color: SeaColor.atmp)
                if !compact, feels, let f = d.feelsLikeNow { Stat(label: "Feels", value: Fmt.num(f.value), unit: "°", color: Contrast.feelsLikeText) }
                if !compact { PressureStat(d: d, color: SeaColor.pres).fixedSize() }
            }
            Spacer(minLength: 0)
        }
    }

    private var stale: Bool { graph == .waves ? d.wavesStale : graph == .wind ? d.windStale : false }
}

struct PressureStat: View {
    let d: Display
    var color: Color? = nil
    var body: some View {
        let p = d.wind?.pressureHPa ?? d.waves?.pressureHPa
        let t = d.wind?.pressureTendency ?? d.waves?.pressureTendency
        Stat(label: "PRES", value: Fmt.num(p?.value), unit: t.map { ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? "", color: color)
    }
}

/// Medium widget's values, two to a row (user-approved, session 6). When they don't all fit, the least
/// important go first; the rest keep their order.
struct SeaStats: View {
    let d: Display
    let graph: SeaGraph
    /// How many values to show (most important first).
    var count = Int.max
    var showKey = true

    struct Item {
        let view: AnyView
        /// 0 = most important.
        let rank: Int
        /// Takes a whole row (long values).
        var wide = false
    }

    var items: [Item] {
        let w = d.waves, m = d.wind
        let sea = d.seaTempF
        let seaStat = Item(view: AnyView(Stat(label: "Sea", value: Fmt.num(sea?.value), unit: "°F" + (sea.flatMap { SeaTempRisk(seaF: $0.value) }.map { " \($0.note)" } ?? ""),
                                              emphasize: graph == .weather, color: graph == .weather ? SeaColor.wtmp : nil)), rank: 1, wide: true)
        switch graph {
        case .waves:
            var out = [
                Item(view: AnyView(Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)), rank: 0),
                Item(view: AnyView(Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd)), rank: 0),
            ]
            if let apd = w?.averagePeriod { out.append(Item(view: AnyView(Stat(label: "APD", value: Fmt.num(apd.value, 1), unit: "s", color: SeaColor.apd)), rank: 2)) }
            // The ratio (session 7); the run-up index left the Sea widgets in session 12.
            if d.seaState.ratio != nil {
                out.append(Item(view: AnyView(Text("Ratio \(d.ratioText)").font(.caption.weight(d.seaState.isRough ? .bold : .medium))
                    .foregroundStyle(d.seaState.isRough ? .red : .secondary).lineLimit(1).minimumScaleFactor(0.75)), rank: 1))
            }
            if w?.swellHeightFeet != nil {
                out.append(Item(view: AnyView(Stat(label: "Swell", value: "\(Fmt.num(w?.swellHeightFeet?.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s", unit: w?.swellDirection ?? "")), rank: 3))
            }
            if w?.windWaveHeightFeet != nil {
                out.append(Item(view: AnyView(Stat(label: "Wind wv", value: "\(Fmt.num(w?.windWaveHeightFeet?.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s",
                                                   unit: (w?.steepness).map { $0 == "N/A" ? "" : $0.replacingOccurrences(of: "_", with: " ").lowercased() } ?? "")), rank: 4, wide: true))
            }
            if sea != nil { out.append(seaStat) }
            return out
        case .wind:
            return [
                Item(view: AnyView(Stat(label: "WSPD", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)), rank: 0),
                Item(view: AnyView(Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)), rank: 0),
                Item(view: AnyView(Stat(label: "WDIR", value: Fmt.compass(m?.windDirection?.value).isEmpty ? "—" : Fmt.compass(m?.windDirection?.value),
                                        unit: m?.windDirection.map { "\(Int($0.value))°T" } ?? "")), rank: 1, wide: true),
                Item(view: AnyView(Stat(label: "10M", value: Fmt.num(m?.windSpeed10mKnots?.value), unit: "kt", color: SeaColor.wspd10)), rank: 2),
                Item(view: AnyView(Stat(label: "20M", value: Fmt.num(m?.windSpeed20mKnots?.value), unit: "kt", color: SeaColor.wspd20)), rank: 2),
            ]
        case .weather:
            var out = [
                seaStat,
                Item(view: AnyView(Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.atmp)), rank: 0),
            ]
            if let f = d.feelsLikeNow { out.append(Item(view: AnyView(Stat(label: "Feels", value: Fmt.num(f.value), unit: "°F", color: Contrast.feelsLikeText)), rank: 2)) }
            out += [
                Item(view: AnyView(PressureStat(d: d, color: SeaColor.pres)), rank: 1),
                Item(view: AnyView(Stat(label: "Dew", value: Fmt.num((m?.dewPointF ?? w?.dewPointF)?.value), unit: "°F")), rank: 3),
            ]
            if d.rainPeak != nil || !d.fogSpans.isEmpty { out.append(Item(view: AnyView(RainFogLine(d: d)), rank: 1, wide: true)) }
            return out
        }
    }

    /// Items to show, in their display order, grouped into rows of one or two.
    private var rows: [[AnyView]] {
        let all = items
        let keep = Set(all.indices.sorted { (all[$0].rank, $0) < (all[$1].rank, $1) }.prefix(count))
        var out: [[AnyView]] = []
        var pending: AnyView?
        for i in all.indices where keep.contains(i) {
            if all[i].wide {
                if let p = pending { out.append([p]); pending = nil }
                out.append([all[i].view])
            } else if let p = pending {
                out.append([p, all[i].view]); pending = nil
            } else {
                pending = all[i].view
            }
        }
        if let p = pending { out.append([p]) }
        return out
    }

    var body: some View {
        let rows = rows
        VStack(alignment: .leading, spacing: 2) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
                ForEach(rows.indices, id: \.self) { r in
                    if rows[r].count == 1 {
                        rows[r][0].gridCellColumns(2)
                    } else {
                        GridRow { rows[r][0]; rows[r][1] }
                    }
                }
            }
            if showKey { Text("┄ forecast (NWS)").font(.caption2).foregroundStyle(Contrast.secondary) }
        }
        .fixedSize()
    }
}

/// The medium Sea widgets' values, one to a line beside the graph (user's layout, session 7):
/// Waves "WVHT / DPD / Ratio / Sea", Wind "WSPD / GST / WDIR", Weather "Sea / Air / Feels / PRES / rain",
/// then "┄ forecast". When they don't all fit, the key goes first, then the least important values.
struct MediumStats: View {
    let d: Display
    let graph: SeaGraph
    var count = Int.max
    var showKey = true

    /// Every line at its widest possible value (`keyColumn` sizes the column to fit these).
    var widest = false

    var items: [(view: AnyView, rank: Int)] {
        let w = d.waves, m = d.wind
        let sea = d.seaTempF
        let x = widest
        switch graph {
        case .waves:
            var out: [(view: AnyView, rank: Int)] = [
                (AnyView(Stat(label: "WVHT", value: x ? "99.9" : Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)), 0),
                (AnyView(Stat(label: "DPD", value: x ? "99" : Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd)), 0),
            ]
            // The ratio replaced the run-up index (session 12).
            if x || d.seaState.ratio != nil { out.append((AnyView(RatioStat(d: d, widest: x)), 1)) }
            if sea != nil { out.append((AnyView(Stat(label: "Sea", value: x ? "100" : Fmt.num(sea?.value), unit: "°F", color: SeaColor.wtmp)), 2)) }
            return out
        case .wind:
            let dir = Fmt.compass(m?.windDirection?.value)
            return [
                (AnyView(Stat(label: "WSPD", value: x ? "99" : Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)), 0),
                (AnyView(Stat(label: "GST", value: x ? "99" : Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)), 0),
                (AnyView(Stat(label: "WDIR", value: x ? "WNW" : dir.isEmpty ? "—" : dir,
                              unit: x ? "360°T" : m?.windDirection.map { "\(Int($0.value))°T" } ?? "")), 1),
            ]
        case .weather:
            var out: [(view: AnyView, rank: Int)] = [
                (AnyView(Stat(label: "Sea", value: x ? "100" : Fmt.num(sea?.value), unit: "°F", emphasize: true, color: SeaColor.wtmp)), 1),
                (AnyView(Stat(label: "Air", value: x ? "110" : Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.atmp)), 0),
            ]
            if let f = d.feelsLikeNow {
                out.append((AnyView(Stat(label: "Feels", value: x ? "120" : Fmt.num(f.value), unit: "°F", color: Contrast.feelsLikeText)), 2))
            }
            out.append((x ? AnyView(Stat(label: "PRES", value: "1050", unit: "↓9.9", color: SeaColor.pres)) : AnyView(PressureStat(d: d, color: SeaColor.pres)), 1))
            if d.rainPeak != nil { out.append((AnyView(RainFogLine(d: d, fog: false, widest: x)), 2)) }
            return out
        }
    }

    /// The key beside the graph: left-justified, and only as wide as its lines' widest possible values,
    /// so the graph gets the rest and the column doesn't shift as readings change.
    var keyColumn: some View {
        ZStack(alignment: .topLeading) {
            MediumStats(d: d, graph: graph, count: count, showKey: showKey, widest: true).hidden().accessibilityHidden(true)
            self
        }
        .fixedSize()
    }

    var body: some View {
        let all = items
        let keep = Set(all.indices.sorted { (all[$0].rank, $0) < (all[$1].rank, $1) }.prefix(count))
        VStack(alignment: .leading, spacing: 0) {
            ForEach(all.indices.filter { keep.contains($0) }, id: \.self) { all[$0].view }
            if showKey { Text("┄ forecast").font(.caption2).foregroundStyle(Contrast.secondary) }
        }
        .fixedSize()
    }
}

// MARK: - Topic line

/// The medium Sea widgets' bottom line: the graph's name, a status word only when there's a danger, then
/// that topic's alerts; with none, the topic's forecast peak (user-approved, session 6).
struct TopicLine: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    /// Alerts may continue on a second line.
    var twoLines = false
    /// Small widgets: smaller text.
    var compact = false
    /// "· fog" after the 24 h range: the large widgets only (session 13: the small and medium graphs show
    /// the fog band, so the word would say it twice).
    var fog = false

    struct Word { let text: String; let color: Color }

    /// No alerts and no status word ("Weather" alone).
    var quiet: Bool { word == nil && d.topicAlerts(graph).isEmpty }

    var word: Word? {
        switch graph {
        case .waves:
            guard let boat, let g = d.boatGuide else { return nil }
            let st = g.status(for: boat)
            return st == .ok ? nil : Word(text: st.label, color: st.color)
        case .wind:
            guard let boat, let gust = d.peakGust, let level = GustLevel(gustKnots: gust.value, boat: boat) else { return nil }
            return Word(text: level.label, color: level == .danger ? .red : .orange)
        case .weather:
            guard let h = d.peakHeatIndex, let level = HeatLevel(heatIndexF: h.value) else { return nil }
            return Word(text: level.label, color: level >= .danger ? .red : .orange)
        }
    }

    /// Shown when the topic has no alerts.
    var detail: String? {
        switch graph {
        case .waves:
            return d.boatGuide.map { "need ≥\(Fmt.num($0.minimumLengthFeet))ft" }
        case .wind:
            return d.peakGust.map { "peak G \(Fmt.num($0.value)) kt \(Fmt.time($0.time))" }
        case .weather:
            if let h = d.peakHeatIndex, HeatLevel(heatIndexF: h.value) != nil {
                return "heat index \(Fmt.num(h.value))°F \(Fmt.time(h.time))"
            }
            // "next 24 h 54–57°F · fog" (session 7; the chance of rain is with the values beside the graph).
            var parts = d.airRange.map { ["next 24 h \(Fmt.num($0.low))–\(Fmt.num($0.high))°F"] } ?? []
            if fog, !d.fogSpans.isEmpty { parts.append("fog") }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        }
    }

    private struct Option { var first: [TopicAlert]; var second: [TopicAlert] = []; var more = 0; var detail = false }

    /// Layouts to try, best first: everything on one line, then on two (if allowed), then "+N".
    private var options: [Option] {
        let alerts = d.topicAlerts(graph)
        let n = alerts.count
        guard n > 0 else { return [Option(first: [], detail: true), Option(first: [])] }
        var out = [Option(first: alerts)]
        if twoLines {
            out += stride(from: n - 1, through: 1, by: -1).map { Option(first: Array(alerts.prefix($0)), second: Array(alerts.dropFirst($0))) }
            out += stride(from: n - 1, through: 2, by: -1).map { Option(first: [alerts[0]], second: Array(alerts[1..<$0]), more: n - $0) }
        }
        out += stride(from: n - 1, through: 1, by: -1).map { Option(first: Array(alerts.prefix($0)), more: n - $0) }
        out.append(Option(first: [], more: n))
        return out
    }

    var body: some View {
        let options = options
        ViewThatFits(in: .horizontal) {
            ForEach(options.indices, id: \.self) { i in
                line(first: options[i].first, second: options[i].second, more: options[i].more, detail: options[i].detail)
            }
        }
    }

    private func line(first: [TopicAlert], second: [TopicAlert], more: Int, detail showDetail: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(graph.title).fontWeight(.heavy).foregroundStyle(Contrast.secondary)
            if let w = word { Text(w.text).fontWeight(.heavy).foregroundStyle(w.color).accentable() }
            if showDetail, let detail { Text(detail).foregroundStyle(Contrast.secondary) }
            VStack(alignment: .leading, spacing: 1) {
                if !first.isEmpty || (second.isEmpty && more > 0) {
                    HStack(spacing: 5) {
                        ForEach(first, id: \.self) { item($0) }
                        if second.isEmpty, more > 0 { plus(more) }
                    }
                }
                if !second.isEmpty {
                    HStack(spacing: 5) {
                        ForEach(second, id: \.self) { item($0) }
                        if more > 0 { plus(more) }
                    }
                }
            }
        }
        .font(compact ? .caption2.weight(.semibold) : .caption.weight(.medium))
        .lineLimit(1)
        .fixedSize()
        .opacity(graph == .waves && d.wavesStale ? 0.45 : 1)
    }

    private func item(_ a: TopicAlert) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            SeverityBadge(a.severity, red: a.red)
            Text(a.label).fontWeight(.semibold)
            if let s = a.start {
                Text(Calendar.current.isDate(s, inSameDayAs: d.date) ? Fmt.time(s) : Fmt.weekday(s)).foregroundStyle(Contrast.secondary)
            }
        }
    }

    private func plus(_ n: Int) -> some View {
        Text("+\(n)").fontWeight(.bold).foregroundStyle(Contrast.secondary)
    }
}

// MARK: - Boat

public extension Display {
    var boatGuide: BoatGuide? { BoatGuide(observations: waves) }

    /// The highest forecast WVHT over the next 24 hours.
    var forecastPeak: BuoyReading? {
        seaForecast?.series("WVHT", from: date, to: date + seaFuture).max { $0.value < $1.value }
    }
}

extension BoatGuide.Status {
    var color: Color {
        switch self {
        case .ok: .green
        case .caution: .orange
        case .danger: .red
        }
    }
}

/// One line: the boat's status, or the shortest safe length when no boat is set.
struct BoatLine: View {
    let d: Display
    let boat: Boat?
    let compact: Bool
    /// The graph's name ("Waves", "Wind", "Weather") leads the line.
    let title: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(showNeed: true)
            line(showNeed: false)
        }
    }

    private func line(showNeed: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title).fontWeight(.heavy).foregroundStyle(Contrast.secondary)
            if let g = d.boatGuide {
                if let boat {
                    let st = g.status(for: boat)
                    Text(st.label).fontWeight(.heavy).foregroundStyle(st.color).accentable()
                }
                if showNeed {
                    Text("\(boat == nil ? "if breaking " : "")need ≥\(Fmt.num(g.minimumLengthFeet))ft").foregroundStyle(Contrast.secondary)
                } else if boat == nil {
                    Text("need ≥\(Fmt.num(g.minimumLengthFeet))ft").foregroundStyle(Contrast.secondary)
                }
                if showNeed, !compact, let b = g.breakingLikely, b { Text("· breaking likely").foregroundStyle(.orange) }
            }
        }
        .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
        .lineLimit(1)
        .fixedSize()
        .opacity(d.wavesStale ? 0.45 : 1)
    }
}

/// The large and extra-large widgets' boat summary.
struct BoatBlock: View {
    let d: Display
    let boat: Boat?
    let detailed: Bool
    /// Lines wrap at their full size instead of shrinking (the large Sea widget's second page, session 12).
    var wraps = false

    var body: some View {
        if let g = d.boatGuide {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: "sailboat.fill")
                    if let boat {
                        Text(boat.title).fontWeight(.semibold)
                        Spacer(minLength: 0)
                        let st = g.status(for: boat)
                        Text(st.label).fontWeight(.heavy).foregroundStyle(st.color).accentable()
                    } else {
                        Text("No boat set. Choose one in the app.").foregroundStyle(Contrast.secondary)
                        Spacer(minLength: 0)
                    }
                }
                .font(.caption)
                Text("Largest wave ≈\(Fmt.num(g.largestWaveFeet, 1))ft"
                     + (boat.map { " = \(Fmt.num(g.fraction(of: $0) * 100))% of length (capsize risk ≥30%)" } ?? ""))
                Text("If breaking: need ≥\(Fmt.num(g.minimumLengthFeet))ft · overwhelmed <\(Fmt.num(g.overwhelmedLengthFeet))ft")
                if let peak = d.forecastPeak {
                    let f = BoatGuide(waveHeightFeet: peak.value)
                    HStack(spacing: 3) {
                        Text("Forecast peak \(detailed ? "Wave Height" : "WVHT") \(Fmt.num(peak.value, 1))ft \(Fmt.dayTime(peak.time, relativeTo: d.date))")
                        if let boat {
                            let st = f.status(for: boat)
                            Text("→ \(st.label)").fontWeight(.bold).foregroundStyle(st.color)
                        } else {
                            Text("→ need ≥\(Fmt.num(f.minimumLengthFeet))ft")
                        }
                    }
                }
                if detailed, let band = g.followingSeaBoatLengths, let L = g.bandWaveLengthFeet {
                    Text("Following seas: \(g.bandPeriodIsWindWaves ? "wind waves" : "waves") \(Fmt.num(L))ft long → boats \(Fmt.num(band.lowerBound))–\(Fmt.num(band.upperBound))ft")
                }
            }
            .font(.caption2)
            .lineLimit(wraps ? 3 : 1)
            .minimumScaleFactor(wraps ? 1 : 0.75)
            .fixedSize(horizontal: false, vertical: wraps)
            .opacity(d.wavesStale ? 0.45 : 1)
        }
    }
}

// MARK: - Chart

/// One plotted quantity: measured points (solid) then forecast points (dashed).
struct SeaLine: Identifiable {
    let id: String
    let color: Color
    let measured: [BuoyReading]
    let forecast: [BuoyReading]
    var right = false
    var area = false
    var width: CGFloat = 1.5
    /// Line pattern for the measured part ([1, 2] = dotted); the forecast part is always dashed.
    var dash: [CGFloat] = []
    /// SF Symbol drawn every 6 hours along the line, so lines differ by shape as well as color.
    var marker: String? = nil
    /// Pattern for the forecast part (dashed unless set; "feels like" is dash-dot).
    var forecastDash: [CGFloat] = [3, 2]
}

struct SeaChart: View {
    let d: Display
    let graph: SeaGraph
    let axes: Bool
    /// Small widgets (session 8): the plot spans the full width, with its scale numbers drawn inside it;
    /// no pressure line (Weather) and no direction arrows (Wind).
    var inset = false
    /// False when a lane below carries the time labels (Sea Waves, session 12).
    var timeLabels = true

    private var from: Date { d.date - seaPast }
    private var to: Date { d.date + seaFuture }

    private func measured(_ obs: BuoyObservations?, _ key: String) -> [BuoyReading] {
        (obs?.series(key) ?? []).filter { $0.time >= from && $0.time <= d.date }
    }
    private func forecast(_ key: String) -> [BuoyReading] {
        d.seaForecast?.series(key, from: d.date, to: to) ?? []
    }
    /// Whichever buoy reports the field.
    private func either(_ key: String, prefer first: BuoyObservations?, _ second: BuoyObservations?) -> [BuoyReading] {
        let a = measured(first, key)
        return a.isEmpty ? measured(second, key) : a
    }

    var lines: [SeaLine] {
        switch graph {
        case .waves:
            [SeaLine(id: "WVHT", color: SeaColor.wvht, measured: measured(d.waves, "WVHT"), forecast: forecast("WVHT"), area: true),
             SeaLine(id: "DPD", color: SeaColor.dpd, measured: measured(d.waves, "DPD"), forecast: forecast("DPD"), right: true, width: 1.2, marker: "circle"),
             SeaLine(id: "APD", color: SeaColor.apd, measured: measured(d.waves, "APD"), forecast: [], right: true, width: 1, dash: [1, 2])]
        case .wind:
            [SeaLine(id: "WSPD", color: SeaColor.wspd, measured: measured(d.wind, "WSPD"), forecast: forecast("WSPD"), area: true),
             SeaLine(id: "GST", color: SeaColor.gst, measured: measured(d.wind, "GST"), forecast: forecast("GST"), width: 1.2, marker: "triangle.fill")]
                + (axes ? [SeaLine(id: "WSPD10M", color: SeaColor.wspd10, measured: measured(d.wind, "WSPD10"), forecast: [], width: 0.8, dash: [1, 2]),
                           SeaLine(id: "WSPD20M", color: SeaColor.wspd20, measured: measured(d.wind, "WSPD20"), forecast: [], width: 0.8, dash: [1, 2])] : [])
        case .weather where !axes:
            // Small widget: air temperature only.
            [SeaLine(id: "ATMP", color: SeaColor.atmp, measured: either("ATMP", prefer: d.wind, d.waves), forecast: forecast("ATMP"), area: false)]
        case .weather:
            [SeaLine(id: "WTMP", color: SeaColor.wtmp, measured: either("WTMP", prefer: d.waves, d.wind), forecast: []),
             SeaLine(id: "ATMP", color: SeaColor.atmp, measured: either("ATMP", prefer: d.wind, d.waves), forecast: forecast("ATMP"), marker: "circle"),
             // "Feels like": computed from the buoy in the past, NWS apparent temperature ahead (session 7).
             SeaLine(id: "FEEL", color: SeaColor.feel, measured: d.feelsLikePast.filter { $0.time >= from && $0.time <= d.date }, forecast: forecast("FEEL"), width: 1.2, marker: "arrowtriangle.down.fill",
                     forecastDash: [4, 1.5, 1, 1.5]),
            ] + (inset ? [] : [
             // Pressure forecast from NOAA's GFS model (session 7).
             SeaLine(id: "PRES", color: SeaColor.pres, measured: either("PRES", prefer: d.wind, d.waves), forecast: forecast("PRES"), right: true, width: 1, dash: [1, 2])])
        }
    }

    /// One point every 6 hours along a line (measured, then forecast) for its shape marker.
    private func markerPoints(_ l: SeaLine) -> [BuoyReading] {
        let all = l.measured + l.forecast
        var out: [BuoyReading] = []
        var t = from + 3 * 3600
        while t < to {
            if let near = all.min(by: { abs($0.time.timeIntervalSince(t)) < abs($1.time.timeIntervalSince(t)) }),
               abs(near.time.timeIntervalSince(t)) < 2 * 3600 {
                out.append(near)
            }
            t += 6 * 3600
        }
        return out
    }

    /// Wind direction arrows (pointing downwind) every 6 hours along the top.
    private var arrows: [BuoyReading] {
        guard graph == .wind, !inset else { return [] }
        let past = measured(d.wind, "WDIR"), future = forecast("WDIR")
        var out: [BuoyReading] = []
        var t = from + 3 * 3600
        while t < to {
            let src = t <= d.date ? past : future
            if let near = src.min(by: { abs($0.time.timeIntervalSince(t)) < abs($1.time.timeIntervalSince(t)) }),
               abs(near.time.timeIntervalSince(t)) < 3 * 3600 {
                out.append(.init(value: near.value, time: t))
            }
            t += 6 * 3600
        }
        return out
    }

    var body: some View {
        let lines = self.lines
        let leftValues = lines.filter { !$0.right }.flatMap { $0.measured + $0.forecast }.map(\.value)
        let rightValues = lines.filter(\.right).flatMap { $0.measured + $0.forecast }.map(\.value)
        let floorZero = graph != .weather
        var lMin = floorZero ? 0 : (leftValues.min() ?? 0) - 1
        var lMax = (leftValues.max() ?? 1) + (floorZero ? 0 : 1)
        if graph != .weather { lMax *= graph == .wind && !inset ? 1.3 : 1.1 }  // room for the wind arrows
        if lMax - lMin < 1 { lMax = lMin + 1 }
        let rMin = (rightValues.min() ?? 0) - (graph == .weather ? 1 : 0)
        let rMax = (rightValues.max() ?? 1) + (graph == .weather ? 1 : 0)
        lMin = min(lMin, lMax - 1)
        let scale: (Double) -> Double = { r in
            rMax - rMin < 0.001 ? (lMin + lMax) / 2 : lMin + (r - rMin) / (rMax - rMin) * (lMax - lMin)
        }
        let unscale: (Double) -> Double = { y in rMin + (y - lMin) / (lMax - lMin) * (rMax - rMin) }
        let yFor: (SeaLine, Double) -> Double = { l, v in l.right ? scale(v) : v }
        let arrowY = lMax - (lMax - lMin) * 0.08

        // Weather, medium and larger: chance of rain as bars rising from the bottom (0–100% over the
        // lowest 38% of the graph) and a "≡ fog" band along the top (session 7).
        let showWx = graph == .weather && axes
        let pop = showWx ? forecast("POP").filter { $0.value > 0 } : []
        let popPeak = pop.max { $0.value < $1.value }
        let popY: (Double) -> Double = { lMin + (lMax - lMin) * 0.38 * $0 / 100 }
        let fog = showWx ? d.fogSpans : []
        // Past side (session 7): fog in the same band, and rain as a thin strip along the bottom, from the
        // nearest airport weather station (it reports whether it rained, not a chance).
        let pastFog = showWx ? d.pastFogSpans : []
        let pastRain = showWx ? d.pastRainSpans : []

        return Chart {
            ForEach(pop, id: \.time) { p in
                RectangleMark(xStart: .value("Time", p.time + 300), xEnd: .value("Time", p.time + 3300),
                              yStart: .value("Rain", lMin), yEnd: .value("Rain", popY(p.value)))
                    .foregroundStyle(SeaColor.rain.opacity(0.4))
                    .annotation(position: .top, spacing: 0) {
                        if p.time == popPeak?.time, p.value >= 20 {
                            Text("\(Fmt.num(p.value))%").font(.system(size: 8, weight: .bold)).foregroundStyle(SeaColor.rain).fixedSize()
                        }
                    }
            }
            ForEach(Array(pastRain.enumerated()), id: \.offset) { i, r in
                RectangleMark(xStart: .value("Time", r.start), xEnd: .value("Time", r.end),
                              yStart: .value("Rain", lMin), yEnd: .value("Rain", lMin + (lMax - lMin) * 0.06))
                    .foregroundStyle(SeaColor.rain.opacity(0.75))
                    .annotation(position: .top, alignment: .leading, spacing: 1) {
                        if i == 0 { Text("rain").font(.system(size: 8, weight: .bold)).foregroundStyle(SeaColor.rain).fixedSize() }
                    }
            }
            ForEach(Array(pastFog.enumerated()), id: \.offset) { _, f in
                RectangleMark(xStart: .value("Time", f.start), xEnd: .value("Time", f.end),
                              yStart: .value("Fog", lMax - (lMax - lMin) * 0.14), yEnd: .value("Fog", lMax))
                    .foregroundStyle(Color.gray.opacity(0.3))
                    .annotation(position: .overlay) {
                        if f.end.timeIntervalSince(f.start) >= 2 * 3600 {
                            Text("≡ fog").font(.system(size: 8, weight: .bold)).foregroundStyle(Contrast.secondary).fixedSize()
                        }
                    }
            }
            ForEach(Array(fog.enumerated()), id: \.offset) { _, f in
                RectangleMark(xStart: .value("Time", f.start), xEnd: .value("Time", f.end),
                              yStart: .value("Fog", lMax - (lMax - lMin) * 0.14), yEnd: .value("Fog", lMax))
                    .foregroundStyle(Color.gray.opacity(0.3))
                    .annotation(position: .overlay) {
                        Text("≡ fog").font(.system(size: 8, weight: .bold)).foregroundStyle(Contrast.secondary).fixedSize()
                    }
            }
            ForEach(lines) { l in
                if l.area {
                    ForEach(l.measured, id: \.time) { p in
                        AreaMark(x: .value("Time", p.time), yStart: .value("Base", lMin), yEnd: .value("Value", p.value))
                            .foregroundStyle(l.color.opacity(0.27))
                    }
                }
                ForEach(l.measured, id: \.time) { p in
                    LineMark(x: .value("Time", p.time), y: .value("Value", yFor(l, p.value)), series: .value("Series", l.id + " measured"))
                        .foregroundStyle(l.color)
                        .lineStyle(StrokeStyle(lineWidth: l.width, dash: l.dash))
                }
                if let marker = l.marker {
                    ForEach(markerPoints(l), id: \.time) { p in
                        PointMark(x: .value("Time", p.time), y: .value("Value", yFor(l, p.value)))
                            .symbol {
                                Image(systemName: marker)
                                    .font(.system(size: axes ? 6 : 5, weight: .bold))
                                    .foregroundStyle(l.color)
                            }
                    }
                }
                ForEach(l.forecast, id: \.time) { p in
                    LineMark(x: .value("Time", p.time), y: .value("Value", yFor(l, p.value)), series: .value("Series", l.id + " forecast"))
                        .foregroundStyle(l.color)
                        .lineStyle(StrokeStyle(lineWidth: l.width, dash: l.forecastDash))
                        .interpolationMethod(.stepEnd)
                }
            }
            ForEach(arrows, id: \.time) { a in
                PointMark(x: .value("Time", a.time), y: .value("Value", arrowY))
                    .symbol {
                        Image(systemName: "arrow.up")
                            .font(.system(size: axes ? 8 : 7, weight: .bold))
                            .rotationEffect(.degrees(a.value + 180))
                            .foregroundStyle(Contrast.secondary)
                    }
            }
            RuleMark(x: .value("Now", d.date))
                .foregroundStyle(Color.gray.opacity(0.6))
                .lineStyle(StrokeStyle(lineWidth: 0.75))
        }
        .chartXScale(domain: from...to)
        .chartYScale(domain: lMin...lMax)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 12)) { _ in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                if axes && timeLabels { AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .narrow))) }
            }
        }
        .chartYAxis {
            if inset {
                // Grid lines only: the numbers are drawn inside the plot (below), so it spans the full width.
                AxisMarks(position: .leading, values: Self.ticks(lMin, lMax)) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                }
            } else if axes {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                    AxisValueLabel {
                        if let y = v.as(Double.self) { Text(Fmt.num(y)).axisNumber(width: 18, template: "88", alignment: .trailing) }
                    }
                }
                // Same width on the right even without a second scale, so stacked graphs line up.
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in
                    AxisValueLabel {
                        if let y = v.as(Double.self) {
                            Text(rightValues.isEmpty ? "" : Fmt.num(unscale(y))).foregroundStyle(Contrast.secondary).minimumScaleFactor(0.7)
                                .axisNumber(width: 28, template: "8888", alignment: .leading)
                        }
                    }
                }
            }
        }
        .chartOverlay { proxy in
            if inset {
                GeometryReader { geo in
                    if let pf = proxy.plotFrame {
                        let plot = geo[pf]
                        let rTicks = rightValues.isEmpty ? [] : Self.ticks(rMin, rMax)
                        ForEach(Self.ticks(lMin, lMax), id: \.self) { v in
                            if let y = proxy.position(forY: v) {
                                InsetTick(text: Fmt.num(v), color: Contrast.secondary, trailing: false)
                                    .position(x: plot.minX + 20, y: plot.minY + min(max(y, 6), plot.height - 6))
                            }
                        }
                        ForEach(rTicks, id: \.self) { v in
                            if let y = proxy.position(forY: scale(v)) {
                                InsetTick(text: Fmt.num(v), color: lines.first(where: \.right)?.color ?? Contrast.secondary, trailing: true)
                                    .position(x: plot.maxX - 20, y: plot.minY + min(max(y, 6), plot.height - 6))
                            }
                        }
                    }
                }
            }
        }
    }

    /// Two or three round values inside `lo...hi`, for the scale numbers.
    static func ticks(_ lo: Double, _ hi: Double) -> [Double] {
        let span = hi - lo
        guard span > 0 else { return [lo] }
        let raw = span / 2.5
        let mag = pow(10, floor(log10(raw)))
        let step = [1, 2, 5, 10].map { $0 * mag }.first { $0 >= raw } ?? raw
        var out: [Double] = []
        var v = (lo / step).rounded(.up) * step
        while v <= hi + 1e-9 { out.append(v); v += step }
        return out
    }
}

/// A scale number drawn inside a small widget's graph, on a soft background so the lines don't hide it.
extension View {
    /// A graph's scale number in a fixed-width box, so the plot doesn't shift between ticks and stacked graphs
    /// line up. On Apple TV (the Top Shelf cards) text is about 2.15× larger and the widget widths cut the numbers
    /// to "…" (December 10, 2026), so there the box is as wide as `template` in the current font.
    @ViewBuilder func axisNumber(width: CGFloat, template: String, alignment: Alignment) -> some View {
        #if os(tvOS)
        ZStack(alignment: alignment) {
            Text(template).hidden()
            self
        }
        .fixedSize()
        #else
        frame(width: width, alignment: alignment)
        #endif
    }
}

struct InsetTick: View {
    let text: String
    let color: Color
    let trailing: Bool

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, 1)
            .background(.background.opacity(0.7), in: RoundedRectangle(cornerRadius: 2))
            .fixedSize()
            .frame(width: 40, alignment: trailing ? .trailing : .leading)
    }
}

// MARK: - Preview data

public extension StationSnapshot {
    /// `preview()` plus 24 h of history and a 24 h forecast, for the Sea widget.
    static func seaPreview(now: Date = .now) -> StationSnapshot {
        var s = preview(now: now)
        func hist(_ f: (Double) -> Double) -> [BuoyReading] {
            stride(from: 24.0, through: 0.5, by: -0.5).map { h in BuoyReading(value: f(h), time: now - h * 3600) }
        }
        let history: [String: [BuoyReading]] = [
            "WVHT": hist { 1.4 + 0.5 * (1 - $0 / 24) + 0.05 * sin($0) },
            "DPD": hist { $0 > 12 ? 8 : 9 },
            "APD": hist { 6.2 + 0.6 * (1 - $0 / 24) },
            "WSPD": hist { 5 + 3 * (1 - $0 / 24) + sin($0 / 2) },
            "GST": hist { 7 + 4.5 * (1 - $0 / 24) + sin($0 / 2) },
            "WSPD10": hist { 5.5 + 3 * (1 - $0 / 24) + sin($0 / 2) },
            "WSPD20": hist { 6 + 3 * (1 - $0 / 24) + sin($0 / 2) },
            "WDIR": hist { 200 + 110 * (1 - $0 / 24) },
            "WTMP": hist { 13.3 + 0.1 * sin($0 / 4) },
            "ATMP": hist { 9 + 1.5 * sin($0 / 24 * .pi * 2) },
            "DEWP": hist { 6 + sin($0 / 24 * .pi * 2) },
            "PRES": hist { 1018 - 3.8 * (1 - $0 / 24) },
            // Swell building: period 10 s → 15 s over the last 9 hours (run-up index ≈ 21 → 33).
            "SwH": hist { $0 > 9 ? 1.35 : 1.5 },
            "SwP": hist { $0 > 9 ? 10 : ($0 > 6 ? 12 : 15) },
        ]
        var obs = s.buoy?.waves
        obs?.history = history
        obs?.latest["WSPD10"] = .init(value: 8.3, time: now - 1800)
        obs?.latest["WSPD20"] = .init(value: 8.9, time: now - 1800)
        s.buoy?.waves = obs
        s.buoy?.wind = obs
        func span(_ h0: Double, _ h1: Double, _ v: Double) -> SeaForecast.Span { .init(start: now + h0 * 3600, end: now + h1 * 3600, value: v) }
        s.seaForecast = SeaForecast(fetchedAt: now, gridURL: "", latitude: 44.68, longitude: -124.54, spans: [
            "waveHeight": [span(0, 6, 2.1), span(6, 12, 2.7), span(12, 18, 3.4), span(18, 24, 3.0)],
            "wavePeriod": [span(0, 12, 9), span(12, 24, 11)],
            "windSpeed": [span(0, 6, 33), span(6, 12, 45), span(12, 24, 38)],
            "windGust": [span(0, 6, 50), span(6, 12, 65), span(12, 24, 55)],
            "windDirection": [span(0, 12, 200), span(12, 24, 230)],
            "temperature": [span(0, 6, 10), span(6, 12, 8), span(12, 24, 9)],
            "apparentTemperature": [span(0, 6, 7), span(6, 12, 4), span(12, 24, 6)],
            "probabilityOfPrecipitation": [span(0, 3, 5), span(3, 6, 15), span(6, 9, 40), span(9, 12, 70), span(12, 15, 80), span(15, 18, 55), span(18, 21, 25), span(21, 24, 10)],
            "probabilityOfThunder": [span(0, 24, 12)],
            "visibility": [span(0, 14, 16000), span(14, 20, 800), span(20, 24, 16000)],
            "weather": [span(14, 20, 1)],
        ])
        // Past: rain overnight and a short fog patch at the airport.
        s.seaForecast?.observed = ObservedWeather(stationID: "KONP", name: "Newport, Newport Municipal Airport", latitude: 44.58, longitude: -124.06,
            observations: stride(from: -25.0, through: 0, by: 1).map { h in
                .init(time: now + h * 3600, visibilityMeters: (-9.0 ... -7).contains(h) ? 800 : 16000, rain: (-18.0 ... -13).contains(h))
            })
        return s
    }
}

// MARK: - Very large text pages

/// Normal layout on one page, or the very-large-text pages: each graph's values, then its chart.
struct SeaPageView<Normal: View>: View {
    let d: Display
    let size: WidgetSize
    let pages: [SeaPage]
    let boat: Boat?
    let pager: WidgetPager
    @ViewBuilder let normal: () -> Normal

    var body: some View {
        let count = pages.count
        switch pages[pager.page % count] {
        case .normal: normal()
        case .bigValues(let g): BigSeaValues(d: d, graph: g, size: size, boat: boat, pager: pager, count: count)
        case .bigChart(let g):
            VStack(alignment: .leading, spacing: 2) {
                // Axis numbers stay readable without colliding: they grow less than the rest.
                SeaChart(d: d, graph: g, axes: size != .small).frame(maxHeight: .infinity)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                PagedRow(pager: pager, count: count) {
                    Text(g.title).font(.body.weight(.semibold)).foregroundStyle(Contrast.secondary)
                }
            }
        case .bigBoat: BigBoatPage(d: d, boat: boat, pager: pager, count: count)
        case .graphs: LargeSeaGraphsPage(d: d, pager: pager, count: count)
        case .details, .readings, .moreAlerts: LargeSeaDetailsPage(d: d, boat: boat, pager: pager, count: count)
        }
    }
}

/// The large Sea widget's first page at 120% and 135% text: the three graphs, each headed by its two main
/// values (session 12).
struct LargeSeaGraphsPage: View {
    let d: Display
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let m = d.wind, w = d.waves
        VStack(alignment: .leading, spacing: 2) {
            PagedRow(pager: pager, count: count) {
                HStack(spacing: 6) {
                    Text(d.stationName).font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    RoughBadge(sea: d.seaState, compact: true)
                }
            }
            ForEach(SeaGraph.allCases, id: \.self) { g in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(g.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(Contrast.secondary)
                        switch g {
                        case .waves:
                            Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)
                            Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd)
                        case .wind:
                            Stat(label: Fmt.compass(m?.windDirection?.value).isEmpty ? "WSPD" : Fmt.compass(m?.windDirection?.value),
                                 value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)
                            Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)
                        case .weather:
                            Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°", emphasize: true, color: SeaColor.atmp)
                            Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°", emphasize: true, color: SeaColor.wtmp)
                        }
                        Spacer(minLength: 0)
                    }
                    .opacity(g == .waves && d.wavesStale || g == .wind && d.windStale ? 0.45 : 1)
                    // Axis numbers stay readable without colliding: they grow less than the rest.
                    SeaChart(d: d, graph: g, axes: true)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// The large Sea widget's second page at 120% and 135% text: the other values two to a row, the graph key
/// and the boat check, wrapping rather than cut off (session 12).
struct LargeSeaDetailsPage: View {
    let d: Display
    let boat: Boat?
    let pager: WidgetPager
    let count: Int

    private var items: [Stat] {
        let w = d.waves, m = d.wind
        var out: [Stat] = []
        if let a = w?.averagePeriod { out.append(Stat(label: "APD", value: Fmt.num(a.value, 1), unit: "s", color: SeaColor.apd)) }
        if let h = w?.swellHeightFeet { out.append(Stat(label: "Swell", value: "\(Fmt.num(h.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s")) }
        if let h = w?.windWaveHeightFeet { out.append(Stat(label: "Wind wv", value: "\(Fmt.num(h.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s")) }
        if let mwd = w?.meanWaveDirection { out.append(Stat(label: "MWD", value: Fmt.compass(mwd.value))) }
        if let v = m?.windSpeed10mKnots { out.append(Stat(label: "10m", value: Fmt.num(v.value), unit: "kt", color: SeaColor.wspd10)) }
        if let v = m?.windSpeed20mKnots { out.append(Stat(label: "20m", value: Fmt.num(v.value), unit: "kt", color: SeaColor.wspd20)) }
        let p = m?.pressureHPa ?? w?.pressureHPa, t = m?.pressureTendency ?? w?.pressureTendency
        if let p { out.append(Stat(label: "PRES", value: Fmt.num(p.value), unit: t.map { ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? "", color: SeaColor.pres)) }
        if let f = d.feelsLikeNow { out.append(Stat(label: "Feels", value: Fmt.num(f.value), unit: "°", color: Contrast.feelsLikeText)) }
        return out
    }

    private func page(key: Bool) -> some View {
        let s = items
        return VStack(alignment: .leading, spacing: 3) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 1) {
                ForEach(Array(stride(from: 0, to: s.count, by: 2)), id: \.self) { i in
                    GridRow {
                        s[i]
                        if i + 1 < s.count { s[i + 1] } else { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                    }
                }
            }
            if key {
                WrapLayout(spacing: 8, lineSpacing: 0) {
                    ForEach(["▬ measured", "┄ forecast", "○ DPD, air", "▲ gust", "⋯ APD, 10/20 m, pressure"], id: \.self) { Text($0) }
                }
                .font(.caption2)
                .foregroundStyle(Contrast.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            }
            Divider()
            BoatBlock(d: d, boat: boat, detailed: false, wraps: true)
            Spacer(minLength: 0)
            HStack { Spacer(minLength: 0); pager.button(pager.page % count, count) }
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    var body: some View {
        // The key is the first to go when it doesn't all fit.
        FirstFitting {
            page(key: true)
            page(key: false)
        }
    }
}

/// One graph's current values in large, plain words.
struct BigSeaValues: View {
    let d: Display
    let graph: SeaGraph
    let size: WidgetSize
    let boat: Boat?
    let pager: WidgetPager
    let count: Int

    var body: some View {
        let w = d.waves, m = d.wind
        VStack(alignment: .leading, spacing: 2) {
            switch graph {
            case .waves:
                if d.seaState.isRough { Text("Rough").font(.headline.weight(.heavy)).foregroundStyle(.red).accentable() }
                Text("Waves \(Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1)) ft").font(.headline.weight(.bold))
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) {
                    Text(d.seaState.dominantPeriod.map { "every \(Fmt.num($0)) s" } ?? " ").font(.body)
                }
            case .wind:
                Text("Wind \(Fmt.compass(m?.windDirection?.value))").font(.headline.weight(.bold))
                Text("\(Fmt.num(m?.windSpeedKnots?.value)) kt").font(.headline.weight(.bold))
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) {
                    Text(m?.gustKnots.map { "gusts \(Fmt.num($0.value))" } ?? " ").font(.body)
                }
            case .weather:
                Text("Air \(Fmt.num((m?.airTempF ?? w?.airTempF)?.value))°").font(.headline.weight(.bold))
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) {
                    // The small Weather widget is air temperature only (the user's request).
                    if size == .small {
                        Text(" ").font(.body)
                    } else {
                        Text("Sea \(Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value))°").font(.body)
                    }
                }
            }
        }
        .monospacedDigit()
        .lineLimit(2)
        .opacity(graph == .wind ? (d.windStale ? 0.45 : 1) : (d.wavesStale ? 0.45 : 1))
    }
}

/// The boat check in large words (large Sea widgets).
struct BigBoatPage: View {
    let d: Display
    let boat: Boat?
    let pager: WidgetPager
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let g = d.boatGuide {
                if let boat {
                    let st = g.status(for: boat)
                    Text(boat.title).font(.headline.weight(.bold)).lineLimit(2)
                    Text(st.label.capitalized).font(.headline.weight(.heavy)).foregroundStyle(st.color).accentable()
                } else {
                    Text("If waves break").font(.headline.weight(.bold))
                }
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) { Text("need ≥ \(Fmt.num(g.minimumLengthFeet)) ft").font(.body) }
            } else {
                Text("No wave data").font(.headline.weight(.bold))
                Spacer(minLength: 0)
                PagedRow(pager: pager, count: count) { Text(" ") }
            }
        }
    }
}

// MARK: - Lanes under the waves graph (large sizes, session 7)

/// Same time axis and axis widths as `SeaChart`, so a lane lines up under the waves graph.
private struct LaneAxes: ViewModifier {
    let d: Display
    let ticks: [Double]
    let label: (Double) -> String
    let color: (Double) -> Color
    /// The lane at the bottom carries the graph's time labels.
    var timeLabels = false

    func body(content: Content) -> some View {
        content
            .chartXScale(domain: (d.date - seaPast)...(d.date + seaFuture))
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 12)) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                    if timeLabels { AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .narrow))) }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: ticks) { v in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel {
                        if let y = v.as(Double.self) { Text(label(y)).foregroundStyle(color(y)).frame(width: 18, alignment: .trailing) }
                    }
                }
                AxisMarks(position: .trailing, values: ticks) { _ in
                    AxisValueLabel { Text("").frame(width: 28) }
                }
            }
    }
}

/// DPD ÷ WVHT over time: buoy (solid) then NWS forecast (dashed), ■ every 6 hours, and the rough zone
/// below 2 shaded red with a dashed line, labeled so it doesn't rely on color.
struct RatioLane: View {
    let d: Display
    /// 2 marks the rough zone; 1 was added when the lane took the run-up lane's room (session 12).
    let ticks: [Double] = [1, 2]
    static let top = 4.0

    private var measured: [BuoyReading] {
        let h = (d.waves?.series("WVHT") ?? []).filter { $0.time >= d.date - seaPast && $0.time <= d.date }
        let p = d.waves?.series("DPD") ?? []
        return h.compactMap { hr in
            guard let pr = p.min(by: { abs($0.time.timeIntervalSince(hr.time)) < abs($1.time.timeIntervalSince(hr.time)) }),
                  abs(pr.time.timeIntervalSince(hr.time)) <= 600, let r = SeaState(waveHeightFeet: hr.value, dominantPeriod: pr.value).ratio else { return nil }
            return BuoyReading(value: min(r, Self.top), time: hr.time)
        }
    }

    var body: some View {
        let m = measured
        let f = d.forecastRatio.map { BuoyReading(value: min($0.reading.value, Self.top), time: $0.reading.time) }
        let marks = (m + f).filter { Int($0.time.timeIntervalSince(d.date - seaPast) / 3600) % 6 == 3 }
        Chart {
            RectangleMark(xStart: .value("Time", d.date - seaPast), xEnd: .value("Time", d.date + seaFuture),
                          yStart: .value("Ratio", 0), yEnd: .value("Ratio", SeaState.minRatio))
                .foregroundStyle(Color.red.opacity(0.12))
            RuleMark(y: .value("Rough", SeaState.minRatio))
                .foregroundStyle(Color.red.opacity(0.8))
                .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [2, 2]))
            ForEach(m, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Ratio", p.value), series: .value("Series", "measured"))
                    .foregroundStyle(SeaColor.ratio).lineStyle(StrokeStyle(lineWidth: 1.3))
            }
            ForEach(f, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Ratio", p.value), series: .value("Series", "forecast"))
                    .foregroundStyle(SeaColor.ratio).lineStyle(StrokeStyle(lineWidth: 1.3, dash: [3, 2]))
                    .interpolationMethod(.stepEnd)
            }
            ForEach(marks, id: \.time) { p in
                PointMark(x: .value("Time", p.time), y: .value("Ratio", p.value))
                    .symbol { Image(systemName: "square.fill").font(.system(size: 5, weight: .bold)).foregroundStyle(SeaColor.ratio) }
            }
            RuleMark(x: .value("Now", d.date)).foregroundStyle(Color.gray.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 0.75))
        }
        .chartYScale(domain: 0...Self.top)
        .modifier(LaneAxes(d: d, ticks: ticks, label: { Fmt.num($0) }, color: { $0 == SeaState.minRatio ? .red : Contrast.secondary }, timeLabels: true))
        .overlay(alignment: .topLeading) {
            // Colored as "r1.44" in the small and medium sizes: the label yellow, the value red when rough (session 12).
                HStack(spacing: 0) {
                    Text("■ DPD÷WVHT ").foregroundStyle(SeaColor.ratio)
                    Text(RatioStat.text(d.seaState.ratio)).fontWeight(.bold).foregroundStyle(d.seaState.isRough ? Color.red : Color.primary)
                    Text(" · rough below 2").foregroundStyle(Contrast.secondary)
                }
                .font(.system(size: 9, weight: .semibold)).monospacedDigit()
                .padding(.leading, 24).lineLimit(1).minimumScaleFactor(0.7)
        }
        .opacity(d.wavesStale ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

/// The waves graph with the ratio lane, on the large Sea Waves widget only. The run-up lane was removed
/// and the ratio lane took its room, with the time labels under it (session 12).
struct WavesWithLanes: View {
    let d: Display

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            SeaChart(d: d, graph: .waves, axes: true, timeLabels: false).frame(minHeight: 56, maxHeight: .infinity)
            RatioLane(d: d).frame(height: 68)
        }
    }
}

/// "▮ rain 80% 21:00  ≡ fog 02–08" (medium Weather, session 7).
struct RainFogLine: View {
    let d: Display
    var fog = true
    var rain = true
    /// The widest possible rain line ("▮ rain 100% 22:58"), for sizing the medium key.
    var widest = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if rain, let r = d.rainPeak {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("▮ rain").font(.caption2.weight(.semibold)).foregroundStyle(SeaColor.rain)
                    Text(widest ? "100%" : "\(Fmt.num(r.value))%").font(.caption.weight(.bold))
                    Text(Fmt.time(widest ? Self.widestTime : r.time)).font(.caption2).foregroundStyle(Contrast.secondary)
                }
            }
            if fog, let f = d.fogSpans.first {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("≡ fog").font(.caption2.weight(.semibold)).foregroundStyle(Contrast.secondary)
                    Text("\(Fmt.hour(f.start))–\(Fmt.hour(f.end))").font(.caption.weight(.bold))
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    /// 22:58, or 10:58 PM: the widest time in either clock setting.
    private static let widestTime = Calendar.current.date(bySettingHour: 22, minute: 58, second: 0, of: .now) ?? .now
}

// MARK: - Large, one topic (Sea Waves, Sea Wind, Sea Weather; session 7)

public struct LargeTopicSeaView: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    var pager: WidgetPager
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ d: Display, graph: SeaGraph, boat: Boat?, pager: WidgetPager = .first) {
        self.d = d
        self.graph = graph
        self.boat = boat
        self.pager = pager
    }

    public var body: some View {
        let pages = pager.isDisabled ? [SeaPage.normal] : WidgetPlan.sea(graph: graph, size: .large, type: typeSize, alerts: { d.topicAlerts($0).count })
        Group {
            if pages.first == .graphs {
                LargeTopicPages(d: d, graph: graph, boat: boat, pager: pager, pages: pages)
            } else {
                normal(pages)
            }
        }
        .dynamicTypeSize(...WidgetSize.large.textCeiling)
        .spoken(Speech().graph(graph, d, boat: boat), chart: SeaChartDescriptor(d: d, graph: graph, boat: boat))
    }

    private func normal(_ pages: [SeaPage]) -> some View {
        SeaPageView(d: d, size: .large, pages: pages, boat: boat, pager: pager) {
            // Weather shows "Feels" once (user's order, session 8): in the top line if it fits, else beside
            // "Dew", else in place of "Dew".
            FitOrShrink(shrink: typeSize <= .large) {
                FirstFitting {
                    if graph == .weather {
                        content(feels: .top)
                        content(feels: .withDew)
                        content(feels: .noDew)
                    } else {
                        content(feels: .top)
                    }
                }
            } fallback: { content(feels: graph == .weather ? .noDew : .top) }
            .chartHost {
                if graph == .waves { WavesWithLanes(d: d) } else { SeaChart(d: d, graph: graph, axes: true) }
            }
        }
    }

    enum FeelsPlace { case top, withDew, noDew }

    private func content(feels: FeelsPlace) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                SeaSourceLabel(d: d, graph: graph)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState) }
            }
            SeaHeadline(d: d, graph: graph, compact: false, feels: graph == .weather ? feels == .top : nil)
            ChartSlot().frame(minHeight: graph == .weather ? 110 : 0, maxHeight: .infinity)
            LargeTopicStats(d: d, graph: graph, feels: feels != .top, dew: feels != .noDew)
            switch graph {
            case .waves: BoatBlock(d: d, boat: boat, detailed: false)
            case .wind: GustBlock(d: d, boat: boat)
            case .weather:
                if let sea = d.seaTempF, let risk = SeaTempRisk(seaF: sea.value) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("Sea \(Fmt.num(sea.value))°F").fontWeight(.bold).foregroundStyle(SeaColor.wtmp)
                        Text(risk.spoken).foregroundStyle(Contrast.secondary)
                    }
                    .font(.caption2).lineLimit(1).minimumScaleFactor(0.75)
                }
            }
            Divider()
            TopicLine(d: d, graph: graph, boat: boat, twoLines: true, fog: true)
                .fixedSize(horizontal: false, vertical: true)
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// The large Sea Waves/Wind/Weather at 120% and 135% text (session 12): page 1 the graph with its two main
/// values; page 2 the status word and every alert (up to four), then the values and the boat or gust check
/// where they fit; page 3 the remaining alerts, if any.
struct LargeTopicPages: View {
    static let alertsOnPage = 4
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    let pager: WidgetPager
    let pages: [SeaPage]

    var body: some View {
        switch pages[pager.page % pages.count] {
        case .graphs: graphPage
        case .moreAlerts: alertsPage(Array(d.topicAlerts(graph).dropFirst(Self.alertsOnPage)), extras: false)
        case .readings: readingsPage
        default: alertsPage(Array(d.topicAlerts(graph).prefix(Self.alertsOnPage)), extras: !pages.contains(.readings))
        }
    }

    /// The check and the values on a page of their own (135% with three or more alerts).
    private var readingsPage: some View {
        FirstFitting {
            readings(stats: true, check: .wrapped)
            readings(stats: false, check: .wrapped)
            readings(stats: false, check: .compact)
        }
    }

    private func readings(stats: Bool, check c: Check) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            check(wraps: c == .wrapped)
            if stats { Divider(); LargeTopicStats(d: d, graph: graph, feels: graph == .weather, dew: true, wraps: true, oneColumn: true) }
            Spacer(minLength: 0)
            HStack { Spacer(minLength: 0); pageNumber }
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    private var pageNumber: some View { pager.button(pager.page % pages.count, pages.count) }

    private var graphPage: some View {
        let m = d.wind, w = d.waves
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState, compact: true) }
                pageNumber
            }
            HStack(spacing: 6) {
                Text(graph.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(Contrast.secondary)
                switch graph {
                case .waves:
                    Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)
                    Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd)
                case .wind:
                    Stat(label: Fmt.compass(m?.windDirection?.value).isEmpty ? "WSPD" : Fmt.compass(m?.windDirection?.value),
                         value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)
                    Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)
                case .weather:
                    Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°", emphasize: true, color: SeaColor.atmp)
                    Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°", emphasize: true, color: SeaColor.wtmp)
                }
                Spacer(minLength: 0)
            }
            .opacity(graph == .waves && d.wavesStale || graph == .wind && d.windStale ? 0.45 : 1)
            Group {
                if graph == .waves { WavesWithLanes(d: d) } else { SeaChart(d: d, graph: graph, axes: true) }
            }
            // Axis numbers stay readable without colliding: they grow less than the rest.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .frame(maxHeight: .infinity)
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    /// "Waves CAUTION", then one alert per line (wrapping, never cut off).
    private func alertList(_ alerts: [TopicAlert]) -> some View {
        let line = TopicLine(d: d, graph: graph, boat: boat, fog: true)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(graph.title).fontWeight(.heavy).foregroundStyle(Contrast.secondary)
                if let w = line.word { Text(w.text).fontWeight(.heavy).foregroundStyle(w.color).accentable() }
                if alerts.isEmpty, let detail = line.detail { Text(detail).foregroundStyle(Contrast.secondary).lineLimit(2) }
            }
            ForEach(alerts, id: \.self) { a in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    SeverityBadge(a.severity, red: a.red)
                    (Text(a.label).fontWeight(.semibold)
                     + Text(a.start.map { s in " " + (Calendar.current.isDate(s, inSameDayAs: d.date) ? Fmt.time(s) : Fmt.weekday(s)) } ?? "").foregroundStyle(Contrast.secondary))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.subheadline)
    }

    @ViewBuilder private func check(wraps: Bool) -> some View {
        switch graph {
        case .waves: BoatBlock(d: d, boat: boat, detailed: false, wraps: wraps)
        case .wind: GustBlock(d: d, boat: boat, wraps: wraps)
        case .weather:
            if let sea = d.seaTempF, let risk = SeaTempRisk(seaF: sea.value) {
                (Text("Sea \(Fmt.num(sea.value))°F ").fontWeight(.bold).foregroundStyle(SeaColor.wtmp) + Text(risk.spoken).foregroundStyle(Contrast.secondary))
                    .font(.caption2).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private enum Check { case none, compact, wrapped }

    private func page(_ alerts: [TopicAlert], stats: Bool, check c: Check) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            alertList(alerts)
            if stats { LargeTopicStats(d: d, graph: graph, feels: graph == .weather, dew: true, wraps: true) }
            if c != .none { Divider(); check(wraps: c == .wrapped) }
            Spacer(minLength: 0)
            HStack { Spacer(minLength: 0); pageNumber }
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    /// The alerts always stay. When it doesn't all fit, the values go first; then the boat or gust check
    /// stops wrapping (shrinking a little instead); then it goes too.
    private func alertsPage(_ alerts: [TopicAlert], extras: Bool) -> some View {
        FirstFitting {
            if extras {
                page(alerts, stats: true, check: .wrapped)
                page(alerts, stats: false, check: .wrapped)
                page(alerts, stats: false, check: .compact)
            }
            page(alerts, stats: false, check: .none)
        }
    }
}

/// The large topic widgets' values, two to a row.
struct LargeTopicStats: View {
    let d: Display
    let graph: SeaGraph
    var feels = false
    var dew = true
    /// Values wrap onto a second line instead of shrinking or being cut off (larger-text pages, session 12).
    var wraps = false
    /// One value per line (the larger-text page that has them to itself).
    var oneColumn = false

    private var items: [(String, String, Color?)] {
        let w = d.waves, m = d.wind
        switch graph {
        case .waves:
            var out: [(String, String, Color?)] = []
            if let h = w?.swellHeightFeet { out.append(("Swell", "\(Fmt.num(h.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s \(w?.swellDirection ?? "")", nil)) }
            if let h = w?.windWaveHeightFeet { out.append(("Wind wv", "\(Fmt.num(h.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s \(w?.windWaveDirection ?? "")", nil)) }
            if let st = w?.steepness, st != "N/A" { out.append(("Steepness", st.replacingOccurrences(of: "_", with: " ").lowercased(), nil)) }
            if let mwd = w?.meanWaveDirection { out.append(("MWD", Fmt.compass(mwd.value), nil)) }
            if let sea = d.seaTempF { out.append(("Sea", "\(Fmt.num(sea.value))°F" + (SeaTempRisk(seaF: sea.value).map { " \($0.note)" } ?? ""), SeaColor.wtmp)) }
            return out
        case .wind:
            var out: [(String, String, Color?)] = []
            if let g = d.peakGust { out.append(("Peak gust", "\(Fmt.num(g.value)) kt \(Fmt.dayTime(g.time, relativeTo: d.date))", SeaColor.gst)) }
            if let p = d.seaForecast?.series("WSPD", from: d.date, to: d.date + seaFuture).max(by: { $0.value < $1.value }) {
                out.append(("Peak wind", "\(Fmt.num(p.value)) kt \(Fmt.dayTime(p.time, relativeTo: d.date))", SeaColor.wspd))
            }
            let p = m?.pressureHPa ?? w?.pressureHPa, t = m?.pressureTendency ?? w?.pressureTendency
            if let p { out.append(("PRES", Fmt.num(p.value) + (t.map { " " + ($0.value >= 0 ? "↑" : "↓") + Fmt.num(abs($0.value), 1) } ?? ""), nil)) }
            if let a = m?.airTempF ?? w?.airTempF { out.append(("Air", "\(Fmt.num(a.value))°F", SeaColor.atmp)) }
            return out
        case .weather:
            var out: [(String, String, Color?)] = []
            if let r = d.airRange { out.append(("Next 24 h", "\(Fmt.num(r.low))–\(Fmt.num(r.high))°F", nil)) }
            if let f = d.feelsLikeLow { out.append(("Feels like", "as low as \(Fmt.num(f.value))°F", Contrast.feelsLikeText)) }
            if let r = d.rainPeak { out.append(("Rain", "\(Fmt.num(r.value))% \(Fmt.dayTime(r.time, relativeTo: d.date))", SeaColor.rain)) }
            if let f = d.fogSpans.first { out.append(("Fog", "\(Fmt.dayTime(f.start, relativeTo: d.date))–\(Fmt.time(f.end))", nil)) }
            // "Feels 45 °F" now, then dew point beside it (session 8).
            if feels, let f = d.feelsLikeNow { out.append(("Feels", "\(Fmt.num(f.value)) °F", Contrast.feelsLikeText)) }
            if dew, let dp = m?.dewPointF ?? w?.dewPointF { out.append(("Dew", "\(Fmt.num(dp.value))°F", nil)) }
            if let t = d.thunderPeak { out.append(("Thunder", "\(Fmt.num(t.value))%", nil)) }
            return out
        }
    }

    var body: some View {
        let all = items
        if oneColumn {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(all.indices, id: \.self) { cell(all[$0]) }
            }
        } else {
            grid(all)
        }
    }

    private func grid(_ all: [(String, String, Color?)]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 2) {
            ForEach(Array(stride(from: 0, to: all.count, by: 2)), id: \.self) { i in
                GridRow {
                    cell(all[i])
                    if i + 1 < all.count { cell(all[i + 1]) } else { Color.clear.frame(height: 1) }
                }
            }
        }
        .opacity(graph == .wind ? (d.windStale ? 0.45 : 1) : graph == .waves ? (d.wavesStale ? 0.45 : 1) : 1)
    }

    private func cell(_ item: (String, String, Color?)) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(item.0).font(.caption2.weight(item.2 == nil ? .regular : .semibold)).foregroundStyle(item.2 ?? Contrast.secondary)
            Text(item.1).font(.caption.weight(.semibold))
        }
        .lineLimit(wraps ? nil : 1)
        .minimumScaleFactor(wraps ? 1 : 0.75)
        .fixedSize(horizontal: false, vertical: wraps)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The boat's gust levels and the forecast peak (large Sea Wind, user-approved, session 7):
/// "30 ft cruiser  REEF 18 · LOWER SAILS 27 · DANGER 34 kt" / "Forecast peak gust 35 kt → DANGER".
struct GustBlock: View {
    let d: Display
    let boat: Boat?
    /// The gust levels on a line of their own, wrapping (larger-text pages, session 12).
    var wraps = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: "sailboat.fill")
                if let boat {
                    Text(boat.title).fontWeight(.semibold)
                }
                if let boat, !wraps {
                    Text(GustLevel.limits(lengthFeet: boat.lengthFeet).map { "\($0.0.label) \(Fmt.num($0.1))" }.joined(separator: " · ") + " kt")
                        .foregroundStyle(Contrast.secondary)
                }
                if boat == nil {
                    Text("No boat set. Choose one in the app.").foregroundStyle(Contrast.secondary)
                }
            }
            .font(.caption)
            if let boat, wraps {
                Text(GustLevel.limits(lengthFeet: boat.lengthFeet).map { "\($0.0.label) \(Fmt.num($0.1))" }.joined(separator: " · ") + " kt")
                    .font(.caption).foregroundStyle(Contrast.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            if let g = d.peakGust {
                HStack(spacing: 3) {
                    Text("Forecast peak gust \(Fmt.num(g.value)) kt")
                    if let boat, let level = GustLevel(gustKnots: g.value, boat: boat) {
                        Text("→ \(level.label)").fontWeight(.bold).foregroundStyle(level == .danger ? .red : .orange)
                    }
                }
                .font(.caption2)
            }
        }
        .lineLimit(wraps ? 2 : 1)
        .minimumScaleFactor(wraps ? 1 : 0.75)
    }
}
