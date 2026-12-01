import TideKit
import TideUI
import WidgetKit

struct TideEntry: TimelineEntry {
    let date: Date
    let snapshot: StationSnapshot?
    var graph: SeaGraph = .waves
    var boat: Boat? = nil
    /// Tap-to-page: which page this entry shows, and the key its "next page" button advances.
    var page: Int = 0
    var pageKey: String = ""
    /// The Beach Value widget's choice.
    var value: BeachValue = .waveHeight
}

/// One key per widget kind, size and location, so each widget pages on its own.
func pageKey(_ prefix: String, _ family: WidgetFamily, _ fav: Favorite?) -> String {
    "\(prefix)|\(family)|\(fav?.id ?? "-")"
}

struct Provider: AppIntentTimelineProvider {
    /// Tide height/countdowns are recomputed locally for each entry; network data is refreshed
    /// on reload (buoys & warnings every ~30 min, tide predictions twice a day).
    static let entrySpacing: TimeInterval = 15 * 60
    /// 4 entries (45 min): the widget reloads after 30 min, so later entries were never shown, and iOS
    /// renders every entry ahead. 9 entries × ~20 widgets pushed the extension past its ~30 MB limit (session 10).
    static let entryCount = 4
    static let reloadAfter: TimeInterval = 30 * 60

    func placeholder(in context: Context) -> TideEntry {
        TideEntry(date: .now, snapshot: .preview(warnings: false))
    }

    func snapshot(for configuration: SelectStationIntent, in context: Context) async -> TideEntry {
        if context.isPreview { return TideEntry(date: .now, snapshot: .preview()) }
        let fav = favorite(for: configuration)
        return TideEntry(date: .now, snapshot: fav.flatMap { SharedStore.shared.snapshot(for: $0.id) } ?? .preview())
    }

    func timeline(for configuration: SelectStationIntent, in context: Context) async -> Timeline<TideEntry> {
        let fav = favorite(for: configuration)
        return await Self.timeline(for: fav, pageKey: pageKey("beach", context.family, fav), now: .now)
    }

    private func favorite(for configuration: SelectStationIntent) -> Favorite? {
        favoriteFor(configuration.station)
    }

    /// Refreshes the location's data (shared by both widgets) and builds 45 minutes of entries.
    static func timeline(for fav: Favorite?, graph: SeaGraph = .waves, pageKey: String, now: Date) async -> Timeline<TideEntry> {
        guard let fav else {
            return Timeline(entries: [TideEntry(date: now, snapshot: nil)], policy: .after(now + 3600))
        }
        let store = SharedStore.shared
        let started = Date()
        let snap = await RefreshGate.shared.snapshot(for: fav, now: now)
        let boat = store.boat()
        let entries = (0..<entryCount).map { i in
            let date = now + Double(i) * entrySpacing
            // Later entries fall back to page 1 once the page has been left alone for 10 minutes.
            return TideEntry(date: date, snapshot: snap, graph: graph, boat: boat,
                             page: store.widgetPage(pageKey, now: date), pageKey: pageKey)
        }
        // "Widget sea-weather systemMedium, Location 1: 4 entries in 0.1 s" (the key without its location id).
        DiagnosticLog.log("Widget \(pageKey.split(separator: "|").prefix(2).joined(separator: " ")), \(DiagnosticLog.label(for: fav.id)): \(entries.count) entries in \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
        return Timeline(entries: entries, policy: .after(now + reloadAfter))
    }
}

func favoriteFor(_ entity: StationEntity?) -> Favorite? {
    let favs = SharedStore.shared.favorites()
    if let id = entity?.id, let f = favs.first(where: { $0.id == id }) { return f }
    return favs.first
}

/// The Sea widgets: same data and refresh schedule as the Beach widget. `graph` picks what
/// small and medium sizes show; large sizes show all three.
struct SeaProvider: AppIntentTimelineProvider {
    let graph: SeaGraph
    /// The "Sea" widget: its own page key, so its pages don't follow a large Sea Waves widget's.
    var combined = false

    func placeholder(in context: Context) -> TideEntry {
        TideEntry(date: .now, snapshot: .seaPreview(), graph: graph, boat: Boat.Preset.cruiser.boat)
    }

    func snapshot(for configuration: SelectStationIntent, in context: Context) async -> TideEntry {
        let store = SharedStore.shared
        if context.isPreview { return TideEntry(date: .now, snapshot: .seaPreview(), graph: graph, boat: store.boat() ?? Boat.Preset.cruiser.boat) }
        let fav = favoriteFor(configuration.station)
        return TideEntry(date: .now, snapshot: fav.flatMap { store.snapshot(for: $0.id) } ?? .seaPreview(), graph: graph, boat: store.boat())
    }

    func timeline(for configuration: SelectStationIntent, in context: Context) async -> Timeline<TideEntry> {
        let fav = favoriteFor(configuration.station)
        return await Provider.timeline(for: fav, graph: graph, pageKey: pageKey(combined ? "sea-all" : "sea-\(graph.rawValue)", context.family, fav), now: .now)
    }
}

#if os(iOS)
/// The Beach Value widget: same data and refresh as the others, plus the chosen value.
struct ValueProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TideEntry {
        TideEntry(date: .now, snapshot: .preview(warnings: false))
    }

    func snapshot(for configuration: SelectValueIntent, in context: Context) async -> TideEntry {
        let fav = favoriteFor(configuration.station)
        var e = TideEntry(date: .now, snapshot: fav.flatMap { SharedStore.shared.snapshot(for: $0.id) } ?? .preview())
        e.value = configuration.value.beachValue
        return e
    }

    func timeline(for configuration: SelectValueIntent, in context: Context) async -> Timeline<TideEntry> {
        let fav = favoriteFor(configuration.station)
        let t = await Provider.timeline(for: fav, pageKey: pageKey("value", context.family, fav), now: .now)
        let entries = t.entries.map { e -> TideEntry in
            var e = e
            e.value = configuration.value.beachValue
            return e
        }
        return Timeline(entries: entries, policy: t.policy)
    }
}
#endif

/// One refresh per location at a time, shared by every widget showing it. With Beach Glance, the Lock
/// Screen widgets and the Home Screen ones all reloading together, separate refreshes each held their own
/// copy of the data and iOS stopped the widget process for using too much memory (about 30 MB), which lost
/// page taps (session 9). A result from the last 2 minutes is reused (a page turn needs no download).
actor RefreshGate {
    static let shared = RefreshGate()
    static let reuseFor: TimeInterval = 120

    private var running: [String: Task<StationSnapshot, Never>] = [:]
    private var recent: [String: (Date, Favorite, StationSnapshot)] = [:]

    func snapshot(for fav: Favorite, now: Date) async -> StationSnapshot {
        if let (at, f, snap) = recent[fav.id], f == fav, now.timeIntervalSince(at) < Self.reuseFor { return snap }
        if let task = running[fav.id] { return await task.value }
        let task = Task<StationSnapshot, Never> {
            let store = SharedStore.shared
            let snap = await SnapshotLoader().refresh(store.snapshot(for: fav.id), favorite: fav, now: now)
            store.save(snap)
            store.appendRunUpLog(snap, now: now)
            // Not awaited: a stalled notification check must never hold up the widgets.
            Task.detached { await AlertNotifier.check(snap, favoriteID: fav.id, now: now) }
            return snap
        }
        running[fav.id] = task
        let snap = await task.value
        running[fav.id] = nil
        // Keep only the latest location's data in memory.
        recent = [fav.id: (now, fav, snap)]
        return snap
    }
}
