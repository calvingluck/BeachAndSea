import Accessibility
import SwiftUI
import TideKit

/// VoiceOver for the widgets: each widget is one stop that speaks the shared text from TideKit's
/// `Speech`, so VoiceOver, read-aloud, Siri and (later) Android all say the same thing. Widgets with a
/// graph also carry its data, so VoiceOver's Audio Graphs can play it as tones.
extension View {
    func spoken(_ text: @autoclosure @escaping () -> String) -> some View {
        modifier(SpokenLabel(text: text, chart: { nil as NoChart? }))
    }

    func spoken<C: AXChartDescriptorRepresentable>(_ text: @autoclosure @escaping () -> String,
                                                   chart: @autoclosure @escaping () -> C) -> some View {
        modifier(SpokenLabel(text: text, chart: { Optional(chart()) }))
    }
}

extension EnvironmentValues {
    /// Set when a widget layout is drawn into a picture (Apple TV Top Shelf cards): VoiceOver labels and chart
    /// descriptions are skipped, since a picture can't use them and building them costs memory there.
    @Entry public var drawsPicture = false
}

private struct NoChart: AXChartDescriptorRepresentable {
    func makeChartDescriptor() -> AXChartDescriptor {
        AXChartDescriptor(title: nil, summary: nil, xAxis: AXNumericDataAxisDescriptor(title: "", range: 0...1, gridlinePositions: []) { _ in "" },
                          yAxis: AXNumericDataAxisDescriptor(title: "", range: 0...1, gridlinePositions: []) { _ in "" }, additionalAxes: [], series: [])
    }
}

/// The label and chart are built only when the view is shown, not when it's drawn into a picture.
private struct SpokenLabel<C: AXChartDescriptorRepresentable>: ViewModifier {
    let text: () -> String
    let chart: () -> C?
    @Environment(\.drawsPicture) private var drawsPicture

    func body(content: Content) -> some View {
        if drawsPicture {
            content
        } else if let c = chart() {
            content.accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spoken: text()))
                .accessibilityChartDescriptor(c)
        } else {
            content.accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spoken: text()))
        }
    }
}

/// Times on the charts' x axis are hours from now (−6 … +30 for the tide, −24 … +24 for the sea).
private func hoursAxis(_ range: ClosedRange<Double>, now: Date, speech: Speech) -> AXNumericDataAxisDescriptor {
    AXNumericDataAxisDescriptor(title: "Time", range: range, gridlinePositions: [0]) { h in
        h.rounded() == 0 ? "now" : speech.clock(now + h * 3600)
    }
}

private func points(_ readings: [BuoyReading], now: Date) -> [AXDataPoint] {
    readings.map { AXDataPoint(x: $0.time.timeIntervalSince(now) / 3600, y: $0.value) }
}

struct TideChartDescriptor: AXChartDescriptorRepresentable {
    let d: Display

    func makeChartDescriptor() -> AXChartDescriptor {
        let speech = Speech()
        let from = d.date - 6 * 3600, to = d.date + 30 * 3600
        let pts = (d.curve?.points ?? []).filter { $0.time >= from && $0.time <= to }
        let heights = pts.map(\.height)
        let lo = min(heights.min() ?? 0, -2), hi = max(heights.max() ?? 1, lo + 1)
        let series = AXDataSeriesDescriptor(name: "Tide height", isContinuous: true,
                                            dataPoints: pts.map { AXDataPoint(x: $0.time.timeIntervalSince(d.date) / 3600, y: $0.height) })
        return AXChartDescriptor(title: "Tide chart", summary: speech.tideChart(d),
                                 xAxis: hoursAxis(-6...30, now: d.date, speech: speech),
                                 yAxis: AXNumericDataAxisDescriptor(title: "Height in feet", range: lo...hi, gridlinePositions: [0]) { speech.feet($0) },
                                 additionalAxes: [], series: [series])
    }
}

/// One Sea graph: the main quantity, measured then forecast (the periods and pressure on the
/// graph's right-hand scale are in the spoken summary instead, since an audio graph has one scale).
struct SeaChartDescriptor: AXChartDescriptorRepresentable {
    let d: Display
    let graph: SeaGraph
    var airOnly = false
    var boat: Boat? = nil

    func makeChartDescriptor() -> AXChartDescriptor {
        let speech = Speech()
        let from = d.date - 24 * 3600, to = d.date + 24 * 3600
        func past(_ obs: BuoyObservations?, _ key: String) -> [BuoyReading] {
            (obs?.series(key) ?? []).filter { $0.time >= from && $0.time <= d.date }
        }
        func future(_ key: String) -> [BuoyReading] { d.seaForecast?.series(key, from: d.date, to: to) ?? [] }

        var series: [(String, [BuoyReading])] = []
        let (title, unit): (String, String)
        switch graph {
        case .waves:
            (title, unit) = ("Wave height", "feet")
            series = [("Wave height, measured", past(d.waves, "WVHT")), ("Wave height, forecast", future("WVHT"))]
        case .wind:
            (title, unit) = ("Wind", "knots")
            series = [("Wind speed, measured", past(d.wind, "WSPD")), ("Wind gust, measured", past(d.wind, "GST")),
                      ("Wind speed, forecast", future("WSPD")), ("Wind gust, forecast", future("GST"))]
        case .weather:
            (title, unit) = (airOnly ? "Air temperature" : "Temperature", "degrees")
            let air = past(d.wind?.airTempF != nil ? d.wind : d.waves, "ATMP")
            series = [("Air temperature, measured", air), ("Air temperature, forecast", future("ATMP"))]
            if !airOnly { series.append(("Sea temperature, measured", past(d.waves?.waterTempF != nil ? d.waves : d.wind, "WTMP"))) }
        }
        series = series.filter { !$0.1.isEmpty }
        let values = series.flatMap { $0.1.map(\.value) }
        let lo = graph == .weather ? (values.min() ?? 0) - 1 : 0
        let hi = max((values.max() ?? 1) + (graph == .weather ? 1 : 0), lo + 1)
        return AXChartDescriptor(
            title: "\(title) chart, 24 hours measured and 24 hours forecast",
            summary: speech.graph(graph, d, boat: boat, airOnly: airOnly),
            xAxis: hoursAxis(-24...24, now: d.date, speech: speech),
            yAxis: AXNumericDataAxisDescriptor(title: "\(title) in \(unit)", range: lo...hi, gridlinePositions: []) { "\(Int($0.rounded())) \(unit)" },
            additionalAxes: [],
            series: series.map { AXDataSeriesDescriptor(name: $0.0, isContinuous: true, dataPoints: points($0.1, now: d.date)) })
    }
}
