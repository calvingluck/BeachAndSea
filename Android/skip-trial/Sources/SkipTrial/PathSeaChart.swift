import SwiftUI
import TideKit

// Charts option A on Android: TideUI's SeaChart (medium widgets and up) drawn with SwiftUI paths.
// 24 h measured (solid) then 24 h forecast (dashed steps), lines told apart by shape markers as well as
// color, a second scale on the right, wind arrows, chance-of-rain bars, past rain and fog bands.

/// TideUI's SeaColor (Sea graph line colors).
enum SeaColor {
    static let wvht = Contrast.teal, dpd = Color.indigo, apd = Color.purple.opacity(0.7)
    static let wspd = Color.cyan, gst = Color.orange, wspd10 = Color.blue.opacity(0.6), wspd20 = Color.mint.opacity(0.7)
    static let wtmp = Color.blue, atmp = Color.orange, pres = Color.gray
    static let feel = Contrast.feelsLike, rain = Contrast.rain
}

/// TideUI's SeaLine: one quantity, measured then forecast.
struct SeaLine: Identifiable {
    let id: String
    let color: Color
    let measured: [BuoyReading]
    let forecast: [BuoyReading]
    var right = false
    var area = false
    var width: CGFloat = 1.5
    var dash: [CGFloat] = []
    /// Shape drawn every 6 hours along the line ("○", "▲", "▼"; iOS: circle, triangle.fill, arrowtriangle.down.fill).
    var marker: String? = nil
    var forecastDash: [CGFloat] = [3, 2]
}

/// The numbers behind one Sea graph, apart from the drawing.
struct SeaChartModel {
    let graph: SeaGraph
    let from: Date
    let to: Date
    let now: Date
    let lines: [SeaLine]
    let lMin: Double
    let lMax: Double
    let rMin: Double
    let rMax: Double
    let hasRight: Bool
    let arrows: [BuoyReading]
    let pop: [BuoyReading]
    let popPeak: BuoyReading?
    let fog: [(start: Date, end: Date)]
    let pastFog: [(start: Date, end: Date)]
    let pastRain: [(start: Date, end: Date)]
    let leftTicks: [Double]
    let hourTicks: [Date]

