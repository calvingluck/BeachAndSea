import Charts
import SwiftUI
import TideKit

/// What a small or medium Sea widget graphs (chosen in Edit Widget). Large sizes show all three.
// SeaGraph (waves, wind, weather) lives in TideKit, shared with the spoken summaries.

/// Line colors, shared by the graphs and the colored labels that replace a legend.
enum SeaColor {
    static let wvht = Contrast.teal, dpd = Color.indigo, apd = Color.purple.opacity(0.7)
    static let wspd = Color.cyan, gst = Color.orange, wspd10 = Color.blue.opacity(0.6), wspd20 = Color.mint.opacity(0.7)
    static let wtmp = Color.blue, atmp = Color.orange, pres = Color.gray
    static let feel = Contrast.feelsLike, rain = Contrast.rain, ratio = Contrast.ratio, runUp = Contrast.runUp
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
        SeaPageView(d: d, size: .small, pages: pager.isDisabled ? [.normal] : WidgetPlan.sea(graph: graph, size: .small, type: typeSize), boat: boat, pager: pager) { content }
            .dynamicTypeSize(...WidgetSize.small.textCeiling)
            .spoken(Speech().graph(graph, d, boat: boat, airOnly: graph == .weather, small: true), chart: SeaChartDescriptor(d: d, graph: graph, airOnly: graph == .weather, boat: boat))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState, compact: true) }
            }
            SeaSourceLabel(d: d, graph: graph)
            SeaHeadline(d: d, graph: graph, compact: true)
            SeaChart(d: d, graph: graph, axes: false)
                .frame(maxHeight: .infinity)
            BoatLine(d: d, boat: boat, compact: true, title: graph.title)
        }
        .monospacedDigit()
        .lineLimit(1)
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
        SeaPageView(d: d, size: .medium, pages: pager.isDisabled ? [.normal] : WidgetPlan.sea(graph: graph, size: .medium, type: typeSize), boat: boat, pager: pager) { content }
            .dynamicTypeSize(...WidgetSize.medium.textCeiling)
            .spoken(Speech().graph(graph, d, boat: boat), chart: SeaChartDescriptor(d: d, graph: graph, boat: boat))
    }

    private var content: some View {
        // At 100% text: alerts on two lines if the chart keeps its height, else "+N"; then shrink to fit.
        // Two lines of alerts only where they fit at full size; otherwise "+N" (then shrink, at 100%).
        FirstFitting {
            layout(twoLines: true)
            FitOrShrink(shrink: typeSize <= .large) { layout(twoLines: false) } fallback: { layout(twoLines: false) }
        }
    }

    private func layout(twoLines: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                SeaSourceLabel(d: d, graph: graph)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState) }
            }
            HStack(alignment: .top, spacing: 8) {
                SeaChart(d: d, graph: graph, axes: true)
                    .frame(minWidth: 120, maxWidth: .infinity, minHeight: 58, maxHeight: .infinity)
                ViewThatFits(in: .vertical) {
                    // Option 0 has the forecast key; then fewer and fewer values without it.
                    let n = SeaStats(d: d, graph: graph).items.count
                    ForEach(Array(stride(from: n + 1, through: 2, by: -1)), id: \.self) { c in
                        SeaStats(d: d, graph: graph, count: min(c, n), showKey: c > n)
                    }
                }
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
        SeaPageView(d: d, size: .extraLarge, pages: pager.isDisabled ? [.normal] : WidgetPlan.sea(graph: nil, size: .extraLarge, type: typeSize), boat: boat, pager: pager) { content }
            .dynamicTypeSize(...WidgetSize.extraLarge.textCeiling)
            .spoken(Speech().seaWidget(d, boat: boat), chart: SeaChartDescriptor(d: d, graph: .waves, boat: boat))
    }

    private var content: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(d.stationName).font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    RoughBadge(sea: d.seaState)
                }
                ForEach(SeaGraph.allCases, id: \.self) { g in
                    VStack(alignment: .leading, spacing: 1) {
                        SeaHeadline(d: d, graph: g, compact: false)
                        if g == .waves {
                            WavesWithLanes(d: d, tight: true).frame(maxHeight: .infinity).layoutPriority(1)
                        } else {
                            SeaChart(d: d, graph: g, axes: true)
                                .frame(maxHeight: .infinity)
                        }
                    }
                }
                SeaKey()
            }
            .frame(maxWidth: .infinity)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                BuoyPanel(d: d)
                Divider()
                BoatBlock(d: d, boat: boat, detailed: true)
                Spacer(minLength: 0)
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
    var body: some View {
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

    var body: some View {
        switch graph {
        case .waves: BuoySourceLabel(station: d.waveStation, time: d.waveTime, now: d.date)
        case .wind: BuoySourceLabel(station: d.windStation, time: d.windTime, now: d.date)
        case .weather:
            let obs = d.wind?.airTempF != nil ? (d.windStation, d.wind?.airTempF?.time) : (d.waveStation, d.waves?.airTempF?.time)
            BuoySourceLabel(station: obs.0, time: obs.1, now: d.date)
        }
    }
}

