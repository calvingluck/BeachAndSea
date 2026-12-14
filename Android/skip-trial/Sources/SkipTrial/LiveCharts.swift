import SwiftUI
import TideKit
#if canImport(TideUI)
import TideUI
#endif

/// Live NOAA data for Southbeach, loaded with TideKit's own SnapshotLoader (the app's refresh), drawn with
/// the path charts. Also a check that TideKit's networking works on Android.
struct LiveCharts: View {
    @State var snap: StationSnapshot? = nil
    @State var seconds: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let snap {
                let d = snap.display(at: .now)
                RightNowView(snap: snap)
                Text("Southbeach, loaded in \(Fmt.num(seconds, 1)) s" + (snap.errors.isEmpty ? "" : ", problems: " + snap.errors.keys.sorted().joined(separator: ", ")))
                    .font(.caption).foregroundStyle(Contrast.secondary)
                if !ProcessInfo.processInfo.arguments.contains("-appleOnly") {
                    Text("Tide").font(.caption.weight(.semibold))
                    PathTideChart(d: d).frame(height: 170)
                    ForEach(SeaGraph.allCases.map { ($0.rawValue, $0) }, id: \.0) { _, g in
                        Text(g.title).font(.caption.weight(.semibold))
                        PathSeaChart(d: d, graph: g).frame(height: 120)
                    }
                }
                #if canImport(TideUI)
                // Apple only: today's Swift Charts widgets from the same snapshot, for comparison.
                Text("Swift Charts (iOS medium widgets)").font(.caption.weight(.semibold))
                ForEach(SeaGraph.allCases.map { ($0.rawValue, $0) }, id: \.0) { _, g in
                    TideUI.MediumSeaView(d, graph: g, boat: nil).frame(width: 338, height: 158)
                }
                #endif
            } else {
                Text("Loading Southbeach from NOAA…").font(.caption).foregroundStyle(Contrast.secondary)
            }
        }
        .task {
            guard snap == nil else { return }
            let st = TideStation(id: "9435380", name: "Southbeach", state: "OR", latitude: 44.62544, longitude: -124.04494, isReference: true)
            let start = Date()
            let s = await SnapshotLoader().refresh(nil, favorite: Favorite(station: st), now: .now)
            seconds = Date().timeIntervalSince(start)
            snap = s
        }
    }
}
