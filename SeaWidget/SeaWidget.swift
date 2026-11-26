import SwiftUI
import TideKit
import TideUI
import WidgetKit

@main
struct SeaWidgetBundle: WidgetBundle {
    var body: some Widget {
        SeaWidget()
    }
}

struct SeaWidget: Widget {
    let kind = "SeaWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectStationIntent.self, provider: Provider()) { entry in
            SeaWidgetEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Tides & Seas")
        .description("Tide, buoy conditions, beach warnings and daylight minus tides.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        // The small widget uses tighter margins; the others re-apply the system's (below).
        .contentMarginsDisabled()
    }
}

struct SeaWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    let entry: TideEntry

    var body: some View {
        if let snap = entry.snapshot {
            let d = snap.display(at: entry.date)
            switch family {
            case .systemSmall: SmallTideView(d).padding(SmallTideView.margin)
            case .systemMedium: MediumTideView(d).padding(margins)
            case .systemExtraLarge: ExtraLargeTideView(d).padding(margins)
            default: LargeTideView(d).padding(margins)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "water.waves").font(.title2).foregroundStyle(.teal)
                Text("Open BeachCast and add a location to get started.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding(margins)
        }
    }
}

#Preview(as: .systemLarge) {
    SeaWidget()
} timeline: {
    TideEntry(date: .now, snapshot: .preview())
    TideEntry(date: .now, snapshot: .preview(rough: false, warnings: false))
}
