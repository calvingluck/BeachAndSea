import Charts
import SwiftUI
import TideKit

/// What a small or medium Sea widget graphs (chosen in Edit Widget). Large sizes show all three.
public enum SeaGraph: String, CaseIterable, Sendable {
    case waves, wind, weather

    public var title: String {
        switch self {
        case .waves: "Waves"
        case .wind: "Wind"
        case .weather: "Weather"
        }
    }
}

/// Line colors, shared by the graphs and the colored labels that replace a legend.
enum SeaColor {
    static let wvht = Color.teal, dpd = Color.indigo, apd = Color.purple.opacity(0.7)
    static let wspd = Color.cyan, gst = Color.orange, wspd10 = Color.blue.opacity(0.6), wspd20 = Color.mint.opacity(0.7)
    static let wtmp = Color.blue, atmp = Color.orange, pres = Color.gray
}

/// Graph window: measured history to the left of "now", NWS forecast to the right.
let seaPast: TimeInterval = 24 * 3600
let seaFuture: TimeInterval = 24 * 3600

// MARK: - Small

public struct SmallSeaView: View {
    let d: Display
    let graph: SeaGraph
    let boat: Boat?
    public init(_ d: Display, graph: SeaGraph, boat: Boat?) {
        self.d = d
        self.graph = graph
        self.boat = boat
    }