/// The current values in one line above a graph.
struct SeaHeadline: View {
    let d: Display
    let graph: SeaGraph
    let compact: Bool

    var body: some View {
        // "Feels" is the first to go when the line is too long (it's also in the graph and the stats).
        ViewThatFits(in: .horizontal) {
            line(feels: true)
            line(feels: false)
        }
        .opacity(stale ? 0.45 : 1)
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
            // Session 7: the ratio and the run-up index (their lanes are on the large widget only).
            if d.seaState.ratio != nil {
                out.append(Item(view: AnyView(Text("Ratio \(d.ratioText)").font(.caption.weight(d.seaState.isRough ? .bold : .medium))
                    .foregroundStyle(d.seaState.isRough ? .red : .secondary).lineLimit(1).minimumScaleFactor(0.75)), rank: 1))
            }
            if d.runUp?.latest != nil { out.append(Item(view: AnyView(RunUpLine(d: d)), rank: 1, wide: true)) }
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

// MARK: - Topic line

/// The medium Sea widgets' bottom line: the graph's name, a status word only when there's a danger, then
/// that topic's alerts; with none, the topic's forecast peak (user-approved, session 6).
struct TopicLine: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    /// Alerts may continue on a second line.
    var twoLines = false

    private struct Word { let text: String; let color: Color }

    private var word: Word? {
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
    private var detail: String? {
        switch graph {
        case .waves:
            return d.boatGuide.map { "need ≥\(Fmt.num($0.minimumLengthFeet))ft" }
        case .wind:
            return d.peakGust.map { "peak G \(Fmt.num($0.value)) kt \(Fmt.time($0.time))" }
        case .weather:
            if let h = d.peakHeatIndex, HeatLevel(heatIndexF: h.value) != nil {
                return "heat index \(Fmt.num(h.value))°F \(Fmt.time(h.time))"
            }
            // "next 24 h 54–57°F · rain 80% · fog" (session 7).
            var parts = d.airRange.map { ["next 24 h \(Fmt.num($0.low))–\(Fmt.num($0.high))°F"] } ?? []
            if let r = d.rainPeak { parts.append("rain \(Fmt.num(r.value))%") }
            if !d.fogSpans.isEmpty { parts.append("fog") }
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
        .font(.caption.weight(.medium))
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
                        Text("Forecast peak WVHT \(Fmt.num(peak.value, 1))ft \(Fmt.dayTime(peak.time, relativeTo: d.date))")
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
            .lineLimit(1)
            .minimumScaleFactor(0.75)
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
             // Pressure forecast from NOAA's GFS model (session 7).
             SeaLine(id: "PRES", color: SeaColor.pres, measured: either("PRES", prefer: d.wind, d.waves), forecast: forecast("PRES"), right: true, width: 1, dash: [1, 2])]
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
        guard graph == .wind else { return [] }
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
        if graph != .weather { lMax *= graph == .wind ? 1.3 : 1.1 }  // room for the wind arrows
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
                if axes { AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .narrow))) }
            }
        }
        .chartYAxis {
            if axes {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                    AxisValueLabel {
                        if let y = v.as(Double.self) { Text(Fmt.num(y)).frame(width: 18, alignment: .trailing) }
                    }
                }
                // Same width on the right even without a second scale, so stacked graphs line up.
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in
                    AxisValueLabel {
                        if let y = v.as(Double.self) {
                            Text(rightValues.isEmpty ? "" : Fmt.num(unscale(y))).foregroundStyle(Contrast.secondary).minimumScaleFactor(0.7).frame(width: 28, alignment: .leading)
                        }
                    }
                }
            }
        }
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
    let color: Color

    func body(content: Content) -> some View {
        content
            .chartXScale(domain: (d.date - seaPast)...(d.date + seaFuture))
            .chartLegend(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 12)) { _ in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: ticks) { v in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel {
                        if let y = v.as(Double.self) { Text(label(y)).foregroundStyle(color).frame(width: 18, alignment: .trailing) }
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
        .modifier(LaneAxes(d: d, ticks: [2], label: { Fmt.num($0) }, color: .red))
        .overlay(alignment: .topLeading) {
            Text("■ DPD÷WVHT \(d.ratioText) · rough below 2").font(.system(size: 9, weight: .semibold)).foregroundStyle(SeaColor.ratio)
                .padding(.leading, 24).lineLimit(1).minimumScaleFactor(0.7)
        }
        .opacity(d.wavesStale ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

/// The run-up index from the buoy: solid to "now" with a ◆, nothing after (there's no forecast).
struct RunUpLane: View {
    let d: Display

    var body: some View {
        let run = d.runUp
        let pts = (run?.points ?? []).filter { $0.time >= d.date - seaPast }
        let fc = run?.forecast ?? []
        let top = max(60, (((pts + fc).map(\.value).max() ?? 0) * 1.15 / 20).rounded(.up) * 20)
        Chart {
            ForEach(pts, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Run-up", p.value), series: .value("Series", "measured"))
                    .foregroundStyle(SeaColor.runUp).lineStyle(StrokeStyle(lineWidth: 1.4))
            }
            ForEach(fc, id: \.time) { p in
                LineMark(x: .value("Time", p.time), y: .value("Run-up", p.value), series: .value("Series", "forecast"))
                    .foregroundStyle(SeaColor.runUp).lineStyle(StrokeStyle(lineWidth: 1.3, dash: [3, 2]))
            }
            if let last = pts.last {
                PointMark(x: .value("Time", last.time), y: .value("Run-up", last.value))
                    .symbol { Image(systemName: "diamond.fill").font(.system(size: 7, weight: .bold)).foregroundStyle(SeaColor.runUp) }
            }
            RuleMark(x: .value("Now", d.date)).foregroundStyle(Color.gray.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 0.75))
        }
        .chartYScale(domain: 0...top)
        .modifier(LaneAxes(d: d, ticks: [top / 2], label: { Fmt.num($0) }, color: SeaColor.runUp))
        .overlay(alignment: .topLeading) {
            Text("◆ Run-up \(run?.latest.map { Fmt.num($0.value) + (run?.isRising == true ? "↑ " : " ") } ?? "")\(run.map { $0.source == .swell ? "(swell, exp.)" : "(whole sea, exp.)" } ?? "(exp.)")")
                .font(.system(size: 9, weight: .semibold)).foregroundStyle(SeaColor.runUp)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.leading, 24)
        }
        .opacity(d.wavesStale ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

/// The waves graph with its two lanes (large sizes). `tight`: the combined Sea widgets, which also
/// fit the wind and weather graphs.
struct WavesWithLanes: View {
    let d: Display
    var tight = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            SeaChart(d: d, graph: .waves, axes: true).frame(minHeight: tight ? 46 : 70, maxHeight: .infinity)
            RatioLane(d: d).frame(height: tight ? 20 : 26)
            RunUpLane(d: d).frame(height: tight ? 22 : 28)
        }
    }
}

/// "▮ rain 80% 21:00  ≡ fog 02–08" (medium Weather, session 7).
struct RainFogLine: View {
    let d: Display

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let r = d.rainPeak {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("▮ rain").font(.caption2.weight(.semibold)).foregroundStyle(SeaColor.rain)
                    Text("\(Fmt.num(r.value))%").font(.caption.weight(.bold))
                    Text(Fmt.time(r.time)).font(.caption2).foregroundStyle(Contrast.secondary)
                }
            }
            if let f = d.fogSpans.first {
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
        SeaPageView(d: d, size: .large, pages: pager.isDisabled ? [.normal] : WidgetPlan.sea(graph: graph, size: .large, type: typeSize), boat: boat, pager: pager) {
            FitOrShrink(shrink: typeSize <= .large) { content } fallback: { content }
        }
        .dynamicTypeSize(...WidgetSize.large.textCeiling)
        .spoken(Speech().graph(graph, d, boat: boat), chart: SeaChartDescriptor(d: d, graph: graph, boat: boat))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.headline).lineLimit(1)
                SeaSourceLabel(d: d, graph: graph)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState) }
            }
            SeaHeadline(d: d, graph: graph, compact: false)
            if graph == .waves {
                WavesWithLanes(d: d).frame(maxHeight: .infinity)
            } else {
                SeaChart(d: d, graph: graph, axes: true).frame(maxHeight: .infinity)
            }
            LargeTopicStats(d: d, graph: graph)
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
            TopicLine(d: d, graph: graph, boat: boat, twoLines: true)
                .fixedSize(horizontal: false, vertical: true)
        }
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// The large topic widgets' values, two to a row.
struct LargeTopicStats: View {
    let d: Display
    let graph: SeaGraph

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
            if let dew = m?.dewPointF ?? w?.dewPointF { out.append(("Dew", "\(Fmt.num(dew.value))°F", nil)) }
            if let t = d.thunderPeak { out.append(("Thunder", "\(Fmt.num(t.value))%", nil)) }
            return out
        }
    }

    var body: some View {
        let all = items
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
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The boat's gust levels and the forecast peak (large Sea Wind, user-approved, session 7):
/// "30 ft cruiser  REEF 18 · LOWER SAILS 27 · DANGER 34 kt" / "Forecast peak gust 35 kt → DANGER".
struct GustBlock: View {
    let d: Display
    let boat: Boat?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: "sailboat.fill")
                if let boat {
                    Text(boat.title).fontWeight(.semibold)
                    Text(GustLevel.limits(lengthFeet: boat.lengthFeet).map { "\($0.0.label) \(Fmt.num($0.1))" }.joined(separator: " · ") + " kt")
                        .foregroundStyle(Contrast.secondary)
                } else {
                    Text("No boat set. Choose one in the app.").foregroundStyle(Contrast.secondary)
                }
            }
            .font(.caption)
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
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}
