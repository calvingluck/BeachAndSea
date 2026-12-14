import SwiftUI
import TideKit

// Charts option 2 (user, December 13, 2026): Swift Charts stays on Apple; Android gets its own charts.
// Option A: drawn with SwiftUI paths, which SkipUI supports natively. This is TideUI's TideChart
// (Beach widget, medium and up): 24 h back and 24 h ahead, tide curve and area, −2 ft line, now line
// and dot, ▲ highs and ▼ lows, the run-up index on its own right-hand scale.

/// The numbers behind the chart, kept apart from the drawing so they can be tested and shared.
struct TideChartModel {
    let from: Date
    let to: Date
    let minY: Double
    let maxY: Double
    let tide: [TidePoint]
    let events: [TideEvent]
    let now: Date
    let nowHeight: Double?
    let runPoints: [BuoyReading]
    let runForecast: [BuoyReading]
    let runMax: Double
    let runTicks: [Double]
    let tideTicks: [Double]
    let hourTicks: [Date]

    init(_ d: StationSnapshot.Display) {
        let lo = d.date - 24 * 3600, hi = d.date + 24 * 3600
        now = d.date
        from = lo
        to = hi
        let all = (d.curve?.points ?? []).filter { $0.time >= lo && $0.time <= hi }
        // Every third 6-minute point (18 minutes), as on iOS.
        tide = all.indices.filter { $0 % 3 == 0 || $0 == all.count - 1 }.map { all[$0] }
        events = d.nextEvents.filter { $0.time <= hi }
        minY = min(-2.5, (all.map(\.height).min() ?? 0) - 0.5)
        maxY = (all.map(\.height).max() ?? 8) + 1
        nowHeight = d.height
        runPoints = (d.runUp?.points ?? []).filter { $0.time >= lo }
        runForecast = (d.runUp?.forecast ?? []).filter { $0.time <= hi }
        runMax = max(60, (((runPoints + runForecast).map(\.value).max() ?? 0) * 1.15 / 20).rounded(.up) * 20)
        runTicks = stride(from: 20.0, to: runMax + 0.1, by: runMax > 100 ? 50 : 20).map { $0 }
        tideTicks = Self.ticks(minY, maxY)
        // Every 6 hours on the clock (midnight, 6, noon, 6), like the iOS axis.
        var hours: [Date] = []
        let cal = Calendar.current
        var t = cal.dateInterval(of: .hour, for: lo)?.end ?? lo
        while t <= hi {
            if cal.component(.hour, from: t) % 6 == 0 { hours.append(t) }
            t += 3600
        }
        hourTicks = hours
    }

    /// Round tick values, about four across the range (Swift Charts' automatic count of 4).
    static func ticks(_ lo: Double, _ hi: Double) -> [Double] {
        let span = hi - lo
        guard span > 0 else { return [lo] }
        let raw = span / 3.5
        let mag = pow(10, floor(log10(raw)))
        let step = [1, 2, 5, 10].map { $0 * mag }.first { $0 >= raw } ?? raw
        var out: [Double] = []
        var v = (lo / step).rounded(.up) * step
        while v <= hi + 1e-9 { out.append(v + 0.0); v += step }  // + 0.0 turns −0 into 0 ("−0 ft")
        return out
    }

    /// The run-up index drawn on the tide's scale.
    func runY(_ v: Double) -> Double { minY + v / runMax * (maxY - minY) }
}

struct PathTideChart: View {
    let d: StationSnapshot.Display
    /// Room for the "8 ft" labels on the left, the run-up numbers on the right and the times below.
    var leftInset: CGFloat = 34
    var rightInset: CGFloat = 22
    var bottomInset: CGFloat = 16