    init(_ d: StationSnapshot.Display, graph: SeaGraph) {
        self.graph = graph
        let lo = d.date - 24 * 3600, hi = d.date + 24 * 3600
        from = lo; to = hi; now = d.date
        func measured(_ obs: BuoyObservations?, _ key: String) -> [BuoyReading] {
            (obs?.series(key) ?? []).filter { $0.time >= lo && $0.time <= d.date }
        }
        func forecast(_ key: String) -> [BuoyReading] { d.seaForecast?.series(key, from: d.date, to: hi) ?? [] }
        func either(_ key: String, prefer first: BuoyObservations?, _ second: BuoyObservations?) -> [BuoyReading] {
            let a = measured(first, key)
            return a.isEmpty ? measured(second, key) : a
        }
        let ls: [SeaLine]
        switch graph {
        case .waves:
            ls = [SeaLine(id: "WVHT", color: SeaColor.wvht, measured: measured(d.waves, "WVHT"), forecast: forecast("WVHT"), area: true),
                  SeaLine(id: "DPD", color: SeaColor.dpd, measured: measured(d.waves, "DPD"), forecast: forecast("DPD"), right: true, width: 1.2, marker: "○"),
                  SeaLine(id: "APD", color: SeaColor.apd, measured: measured(d.waves, "APD"), forecast: [], right: true, width: 1, dash: [1, 2])]
        case .wind:
            ls = [SeaLine(id: "WSPD", color: SeaColor.wspd, measured: measured(d.wind, "WSPD"), forecast: forecast("WSPD"), area: true),
                  SeaLine(id: "GST", color: SeaColor.gst, measured: measured(d.wind, "GST"), forecast: forecast("GST"), width: 1.2, marker: "▲"),
                  SeaLine(id: "WSPD10M", color: SeaColor.wspd10, measured: measured(d.wind, "WSPD10"), forecast: [], width: 0.8, dash: [1, 2]),
                  SeaLine(id: "WSPD20M", color: SeaColor.wspd20, measured: measured(d.wind, "WSPD20"), forecast: [], width: 0.8, dash: [1, 2])]
        case .weather:
            ls = [SeaLine(id: "WTMP", color: SeaColor.wtmp, measured: either("WTMP", prefer: d.waves, d.wind), forecast: []),
                  SeaLine(id: "ATMP", color: SeaColor.atmp, measured: either("ATMP", prefer: d.wind, d.waves), forecast: forecast("ATMP"), marker: "○"),
                  SeaLine(id: "FEEL", color: SeaColor.feel, measured: d.feelsLikePast.filter { $0.time >= lo && $0.time <= d.date }, forecast: forecast("FEEL"),
                          width: 1.2, marker: "▼", forecastDash: [4, 1.5, 1, 1.5]),
                  SeaLine(id: "PRES", color: SeaColor.pres, measured: either("PRES", prefer: d.wind, d.waves), forecast: forecast("PRES"), right: true, width: 1, dash: [1, 2])]
        }
        lines = ls
        let leftValues = ls.filter { !$0.right }.flatMap { $0.measured + $0.forecast }.map(\.value)
        let rightValues = ls.filter(\.right).flatMap { $0.measured + $0.forecast }.map(\.value)
        hasRight = !rightValues.isEmpty
        let floorZero = graph != .weather
        var a = floorZero ? 0 : (leftValues.min() ?? 0) - 1
        var b = (leftValues.max() ?? 1) + (floorZero ? 0 : 1)
        if graph != .weather { b *= graph == .wind ? 1.3 : 1.1 }  // room for the wind arrows
        if b - a < 1 { b = a + 1 }
        a = min(a, b - 1)
        lMin = a; lMax = b
        rMin = (rightValues.min() ?? 0) - (graph == .weather ? 1 : 0)
        rMax = (rightValues.max() ?? 1) + (graph == .weather ? 1 : 0)

        // Wind direction arrows (pointing downwind) every 6 hours along the top.
        var arr: [BuoyReading] = []
        if graph == .wind {
            let past = measured(d.wind, "WDIR"), future = forecast("WDIR")
            var t = lo + 3 * 3600
            while t < hi {
                let src = t <= d.date ? past : future
                if let near = src.min(by: { abs($0.time.timeIntervalSince(t)) < abs($1.time.timeIntervalSince(t)) }),
                   abs(near.time.timeIntervalSince(t)) < 3 * 3600 {
                    arr.append(.init(value: near.value, time: t))
                }
                t += 6 * 3600
            }
        }
        arrows = arr
        let wx = graph == .weather
        let p = wx ? forecast("POP").filter { $0.value > 0 } : []
        pop = p
        popPeak = p.max { $0.value < $1.value }
        fog = wx ? d.fogSpans.map { (start: $0.start, end: $0.end) } : []
        pastFog = wx ? d.pastFogSpans : []
        pastRain = wx ? d.pastRainSpans : []
        leftTicks = Self.ticks(a, b)
        var hours: [Date] = []
        let cal = Calendar.current
        var t = cal.dateInterval(of: .hour, for: lo)?.end ?? lo
        while t <= hi {
            if cal.component(.hour, from: t) % 12 == 0 { hours.append(t) }
            t += 3600
        }
        hourTicks = hours
    }

    /// A right-scale value drawn on the left scale.
    func scale(_ r: Double) -> Double {
        rMax - rMin < 0.001 ? (lMin + lMax) / 2 : lMin + (r - rMin) / (rMax - rMin) * (lMax - lMin)
    }
    /// The right-scale value at a left-scale position (the right numbers sit beside the left ticks, as on iOS).
    func unscale(_ y: Double) -> Double { rMin + (y - lMin) / (lMax - lMin) * (rMax - rMin) }
    func y(_ l: SeaLine, _ v: Double) -> Double { l.right ? scale(v) : v }

