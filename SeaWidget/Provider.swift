import TideKit
import WidgetKit

struct TideEntry: TimelineEntry {
    let date: Date
    let snapshot: StationSnapshot?
}

struct Provider: AppIntentTimelineProvider {
    /// Tide height/countdowns are recomputed locally for each entry; network data is refreshed
    /// on reload (buoys & warnings every ~30 min, tide predictions twice a day).
    static let entrySpacing: TimeInterval = 15 * 60
    static let entryCount = 9 // 2 hours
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
        let now = Date.now
        guard let fav = favorite(for: configuration) else {
            return Timeline(entries: [TideEntry(date: now, snapshot: nil)], policy: .after(now + 3600))
        }
        let store = SharedStore.shared
        let snap = await SnapshotLoader().refresh(store.snapshot(for: fav.id), favorite: fav, now: now)
        store.save(snap)
        store.appendRunUpLog(snap, now: now)

        let entries = (0..<Self.entryCount).map { i in
            TideEntry(date: now + Double(i) * Self.entrySpacing, snapshot: snap)
        }
        return Timeline(entries: entries, policy: .after(now + Self.reloadAfter))
    }

    private func favorite(for configuration: SelectStationIntent) -> Favorite? {
        let favs = SharedStore.shared.favorites()
        if let id = configuration.station?.id, let f = favs.first(where: { $0.id == id }) { return f }
        return favs.first
    }
}
