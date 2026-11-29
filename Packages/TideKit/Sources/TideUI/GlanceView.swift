import SwiftUI
import TideKit

/// "Beach Glance": the small widget for CarPlay and quick looks (user-approved, session 9). Four lines
/// of large bold text: the place, the most important alert (or "No warnings"), waves, the next tide.
public struct GlanceView: View {
    let d: StationSnapshot.Display

    public init(_ d: StationSnapshot.Display) { self.d = d }

    private var alertCount: Int { d.warnings.count + d.otherAlerts.count }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(d.stationName)
                .font(.headline)
                .foregroundStyle(.secondary)
            // These two run longest; they may shrink further than the rest rather than cut off.
            alertLine.minimumScaleFactor(0.35)
            wavesLine.minimumScaleFactor(0.35)
            tideLine
        }
        .font(.title3.weight(.bold))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .spoken(Speech().summary(d, length: .brief))
    }

    @ViewBuilder private var alertLine: some View {
        let more = alertCount > 1 ? " +\(alertCount - 1)" : ""
        if let w = d.warnings.first {
            HStack(spacing: 4) { SeverityBadge(w); Self.named(Self.short(w.title), more) }
        } else if let a = d.otherAlerts.first {
            HStack(spacing: 4) { SeverityBadge(AlertSeverity(event: a.event)); Self.named(a.event, more) }
        } else {
            Text("No warnings").foregroundStyle(.secondary)
        }
    }

    /// The alert name, then "+4": when space runs out the name is shortened ("Sneaker wav…"), never the count.
    static func named(_ name: String, _ more: String) -> some View {
        Text(name + more).truncationMode(more.isEmpty ? .tail : .middle)
    }

    /// "Sneaker waves (Beach Hazards Statement)" → "Sneaker waves": the app's own label, without the
    /// NWS product it came from. NWS event names have no parentheses and stay as they are.
    static func short(_ title: String) -> String {
        title.range(of: " (").map { String(title[..<$0.lowerBound]) } ?? title
    }

    @ViewBuilder private var wavesLine: some View {
        if let h = d.seaState.waveHeightFeet {
            // One Text, so the whole line shrinks evenly to fit.
            // Rough days drop "Waves" so the line stays large (user's choice, session 9).
            Text((d.seaState.isRough ? "" : "Waves ") + "\(Int(h.rounded())) ft" + (d.seaState.dominantPeriod.map { "  \(Int($0.rounded())) s" } ?? ""))
                + Text(d.seaState.isRough ? "  ROUGH" : "").foregroundStyle(.red)
        } else {
            Text("Waves —").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var tideLine: some View {
        if let e = d.nextEvents.first {
            // With the height (user, session 9): "▼ Low 2.8 ft 1:07 PM".
            Text("\(e.kind == .high ? "▲ High" : "▼ Low") \(Fmt.num(e.height, 1)) ft \(Speech().clock(e.time))")
        } else {
            Text("Tide —").foregroundStyle(.secondary)
        }
    }
}