    /// One point every 6 hours along a line (measured, then forecast) for its shape marker.
    func markerPoints(_ l: SeaLine) -> [BuoyReading] {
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

    /// About three round values (Swift Charts' automatic count of 3).
    static func ticks(_ lo: Double, _ hi: Double) -> [Double] {
        let span = hi - lo
        guard span > 0 else { return [lo] }
        let raw = span / 2.5
        let mag = pow(10, floor(log10(raw)))
        let step = [1, 2, 5, 10].map { $0 * mag }.first { $0 >= raw } ?? raw
        var out: [Double] = []
        var v = (lo / step).rounded(.up) * step
        while v <= hi + 1e-9 { out.append(v + 0.0); v += step }
        return out
    }
}

struct PathSeaChart: View {
    let d: StationSnapshot.Display
    let graph: SeaGraph
    var leftInset: CGFloat = 24
    var rightInset: CGFloat = 32
    var bottomInset: CGFloat = 16

    var body: some View {
        let m = SeaChartModel(d, graph: graph)
        GeometryReader { geo in
            let plot = CGRect(x: leftInset, y: 4, width: max(1, geo.size.width - leftInset - rightInset),
                              height: max(1, geo.size.height - 4 - bottomInset))
            let x: (Date) -> CGFloat = { plot.minX + CGFloat($0.timeIntervalSince(m.from) / m.to.timeIntervalSince(m.from)) * plot.width }
            let y: (Double) -> CGFloat = { plot.maxY - CGFloat(($0 - m.lMin) / (m.lMax - m.lMin)) * plot.height }
            let band = (m.lMax - m.lMin)
            ZStack(alignment: .topLeading) {
                Path { p in
                    for v in m.leftTicks { p.move(to: CGPoint(x: plot.minX, y: y(v))); p.addLine(to: CGPoint(x: plot.maxX, y: y(v))) }
                    for t in m.hourTicks { p.move(to: CGPoint(x: x(t), y: plot.minY)); p.addLine(to: CGPoint(x: x(t), y: plot.maxY)) }
                }
                .stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)

                // Chance of rain: bars from the bottom, 0–100% over the lowest 38%, the peak labeled from 20%.
                ForEach(m.pop.map { ("pop-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, p in
                    let top = y(m.lMin + band * 0.38 * p.value / 100)
                    Path { path in
                        path.addRect(CGRect(x: x(p.time + 300), y: top, width: max(0.5, x(p.time + 3300) - x(p.time + 300)), height: plot.maxY - top))
                    }
                    .fill(SeaColor.rain.opacity(0.4))
                    if p.time == m.popPeak?.time, p.value >= 20 {
                        tick("\(Fmt.num(p.value))%", SeaColor.rain, bold: true).position(x: x(p.time + 1800), y: top - 6)
                    }
                }
                // Past rain from the airport station: a thin strip along the bottom.
                ForEach(m.pastRain.enumerated().map { ("rain-\($0.offset)", $0.offset, $0.element) }, id: \.0) { _, i, r in
                    Path { path in
                        path.addRect(CGRect(x: x(r.start), y: y(m.lMin + band * 0.06), width: max(0.5, x(r.end) - x(r.start)), height: plot.maxY - y(m.lMin + band * 0.06)))
                    }
                    .fill(SeaColor.rain.opacity(0.75))
                    if i == 0 { tick("rain", SeaColor.rain, bold: true).position(x: x(r.start) + 10, y: y(m.lMin + band * 0.06) - 6) }
                }
                // Fog: the same band along the top, past and forecast.
                ForEach((m.pastFog.map { ($0, true) } + m.fog.map { ($0, false) }).enumerated().map { ("fog-\($0.offset)", $0.element.0, $0.element.1) }, id: \.0) { _, f, past in
                    let top = y(m.lMax), bottom = y(m.lMax - band * 0.14)
                    Path { path in path.addRect(CGRect(x: x(f.start), y: top, width: max(0.5, x(f.end) - x(f.start)), height: bottom - top)) }
                        .fill(Color.gray.opacity(0.3))
                    if !past || f.end.timeIntervalSince(f.start) >= 2 * 3600 {
                        tick("≡ fog", Contrast.secondary, bold: true).position(x: (x(f.start) + x(f.end)) / 2, y: (top + bottom) / 2)
                    }
                }

                ForEach(m.lines) { l in
                    if l.area, let first = l.measured.first, let last = l.measured.last {
                        Path { p in
                            p.move(to: CGPoint(x: x(first.time), y: plot.maxY))
                            for r in l.measured { p.addLine(to: CGPoint(x: x(r.time), y: y(r.value))) }
                            p.addLine(to: CGPoint(x: x(last.time), y: plot.maxY))
                            p.closeSubpath()
                        }
                        .fill(l.color.opacity(0.27))
                    }
                    Path { p in
                        for (i, r) in l.measured.enumerated() {
                            let pt = CGPoint(x: x(r.time), y: y(m.y(l, r.value)))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(l.color, style: StrokeStyle(lineWidth: l.width, dash: l.dash))
                    // Forecast as steps (Swift Charts' .stepEnd): each value holds until the next.
                    Path { p in
                        for (i, r) in l.forecast.enumerated() {
                            let pt = CGPoint(x: x(r.time), y: y(m.y(l, r.value)))
                            if i == 0 { p.move(to: pt) } else {
                                p.addLine(to: CGPoint(x: pt.x, y: y(m.y(l, l.forecast[i - 1].value))))
                                p.addLine(to: pt)
                            }
                        }
                    }
                    .stroke(l.color, style: StrokeStyle(lineWidth: l.width, dash: l.forecastDash))
                    if let marker = l.marker {
                        ForEach(m.markerPoints(l).map { ("\(l.id)-m-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, r in
                            Text(marker).font(.system(size: 6, weight: .bold)).foregroundStyle(l.color)
                                .position(x: x(r.time), y: y(m.y(l, r.value)))
                        }
                    }
                }

                // Wind direction arrows, pointing downwind.
                ForEach(m.arrows.map { ("arrow-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, a in
                    Text("↑").font(.system(size: 9, weight: .bold)).foregroundStyle(Contrast.secondary)
                        .rotationEffect(.degrees(a.value + 180))
                        .position(x: x(a.time), y: y(m.lMax - band * 0.08))
                }

                Path { p in
                    p.move(to: CGPoint(x: x(m.now), y: plot.minY))
                    p.addLine(to: CGPoint(x: x(m.now), y: plot.maxY))
                }
                .stroke(Color.gray.opacity(0.6), lineWidth: 0.75)

                // Scales: left in the main unit, right (periods, pressure) beside the same grid lines.
                ForEach(m.leftTicks.map { ("l-\($0)", $0) }, id: \.0) { _, v in
                    tick(Fmt.num(v), Color.primary).position(x: leftInset / 2, y: y(v))
                    if m.hasRight {
                        tick(Fmt.num(m.unscale(v)), Contrast.secondary).position(x: plot.maxX + rightInset / 2 + 2, y: y(v))
                    }
                }
                ForEach(m.hourTicks.map { ("h-\($0.timeIntervalSince1970)", $0) }, id: \.0) { _, t in
                    tick(t.formatted(.dateTime.hour(.defaultDigits(amPM: .narrow))), Contrast.secondary)
                        .position(x: x(t), y: plot.maxY + bottomInset / 2 + 1)
                }
            }
            .accessibilityHidden(true)
        }
        #if !os(Android)
        .accessibilityElement(children: .ignore)
        #endif
        // The approved spoken graph summary (the same as VoiceOver's audio-graph summary).
        .accessibilityLabel(Text(verbatim: Speech().graph(graph, d, boat: nil)))
    }

    private func tick(_ s: String, _ color: Color, bold: Bool = false) -> some View {
        Text(s).font(.system(size: 8, weight: bold ? .bold : .regular)).foregroundStyle(color).lineLimit(1).fixedSize()
    }
}
