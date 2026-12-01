import AppIntents
import SwiftUI
import TideKit
import TideUI
import WidgetKit

@main
struct SeaWidgetBundle: WidgetBundle {
    var body: some Widget {
        SeaWidget()
        SeaWavesWidget()
        SeaWindWidget()
        SeaWeatherWidget()
        SeaConditionsWidget()
        BeachGlanceWidget()
        #if os(iOS)
        BeachValueWidget()
        #endif
    }
}

/// Large text for CarPlay (iOS 26 shows small widgets there) and quick looks.
struct BeachGlanceWidget: Widget {
    let kind = "BeachGlanceWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectStationIntent.self, provider: Provider()) { entry in
            GlanceEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Beach Glance")
        .description("Large text for CarPlay and quick looks, and for the Lock Screen.")
        #if os(iOS)
        .supportedFamilies([.systemSmall, .accessoryInline, .accessoryRectangular, .accessoryCircular])
        #else
        .supportedFamilies([.systemSmall])
        #endif
    }
}

struct GlanceEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TideEntry

    var body: some View {
        if let snap = entry.snapshot {
            let d = snap.display(at: entry.date)
            switch family {
            #if os(iOS)
            case .accessoryInline: GlanceInlineView(d)
            case .accessoryRectangular: GlanceRectangularView(d)
            case .accessoryCircular: GlanceCircularView(d)
            #endif
            default: GlanceView(d)
            }
        } else {
            Text("Add a location in Beach and Sea.").font(.headline)
        }
    }
}

#if os(iOS)
/// One value of your choice, for the Lock Screen: four can sit side by side (session 9).
struct BeachValueWidget: Widget {
    let kind = "BeachValueWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectValueIntent.self, provider: ValueProvider()) { entry in
            Group {
                if let snap = entry.snapshot {
                    let d = snap.display(at: entry.date)
                    ValueEntryView(value: entry.value, d: d)
                } else {
                    Text("Add a location").font(.caption)
                }
            }
            .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Beach Value")
        .description("One reading of your choice: waves, wind, temperatures, tides or alerts.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct ValueEntryView: View {
    @Environment(\.widgetFamily) private var family
    let value: BeachValue
    let d: StationSnapshot.Display

    var body: some View {
        if family == .accessoryRectangular { ValueRectangularView(value, d) } else { ValueCircularView(value, d) }
    }
}
#endif

struct SeaWidget: Widget {
    let kind = "SeaWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectStationIntent.self, provider: Provider()) { entry in
            SeaWidgetEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Beach")
        .description("Tide, buoy conditions, beach warnings and daylight minus tides.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        // The small widget uses tighter margins; the others re-apply the system's (below).
        .contentMarginsDisabled()
    }
}

/// Conditions at sea, large and extra-large: all three graphs plus the boat check.
struct SeaConditionsWidget: Widget {
    let kind = "SeaConditionsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectStationIntent.self, provider: SeaProvider(graph: .waves, combined: true)) { entry in
            SeaConditionsEntryView(entry: entry, combined: true)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Sea")
        .description("Waves, wind and weather: 24 hours measured and 24 hours forecast, with a check for your boat.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

/// One graph (small, medium and, since session 7, large).
private func seaGraphConfiguration(kind: String, graph: SeaGraph, name: String, description: String) -> some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: SelectStationIntent.self, provider: SeaProvider(graph: graph)) { entry in
        SeaConditionsEntryView(entry: entry, combined: false)
            .containerBackground(.background, for: .widget)
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
}

struct SeaWavesWidget: Widget {
    var body: some WidgetConfiguration {
        seaGraphConfiguration(kind: "SeaWavesWidget", graph: .waves, name: "Sea Waves",
                              description: "Wave height and periods (WVHT, DPD, APD): 24 hours measured, 24 hours forecast. Large adds the DPD÷WVHT ratio and the run-up index.")
    }
}

struct SeaWindWidget: Widget {
    var body: some WidgetConfiguration {
        seaGraphConfiguration(kind: "SeaWindWidget", graph: .wind, name: "Sea Wind",
                              description: "Wind speed, gusts and direction: 24 hours measured, 24 hours forecast.")
    }
}

struct SeaWeatherWidget: Widget {
    var body: some WidgetConfiguration {
        seaGraphConfiguration(kind: "SeaWeatherWidget", graph: .weather, name: "Sea Weather",
                              description: "Air temperature (small); water, air, pressure, feels like, rain and fog (medium and large): measured and forecast.")
    }
}

/// The tappable page number for an entry: runs `NextPageIntent` for this widget.
func pager(_ entry: TideEntry) -> WidgetPager {
    WidgetPager(page: entry.page) { page, count in
        AnyView(Button(intent: NextPageIntent(key: entry.pageKey, count: count)) {
            // Widgets only take taps on the number itself; the user chose to keep it this size.
            PageNumber(page: page, count: count)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Page \(page + 1) of \(count), next page")
        .accessibilityInputLabels(["Next page", "More", "Page \(page + 1) of \(count)"]))
    }
}

struct SeaConditionsEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    let entry: TideEntry
    /// The "Sea" widget (all three graphs) rather than one topic.
    var combined = true

    var body: some View {
        if let snap = entry.snapshot {
            let d = snap.display(at: entry.date)
            switch family {
            case .systemLarge where !combined: LargeTopicSeaView(d, graph: entry.graph, boat: entry.boat, pager: pager(entry)).padding(margins)
            case .systemSmall: SmallSeaView(d, graph: entry.graph, boat: entry.boat, pager: pager(entry)).padding(SmallTideView.margin)
            case .systemMedium: MediumSeaView(d, graph: entry.graph, boat: entry.boat, pager: pager(entry)).padding(margins)
            case .systemExtraLarge: ExtraLargeSeaView(d, boat: entry.boat, pager: pager(entry)).padding(margins)
            default: LargeSeaView(d, boat: entry.boat, pager: pager(entry)).padding(margins)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "sailboat").font(.title2).foregroundStyle(.teal)
                Text("Open Beach and Sea and add a location to get started.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding(margins)
        }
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
            case .systemSmall: SmallTideView(d, pager: pager(entry)).padding(SmallTideView.margin)
            case .systemMedium: MediumTideView(d, pager: pager(entry)).padding(margins)
            case .systemExtraLarge: ExtraLargeTideView(d, pager: pager(entry)).padding(margins)
            default: LargeTideView(d, pager: pager(entry)).padding(margins)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "water.waves").font(.title2).foregroundStyle(.teal)
                Text("Open Beach and Sea and add a location to get started.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding(margins)
        }
    }
}

#Preview("Sea", as: .systemLarge) {
    SeaConditionsWidget()
} timeline: {
    TideEntry(date: .now, snapshot: .seaPreview(), boat: Boat.Preset.cruiser.boat)
}

#Preview(as: .systemLarge) {
    SeaWidget()
} timeline: {
    TideEntry(date: .now, snapshot: .preview())
    TideEntry(date: .now, snapshot: .preview(rough: false, warnings: false))
}
