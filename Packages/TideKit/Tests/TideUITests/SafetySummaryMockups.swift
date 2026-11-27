import SwiftUI
import Testing
import TideKit
@testable import TideUI

/// MOCKUP ONLY: a "Right now" safety summary at the top of the app's location page.
/// Alerts first (as today), then one large line each for seas, sea temperature, tide and wind.
private struct SafetySummaryMockup: View {
    let d: Display
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Right now").font(.title2.weight(.bold))
            // 1. Alerts (unchanged from today's list).
            VStack(alignment: .leading, spacing: 4) {
                ForEach(d.warnings) { w in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        SeverityBadge(w)
                        Text(w.kind == .bar ? "\(w.title): \(w.detail ?? "")" : w.title)
                            .fontWeight(.semibold).foregroundStyle(w.isRed ? .red : .primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                ForEach(d.otherAlerts) { a in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        SeverityBadge(AlertSeverity(event: a.event))
                        Text(a.event).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Divider()
            // 2. Conditions, biggest risk first.
            row("water.waves", "Seas") {
                // At accessibility sizes the badge sits above the numbers so they use the full width.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                layout {
                    if d.seaState.isRough { RoughBadge(sea: d.seaState) }
                    Text("\(Fmt.num(d.seaState.waveHeightFeet, 1)) ft every \(Fmt.num(d.seaState.dominantPeriod)) s")
                }
            }
            if let sea = d.seaTempF {
                row("thermometer.medium", "Sea") {
                    Text("\(Fmt.num(sea.value))°F") + Text(SeaTempRisk(seaF: sea.value).map { " · \($0.note)" } ?? "").foregroundColor(.orange)
                }
            }
            row(d.rising == true ? "arrow.up" : "arrow.down", "Tide") {
                let next = d.nextEvents.first
                Text("\(Fmt.feet(d.height ?? 0)) ft \(d.rising == true ? "rising" : "falling")")
                    + Text(next.map { " · \($0.kind == .high ? "high" : "low") \(Fmt.time($0.time)), \(Fmt.feet($0.height)) ft" } ?? "").foregroundColor(.secondary)
            }
            if let m = d.wind, let s = m.windSpeedKnots?.value {
                row("wind", "Wind") {
                    Text("\(Fmt.compass(m.windDirection?.value)) \(Fmt.num(s)) kt") + Text(m.gustKnots.map { ", gusts \(Fmt.num($0.value))" } ?? "")
                }
            }
        }
        .font(.body)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 14))
    }

    /// Icon and label beside the value; at accessibility sizes, the value goes on the next line.
    @ViewBuilder private func row<V: View>(_ icon: String, _ label: String, @ViewBuilder value: () -> V) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: icon).foregroundStyle(Contrast.teal)
                    Text(label).foregroundStyle(.secondary)
                }
                value().fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: icon).frame(width: 24).foregroundStyle(Contrast.teal)
                Text(label).foregroundStyle(.secondary).frame(minWidth: 44, alignment: .leading)
                value().fontWeight(.semibold)
            }
        }
    }
}

@Suite(.enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil))
@MainActor struct SafetySummaryMockups {
    @Test func render() throws {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["RENDER_DIR"]!)
        let now = Date.now
        var d = StationSnapshot.seaPreview(now: now).display(at: now)
        d.stationName = "Southbeach"
        d.warnings = d.warnings.filter { $0.kind == .bar || $0.kind == .sneakerWave }
        d.otherAlerts = [NWSAlert(id: "a", event: "Small Craft Advisory", headline: "", nwsHeadline: nil, description: "",
                                  severity: "Minor", onset: now - 600, ends: now + 9 * 3600, zones: [])]
        for (tag, type) in [("L", DynamicTypeSize.large), ("AX3", .accessibility3)] {
            let v = VStack(alignment: .leading, spacing: 12) {
                Text("Southbeach").font(.largeTitle.weight(.bold))
                SafetySummaryMockup(d: d)
                Text("Not official and not for navigation. Always check NWS alerts, beach signs, lifeguards and Coast Guard bar reports, and never turn your back on the ocean.")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("Beach Widgets").font(.title3.weight(.semibold))
            }
            .padding(16)
            .frame(width: 390, alignment: .topLeading)
            .background(.white)
            .environment(\.dynamicTypeSize, type)
            .environment(\.colorScheme, .light)
            let r = ImageRenderer(content: v); r.scale = 3
            #if canImport(UIKit)
            try r.uiImage!.pngData()!.write(to: dir.appendingPathComponent("summary-\(tag).png"))
            #endif
        }
    }
}
