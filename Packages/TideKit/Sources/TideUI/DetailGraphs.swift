import SwiftUI
import Charts
import TideKit

/// The graph on a "Right now" detail screen (1.1): the widgets' own charts with a key in full names.
/// One VoiceOver stop, with the chart's audio graph where there is one.
public struct DetailGraph: View {
    public enum Kind: Sendable { case waves, wind, tide, seaTemperature }
    let d: StationSnapshot.Display
    let kind: Kind
    public init(_ d: StationSnapshot.Display, _ kind: Kind) { self.d = d; self.kind = kind }

    #if os(tvOS)
    private let scale: CGFloat = 1.9
    #else
    private let scale: CGFloat = 1
    #endif

    public var body: some View {
        switch kind {
        case .waves:
            keyed([("▬ Wave height", SeaColor.Value.wvht), ("○ Dominant wave period", SeaColor.Value.dpd)]
                  + (d.waves?.averagePeriod == nil ? [] : [("⋯ Average wave period", SeaColor.Value.apd)])
                  + [("■ Ratio", Contrast.ratio), ("┄ forecast", Contrast.secondary)]) {
                WavesWithLanes(d: d).frame(height: 300 * scale)
            }
            .spoken(Speech().wavesDetail(d), chart: SeaChartDescriptor(d: d, graph: .waves, boat: nil))
        case .wind:
            keyed([("▬ Wind speed", SeaColor.Value.wspd), ("▲ Gusts", SeaColor.Value.gst), ("┄ forecast", Contrast.secondary)]) {
                SeaChart(d: d, graph: .wind, axes: true).frame(height: 240 * scale)
            }
            .spoken(Speech().windDetail(d), chart: SeaChartDescriptor(d: d, graph: .wind, boat: nil))
        case .tide:
            TideChart(d: d).frame(height: 240 * scale)
                .spoken(Speech().tideDetail(d), chart: TideChartDescriptor(d: d))
        case .seaTemperature:
            seaTemperature.spoken(Speech().seaTemperaturePast(d) ?? "No sea temperature readings in the last 24 hours.")
        }
    }

    private func keyed<C: View>(_ key: [(String, Color)], @ViewBuilder chart: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // One run of text, so it wraps between names at larger sizes. No-break spaces keep a name whole.
            key.enumerated().reduce(Text("")) { t, k in
                Text("\(t)\(Text((k.offset == 0 ? "" : "   ") + k.element.0.replacingOccurrences(of: " ", with: "\u{A0}")).foregroundColor(k.element.1))")
            }
            .font(.caption.weight(.medium))
            chart()
        }
    }

    private var seaTemperature: some View {
        let pts = d.seaTemperaturePast
        let lo = (pts.map(\.value).min() ?? 50) - 2, hi = (pts.map(\.value).max() ?? 60) + 2
        return Chart(pts, id: \.time) {
            LineMark(x: .value("Time", $0.time), y: .value("Sea temperature", $0.value)).foregroundStyle(SeaColor.Value.wtmp)
        }
        .chartYScale(domain: lo...hi)
        .chartXScale(domain: (d.date - 86400)...d.date)
        .chartXAxis { AxisMarks(values: .stride(by: .hour, count: 6)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.hour()) } }
        .chartYAxisLabel("°F")
        .frame(height: 160 * scale)
    }
}