    public var body: some View {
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
    public init(_ d: Display, graph: SeaGraph, boat: Boat?) {
        self.d = d
        self.graph = graph
        self.boat = boat
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                SeaSourceLabel(d: d, graph: graph)
                Spacer(minLength: 0)
                if graph == .waves { RoughBadge(sea: d.seaState) }
            }
            HStack(alignment: .top, spacing: 8) {
                SeaChart(d: d, graph: graph, axes: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                ViewThatFits(in: .vertical) {
                    SeaStats(d: d, graph: graph, rows: 5)
                    SeaStats(d: d, graph: graph, rows: 4)
                    SeaStats(d: d, graph: graph, rows: 3)
                }
                .frame(width: 118, alignment: .topLeading)
            }
            .frame(maxHeight: .infinity)
            BoatLine(d: d, boat: boat, compact: false, title: graph.title)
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
    public init(_ d: Display, boat: Boat?) {
        self.d = d
        self.boat = boat
    }

    public var body: some View {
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
                    SeaChart(d: d, graph: g, axes: true)
                        .frame(maxHeight: .infinity)
                }
            }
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
    public init(_ d: Display, boat: Boat?) {
        self.d = d
        self.boat = boat
    }

    public var body: some View {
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
                        SeaChart(d: d, graph: g, axes: true)
                            .frame(maxHeight: .infinity)
                    }
                }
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
        let w = d.waves, m = d.wind
        HStack(spacing: compact ? 5 : 8) {
            if !compact { Text(graph.title.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(.secondary) }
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
                if !compact { Stat(label: "Water", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°", emphasize: true, color: SeaColor.wtmp) }
                Stat(label: compact ? "Air temp" : "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: compact ? "°F" : "°", emphasize: true, color: SeaColor.atmp)
                if !compact { PressureStat(d: d, color: SeaColor.pres) }
            }
            Spacer(minLength: 0)
        }
        .opacity(stale ? 0.45 : 1)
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

/// Medium widget's right-hand column: the first `rows` lines, most important first.
struct SeaStats: View {
    let d: Display
    let graph: SeaGraph
    var rows = 5

    private var items: [AnyView] {
        let w = d.waves, m = d.wind
        switch graph {
        case .waves:
            var out = [
                AnyView(Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet ?? w?.waveHeightFeet?.value, 1), unit: "ft", emphasize: true, color: SeaColor.wvht)),
                AnyView(Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true, color: SeaColor.dpd)),
            ]
            if let apd = w?.averagePeriod { out.append(AnyView(Stat(label: "APD", value: Fmt.num(apd.value, 1), unit: "s", color: SeaColor.apd))) }
            if w?.windWaveHeightFeet != nil {
                out.append(AnyView(Stat(label: "Wind wv", value: "\(Fmt.num(w?.windWaveHeightFeet?.value, 1))ft \(Fmt.num(w?.windWavePeriod?.value))s",
                                        unit: (w?.steepness).map { $0 == "N/A" ? "" : $0.replacingOccurrences(of: "_", with: " ").lowercased() } ?? "")))
            }
            if w?.swellHeightFeet != nil {
                out.append(AnyView(Stat(label: "Swell", value: "\(Fmt.num(w?.swellHeightFeet?.value, 1))ft \(Fmt.num(w?.swellPeriod?.value))s", unit: w?.swellDirection ?? "")))
            }
            return out
        case .wind:
            return [
                AnyView(Stat(label: "WSPD", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt", emphasize: true, color: SeaColor.wspd)),
                AnyView(Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true, color: SeaColor.gst)),
                AnyView(Stat(label: "WDIR", value: Fmt.compass(m?.windDirection?.value).isEmpty ? "—" : Fmt.compass(m?.windDirection?.value),
                             unit: m?.windDirection.map { "\(Int($0.value))°T" } ?? "")),
                AnyView(Stat(label: "WSPD10M", value: Fmt.num(m?.windSpeed10mKnots?.value), unit: "kt", color: SeaColor.wspd10)),
                AnyView(Stat(label: "WSPD20M", value: Fmt.num(m?.windSpeed20mKnots?.value), unit: "kt", color: SeaColor.wspd20)),
            ]
        case .weather:
            return [
                AnyView(Stat(label: "Water", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.wtmp)),
                AnyView(Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°F", emphasize: true, color: SeaColor.atmp)),
                AnyView(PressureStat(d: d, color: SeaColor.pres)),
                AnyView(Stat(label: "WDIR", value: m?.windDirection.map { "\(Int($0.value))°T" } ?? "—")),
                AnyView(Stat(label: "Dew", value: Fmt.num((m?.dewPointF ?? w?.dewPointF)?.value), unit: "°F")),
            ]
        }
    }

    var body: some View {
        let shown = Array(items.prefix(rows))
        VStack(alignment: .leading, spacing: 2) {
            ForEach(shown.indices, id: \.self) { shown[$0] }
            Text("┄ forecast (NWS)").font(.system(size: 8)).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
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
            Text(title).fontWeight(.heavy).foregroundStyle(.secondary)
            if let g = d.boatGuide {
                if let boat {
                    let st = g.status(for: boat)
                    Text(st.label).fontWeight(.heavy).foregroundStyle(st.color)
                }
                if showNeed {
                    Text("\(boat == nil ? "if breaking " : "")need ≥\(Fmt.num(g.minimumLengthFeet))ft").foregroundStyle(.secondary)
                } else if boat == nil {
                    Text("need ≥\(Fmt.num(g.minimumLengthFeet))ft").foregroundStyle(.secondary)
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
                        Text(st.label).fontWeight(.heavy).foregroundStyle(st.color)
                    } else {
                        Text("No boat set. Choose one in the app.").foregroundStyle(.secondary)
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
             SeaLine(id: "DPD", color: SeaColor.dpd, measured: measured(d.waves, "DPD"), forecast: forecast("DPD"), right: true, width: 1.2),
             SeaLine(id: "APD", color: SeaColor.apd, measured: measured(d.waves, "APD"), forecast: [], right: true, width: 1)]
        case .wind:
            [SeaLine(id: "WSPD", color: SeaColor.wspd, measured: measured(d.wind, "WSPD"), forecast: forecast("WSPD"), area: true),
             SeaLine(id: "GST", color: SeaColor.gst, measured: measured(d.wind, "GST"), forecast: forecast("GST"), width: 1.2)]
                + (axes ? [SeaLine(id: "WSPD10M", color: SeaColor.wspd10, measured: measured(d.wind, "WSPD10"), forecast: [], width: 0.8),
                           SeaLine(id: "WSPD20M", color: SeaColor.wspd20, measured: measured(d.wind, "WSPD20"), forecast: [], width: 0.8)] : [])
        case .weather where !axes:
            // Small widget: air temperature only.
            [SeaLine(id: "ATMP", color: SeaColor.atmp, measured: either("ATMP", prefer: d.wind, d.waves), forecast: forecast("ATMP"), area: false)]
        case .weather:
            [SeaLine(id: "WTMP", color: SeaColor.wtmp, measured: either("WTMP", prefer: d.waves, d.wind), forecast: []),
             SeaLine(id: "ATMP", color: SeaColor.atmp, measured: either("ATMP", prefer: d.wind, d.waves), forecast: forecast("ATMP")),
             SeaLine(id: "PRES", color: SeaColor.pres, measured: either("PRES", prefer: d.wind, d.waves), forecast: [], right: true, width: 1)]
        }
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

        return Chart {
            ForEach(lines) { l in
                if l.area {
                    ForEach(l.measured, id: \.time) { p in
                        AreaMark(x: .value("Time", p.time), yStart: .value("Base", lMin), yEnd: .value("Value", p.value))
                            .foregroundStyle(l.color.opacity(0.18))
                    }
                }
                ForEach(l.measured, id: \.time) { p in
                    LineMark(x: .value("Time", p.time), y: .value("Value", yFor(l, p.value)), series: .value("Series", l.id + " measured"))
                        .foregroundStyle(l.color)
                        .lineStyle(StrokeStyle(lineWidth: l.width))
                }
                ForEach(l.forecast, id: \.time) { p in
                    LineMark(x: .value("Time", p.time), y: .value("Value", yFor(l, p.value)), series: .value("Series", l.id + " forecast"))
                        .foregroundStyle(l.color)
                        .lineStyle(StrokeStyle(lineWidth: l.width, dash: [3, 2]))
                        .interpolationMethod(.stepEnd)
                }
            }
            ForEach(arrows, id: \.time) { a in
                PointMark(x: .value("Time", a.time), y: .value("Value", arrowY))
                    .symbol {
                        Image(systemName: "arrow.up")
                            .font(.system(size: axes ? 8 : 7, weight: .bold))
                            .rotationEffect(.degrees(a.value + 180))
                            .foregroundStyle(.secondary)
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
                            Text(rightValues.isEmpty ? "" : Fmt.num(unscale(y))).foregroundStyle(.secondary).minimumScaleFactor(0.7).frame(width: 28, alignment: .leading)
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
            "ATMP": hist { 15 + 2 * sin($0 / 24 * .pi * 2) },
            "PRES": hist { 1018 - 3.8 * (1 - $0 / 24) },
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
            "temperature": [span(0, 6, 14), span(6, 12, 12), span(12, 24, 13)],
        ])
        return s
    }
}