    var body: some View {
        let m = TideChartModel(d)
        GeometryReader { geo in
            let plot = CGRect(x: leftInset, y: 6, width: max(1, geo.size.width - leftInset - (m.runPoints.isEmpty ? 4 : rightInset)),
                              height: max(1, geo.size.height - 6 - bottomInset))
            let x: (Date) -> CGFloat = { plot.minX + CGFloat($0.timeIntervalSince(m.from) / m.to.timeIntervalSince(m.from)) * plot.width }
            let y: (Double) -> CGFloat = { plot.maxY - CGFloat(($0 - m.minY) / (m.maxY - m.minY)) * plot.height }
            ZStack(alignment: .topLeading) {
                // Grid: tide ticks and the 6-hour marks.
                Path { p in
                    for v in m.tideTicks { p.move(to: CGPoint(x: plot.minX, y: y(v))); p.addLine(to: CGPoint(x: plot.maxX, y: y(v))) }
                    for t in m.hourTicks { p.move(to: CGPoint(x: x(t), y: plot.minY)); p.addLine(to: CGPoint(x: x(t), y: plot.maxY)) }
                }
                .stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)

                // Tide area and line.
                if let first = m.tide.first, let last = m.tide.last {
                    Path { p in
                        p.move(to: CGPoint(x: x(first.time), y: plot.maxY))
                        for pt in m.tide { p.addLine(to: CGPoint(x: x(pt.time), y: y(pt.height))) }
                        p.addLine(to: CGPoint(x: x(last.time), y: plot.maxY))
                        p.closeSubpath()
                    }
                    .fill(LinearGradient(colors: [Contrast.teal.opacity(0.5), Color.blue.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                    Path { p in
                        p.move(to: CGPoint(x: x(first.time), y: y(first.height)))
                        for pt in m.tide.dropFirst() { p.addLine(to: CGPoint(x: x(pt.time), y: y(pt.height))) }
                    }
                    .stroke(Contrast.teal, lineWidth: 1.5)
                }

                // −2 ft line (minus tide), dashed and labeled so it doesn't rely on its orange color.
                Path { p in
                    p.move(to: CGPoint(x: plot.minX, y: y(MinusTideFinder.defaultThreshold)))
                    p.addLine(to: CGPoint(x: plot.maxX, y: y(MinusTideFinder.defaultThreshold)))
                }
                .stroke(Color.orange.opacity(0.8), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                label("−2 ft", color: .orange, weight: .semibold)
                    .position(x: plot.maxX - 18, y: y(MinusTideFinder.defaultThreshold) - 7)

                // Now: a gray line and a dot at the current height.
                Path { p in
                    p.move(to: CGPoint(x: x(m.now), y: plot.minY))
                    p.addLine(to: CGPoint(x: x(m.now), y: plot.maxY))
                }
                .stroke(Color.gray.opacity(0.5), lineWidth: 0.75)
                if let h = m.nowHeight {
                    Circle().fill(Color.primary).frame(width: 6, height: 6).position(x: x(m.now), y: y(h))
                }

                // ▲ highs, ▼ lows: shape as well as color.
                ForEach(m.events.map { ("event-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, e in
                    Text(e.kind == .high ? "▲" : "▼")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(e.kind == .high ? Contrast.teal : Color.blue)
                        .position(x: x(e.time), y: y(e.height))
                }

                // Run-up index: solid measured, dashed forecast, ◆ at the latest value.
                if !m.runPoints.isEmpty {
                    Path { p in
                        for (i, r) in m.runPoints.enumerated() {
                            let pt = CGPoint(x: x(r.time), y: y(m.runY(r.value)))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(Contrast.runUp, lineWidth: 1.6)
                    Path { p in
                        for (i, r) in m.runForecast.enumerated() {
                            let pt = CGPoint(x: x(r.time), y: y(m.runY(r.value)))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(Contrast.runUp, style: StrokeStyle(lineWidth: 1.4, dash: [3, 2]))
                    if let last = m.runPoints.last {
                        Text("◆").font(.system(size: 8, weight: .bold)).foregroundStyle(Contrast.runUp)
                            .position(x: x(last.time), y: y(m.runY(last.value)))
                    }
                    ForEach(m.runTicks.map { ("run-\($0)", $0) }, id: \.0) { _, v in
                        label(Fmt.num(v), color: Contrast.runUp)
                            .position(x: plot.maxX + rightInset / 2, y: y(m.runY(v)))
                    }
                }

                // Scale: "8 ft" in teal ("ft" tells it apart from the run-up scale without color).
                ForEach(m.tideTicks.map { ("tide-\($0)", $0) }, id: \.0) { _, v in
                    label("\(Fmt.num(v)) ft", color: Contrast.teal)
                        .position(x: leftInset / 2, y: y(v))
                }
                // The curve is drawn from highs and lows only (no 6-minute predictions for this station).
                if d.tideIsInterpolated {
                    Text("interpolated from hi/lo").font(.system(size: 10)).foregroundStyle(Contrast.secondary)
                        .fixedSize()
                        .position(x: plot.maxX - 70 - (m.runPoints.isEmpty ? 0 : 6), y: plot.minY + 6)
                }
                // Times every 6 hours.
                ForEach(m.hourTicks.map { ("hour-\($0.timeIntervalSince1970)", $0) }, id: \.0) { _, t in
                    label(t.formatted(.dateTime.hour(.defaultDigits(amPM: .narrow))), color: Contrast.secondary)
                        .position(x: x(t), y: plot.maxY + bottomInset / 2 + 1)
                }
            }
            .accessibilityHidden(true)
        }
        // TalkBack and VoiceOver: the chart is one stop with the approved spoken summary. SkipUI has no
        // accessibilityElement(children:), so the drawing inside is hidden and the label goes on the frame.
        #if !os(Android)
        .accessibilityElement(children: .ignore)
        #endif
        .accessibilityLabel(Text(verbatim: Speech().tideChart(d)))  // SkipUI: a String label needs isEnabled:; Text works on both
    }

    private func label(_ s: String, color: Color, weight: Font.Weight = .regular) -> some View {
        Text(s).font(.system(size: 9, weight: weight)).foregroundStyle(color).lineLimit(1).fixedSize()
    }
}
