import SwiftUI
import TideKit
#if canImport(TideUI)
import TideUI
#endif

/// Skip trial: every view in TideUI's Components.swift, drawn with the widget previews' sample data,
/// so the Android screen can be compared with the same screen on the iPhone.
struct ContentView: View {
    @AppStorage("appearance") var appearance = ProcessInfo.processInfo.arguments.contains("-dark") ? "dark" : ""

    var body: some View {
        NavigationStack {
            ComponentGallery()
                .navigationTitle("Components.swift")
                .toolbar {
                    ToolbarItem {
                        Button(appearance == "dark" ? "Light" : "Dark") {
                            appearance = appearance == "dark" ? "light" : "dark"
                        }
                    }
                }
        }
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
    }
}

struct ComponentGallery: View {
    let now = Date()
    /// "-from N": start at section N (the iPhone simulator can't be scrolled from the command line).
    var first: Int {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-from"), i + 1 < a.count, let n = Int(a[i + 1]) { return n }
        return 0
    }

    var body: some View {
        let rough = StationSnapshot.preview(now: now, rough: true, warnings: true).display(at: now)
        let calm = StationSnapshot.preview(now: now, rough: false, warnings: false).display(at: now)
        List {
            if first <= 0 { Section("Live charts (SwiftUI paths)") {
                LiveCharts()
            } }
            if first <= 1 { Section("Tide chart (SwiftUI paths)") {
                PathTideChart(d: rough).frame(height: 190)
            } }
            #if canImport(TideUI)
            if first <= 1 { Section("Swift Charts (iOS widget, medium)") {
                TideUI.MediumTideView(rough).frame(width: 338, height: 158).padding(.vertical, 6)
            } }
            #endif
            if first <= 1 { Section("TrendLabel") {
                TrendLabel(d: rough)
                TrendLabel(d: rough, font: .caption, showWord: false)
            }
            }
            if first <= 2 { Section("RoughBadge") {
                HStack { RoughBadge(sea: SeaState(waveHeightFeet: 6.2, dominantPeriod: 9)); RoughBadge(sea: SeaState(waveHeightFeet: 6.2, dominantPeriod: 9), compact: true) }
                RoughBadge(sea: SeaState(waveHeightFeet: 1.5, dominantPeriod: 14))
            }
            }
            if first <= 3 { Section("EventRow") {
                ForEach(rough.nextEvents.prefix(4).map { ("event-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, e in
                    EventRow(e: e, now: now)
                }
            }
            }
            // Android: ForEach ids must be unique across the whole List (Compose LazyColumn keys).
            if first <= 4 { Section("CompactEventRow") {
                ForEach(rough.nextEvents.prefix(4).map { ("compact-\($0.time.timeIntervalSince1970)", $0) }, id: \.0) { _, e in
                    CompactEventRow(e: e)
                }
            }
            }
            if first <= 5 { Section("SeverityBadge") {
                HStack(spacing: 16) {
                    SeverityBadge(.warning)
                    SeverityBadge(.advisory)
                    SeverityBadge(.statement)
                    SeverityBadge(.advisory, red: true)
                }
            }
            }
            if first <= 6 { Section("WarningsBlock (5 warnings, 3 lines)") {
                WarningsBlock(d: rough, maxLines: 3)
            }
            }
            if first <= 7 { Section("WarningLine (short title, bright detail)") {
                if let w = rough.warnings.first {
                    WarningLine(w: w, now: now, extra: 4, shortTitle: true)
                        .environment(\.brightWarningDetail, true)
                }
            }
            }
            if first <= 8 { Section("MinusTideLine / BottomSlot (no warnings)") {
                MinusTideLine(d: calm)
                BottomSlot(d: calm, maxWarningLines: 2)
            }
            }
            if first <= 9 { Section("RunUpLine") {
                RunUpLine(d: rough)
                Text("(empty when there is no run-up series)").font(.caption2).foregroundStyle(.secondary)
            }
            }
            if first <= 10 { Section("Stat") {
                Stat(label: "WVHT", value: "6.2", unit: "ft", color: Contrast.teal)
                Stat(label: "DPD", value: "9", unit: "s", emphasize: true)
                Stat(label: "Ratio", value: "1.44", valueColor: .red, brightLabel: true)
                Stat(label: "GST", value: "—", unit: "kt")
            }
            }
            if first <= 11 { Section("BuoySourceLabel") {
                BuoySourceLabel(station: BuoyStation(id: "46050", name: "Stonewall Bank", latitude: 44.679, longitude: -124.535, type: "buoy"), time: now - 38 * 60, now: now)
                BuoySourceLabel(station: nil, time: nil, now: now, wraps: true)
            }
            }
            if first <= 12 { Section("Display extension") {
                Text("wavesSummary: \(rough.wavesSummary)")
                Text("ratioText: \(rough.ratioText)")
            }
            }
        }
    }
}
