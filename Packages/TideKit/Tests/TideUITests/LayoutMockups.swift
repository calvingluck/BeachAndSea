import SwiftUI
import Testing
import TideKit
@testable import TideUI

/// MOCKUPS ONLY: the user's proposed small and medium Beach layouts at iPhone 15 sizes.
/// Small 158×158, medium 338×158 (iPhone 15); iPhone SE small 148×148, medium 321×148.

/// Small: four tide times in one column on the left; waves and wind on the right, two lines each.
private struct SmallProposal: View {
    let d: Display
    var showWind = true
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(d.stationName).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                RoughBadge(sea: d.seaState, compact: true)
            }
            HStack(spacing: 4) {
                TrendLabel(d: d, font: .subheadline, showWord: false)
                Spacer(minLength: 0)
                Text("r\(d.ratioText)").font(.subheadline.weight(.bold)).foregroundStyle(d.seaState.isRough ? .red : .secondary)
            }
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in CompactEventRow(e: e) }
                }
                .fixedSize()
                Spacer(minLength: 0)
                // Icons with 2 pt spacing; the second line is indented to line up under the first.
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 2) { Image(systemName: "water.waves").frame(width: 14); Text("\(Fmt.num(d.seaState.waveHeightFeet, 1)) ft") }
                    Text("@ \(Fmt.num(d.seaState.dominantPeriod)) s").padding(.leading, 16)
                    if showWind {
                        let m = d.wind
                        HStack(spacing: 2) {
                            Image(systemName: "wind").frame(width: 14)
                            Text(m?.gustKnots.map { "G \(Fmt.num($0.value))" } ?? "\(Fmt.num(m?.windSpeedKnots?.value)) kt")
                        }
                        Text(m?.gustKnots != nil ? "\(Fmt.num(m?.windSpeedKnots?.value))kt \(Fmt.compass(m?.windDirection?.value))" : Fmt.compass(m?.windDirection?.value))
                            .padding(.leading, 16)
                    }
                }
                .font(.caption2.weight(.medium))
                .fixedSize()
            }
            .monospacedDigit()
            Spacer(minLength: 0)
            ForEach(d.warnings) { w in ShortWarningRow(w: w) }
        }
        .lineLimit(1)
    }
}

/// Medium: the full layout with a 4th tide time on the left and "Air / Sea" at the bottom right.
private struct MediumProposal: View {
    let d: Display
    var body: some View {
        let w = d.waves, m = d.wind
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(d.stationName).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                RoughBadge(sea: d.seaState)
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    TrendLabel(d: d, font: .subheadline)
                    ForEach(Array(d.nextEvents.prefix(4).enumerated()), id: \.offset) { _, e in EventRow(e: e, now: d.date) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider()
                VStack(alignment: .leading, spacing: 1) {
                    BuoySourceLabel(station: d.waveStation, time: d.waveTime, now: d.date)
                    HStack(spacing: 6) {
                        Stat(label: "WVHT", value: Fmt.num(d.seaState.waveHeightFeet, 1), unit: "ft", emphasize: true)
                        Stat(label: "DPD", value: Fmt.num(d.seaState.dominantPeriod), unit: "s", emphasize: true)
                    }
                    HStack(spacing: 6) {
                        Text("Ratio \(d.ratioText)").font(.caption.weight(.bold)).foregroundStyle(d.seaState.isRough ? .red : .secondary)
                        Stat(label: "APD", value: Fmt.num(w?.averagePeriod?.value, 1), unit: "s")
                    }
                    HStack(spacing: 6) {
                        Stat(label: "GST", value: Fmt.num(m?.gustKnots?.value), unit: "kt", emphasize: true)
                        Stat(label: "WSPD", value: Fmt.num(m?.windSpeedKnots?.value), unit: "kt \(Fmt.compass(m?.windDirection?.value))")
                    }
                    HStack(spacing: 6) {
                        Stat(label: "Air", value: Fmt.num((m?.airTempF ?? w?.airTempF)?.value), unit: "°")
                        Stat(label: "Sea", value: Fmt.num((w?.waterTempF ?? m?.waterTempF)?.value), unit: "°")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            ForEach(d.warnings) { WarningLine(w: $0, now: d.date) }
        }
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil))
@MainActor struct LayoutMockups {
    let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RENDER_DIR"] ?? "/tmp")

    func render<V: View>(_ v: V, _ size: CGSize, _ name: String, type: DynamicTypeSize, padding: CGFloat) {
        let framed = v.padding(padding)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(Color(white: 0.11))
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .environment(\.colorScheme, .dark)
            .environment(\.dynamicTypeSize, type)
        let r = ImageRenderer(content: framed)
        r.scale = 2
        #if canImport(UIKit)
        if let png = r.uiImage?.pngData() { try? png.write(to: dir.appendingPathComponent("layout-\(name).png")) }
        #endif
    }

    @Test func proposals() {
        let now = Date.now
        var d = StationSnapshot.preview(now: now).display(at: now)
        d.stationName = "Lincoln City, OR"
        let bar = d.warnings.filter { $0.kind == .bar }
        d.warnings = bar.map { var w = $0; w.title = "Depoe Bay bar"; return w }
        for (tag, type) in [("L", DynamicTypeSize.large), ("XL", .xLarge)] {
            render(SmallProposal(d: d), CGSize(width: 158, height: 158), "small-iphone15-\(tag)", type: type, padding: SmallTideView.margin)
            render(SmallProposal(d: d), CGSize(width: 148, height: 148), "small-se-\(tag)", type: type, padding: SmallTideView.margin)
            render(SmallProposal(d: d, showWind: false), CGSize(width: 158, height: 158), "small-nowind-\(tag)", type: type, padding: SmallTideView.margin)
            render(MediumProposal(d: d), CGSize(width: 338, height: 158), "medium-iphone15-\(tag)", type: type, padding: 16)
            render(MediumProposal(d: d), CGSize(width: 321, height: 148), "medium-se-\(tag)", type: type, padding: 16)
        }
    }
}
