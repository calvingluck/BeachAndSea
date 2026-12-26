import Foundation
import Observation
import TideKit

@MainActor @Observable
final class AppModel {
    /// One model for the app and its Siri intent, which run in the same process.
    static let shared = AppModel()

    private(set) var favorites: [Favorite]
    private(set) var snapshots: [String: StationSnapshot] = [:]
    private(set) var allStations: [TideStation] = []
    private(set) var refreshing: Set<String> = []
    var stationListError: String?
    var loadingStations = false

    private let store = SharedStore.shared
    private let loader = SnapshotLoader()
    /// One widget reload per round of refreshes, not one per location.
    @ObservationIgnored let widgetReload = ReloadBatch { reloadWidgets() }
    private static let stationListMaxAge: TimeInterval = 30 * 86400

    /// My boat: one setting for every location, read by the Sea widget and Top Shelf too.
    private(set) var boat: Boat?

    /// A location to show, set when a notification is tapped.
    var openRequest: String?
    /// Raised when a location's notifications are paused, turned off or back on, so its page redraws.
    var locationAlertsChanged = 0

    func setBoat(_ b: Boat?) {
        boat = b
        store.saveBoat(b)
        reloadWidgets()
    }

    init() {
        boat = SharedStore.shared.boat()
        favorites = store.favorites()
        for f in favorites { snapshots[f.id] = store.snapshot(for: f.id) }
    }

    // MARK: Station list (CO-OPS tide prediction stations)

    func loadStationsIfNeeded() async {
        if let cached = store.stationList() {
            allStations = cached.stations
            if Date.now.timeIntervalSince(cached.fetchedAt) < Self.stationListMaxAge { return }
        }
        loadingStations = true
        defer { loadingStations = false }
        do {
            let list = try await COOPSClient().stations()
            allStations = list
            store.saveStationList(list)
            stationListError = nil
        } catch {
            if allStations.isEmpty { stationListError = error.localizedDescription }
        }
    }

    // MARK: Favorites

    /// An old station-only favorite for this tide station; adding a location upgrades it in place
    /// so its widgets, overrides and run-up log carry over.
    func upgradable(_ s: TideStation) -> Favorite? { favorites.first { $0.place == nil && $0.station.id == s.id } }

    @discardableResult
    func addLocation(name: String, beach: Coast.Beach, station: TideStation, refreshNow: Bool = true) -> Favorite {
        let old = upgradable(station)
        let place = Place(id: old?.id ?? UUID().uuidString, name: name, latitude: beach.latitude, longitude: beach.longitude)
        let fav = Favorite(station: station, overrides: old?.overrides ?? .init(), place: place)
        if let i = favorites.firstIndex(where: { $0.id == fav.id }) { favorites[i] = fav } else { favorites.append(fav) }
        saveFavorites()
        #if !os(tvOS)
        AlertNotifications.requestPermission()
        #endif
        if refreshNow { Task { await refresh(fav, force: true) } }
        return fav
    }

    func setTideStation(_ id: String, _ station: TideStation) {
        guard let i = favorites.firstIndex(where: { $0.id == id }), favorites[i].station.id != station.id else { return }
        // Pin an old station-only favorite to where it was, so its ID and nearby sources don't change.
        let f = favorites[i]
        favorites[i].place = f.place ?? Place(id: f.id, name: f.displayName, latitude: f.latitude, longitude: f.longitude)
        favorites[i].station = station
        saveFavorites()
        let fav = favorites[i]
        Task { await refresh(fav, force: true) }
    }

    func removeFavorites(at offsets: IndexSet) {
        for i in offsets { store.deleteSnapshot(for: favorites[i].id); snapshots[favorites[i].id] = nil }
        favorites.remove(atOffsets: offsets)
        saveFavorites()
    }

    func moveFavorites(from: IndexSet, to: Int) {
        favorites.move(fromOffsets: from, toOffset: to)
        saveFavorites()
    }

    func updateOverrides(_ id: String, _ overrides: SourceOverrides) {
        guard let i = favorites.firstIndex(where: { $0.id == id }) else { return }
        favorites[i].overrides = overrides
        saveFavorites()
        let fav = favorites[i]
        // Force re-resolving sources so the overrides take effect now.
        Task { await refresh(fav, force: true) }
    }

    private func saveFavorites() {
        store.saveFavorites(favorites)
        reloadWidgets()
        #if !os(tvOS)
        // Siri's "Beach report for <location>" phrases list the saved locations.
        BeachReportShortcuts.updateAppShortcutParameters()
        #endif
    }

    // MARK: Refresh

    /// `opened`: the location was just opened, so the beach's current weather is checked even if it isn't due.
    func refresh(_ fav: Favorite, force: Bool = false, opened: Bool = false) async {
        // At launch every location refreshes; the opened one then only checks the weather if that didn't.
        while opened, refreshing.contains(fav.id) { try? await Task.sleep(for: .milliseconds(250)) }
        guard !refreshing.contains(fav.id) else { return }
        refreshing.insert(fav.id)
        defer { refreshing.remove(fav.id) }
        let snap = await loader.refresh(snapshots[fav.id], favorite: fav, force: force,
                                        weatherMaxAge: opened ? SnapshotLoader.openedWeatherMaxAge : SnapshotLoader.weatherMaxAge)
        // The favorite may have been removed or changed while loading.
        guard let current = favorites.first(where: { $0.id == fav.id }) else { return }
        if current != fav {
            refreshing.remove(fav.id)
            return await refresh(current, force: true)
        }
        let isNew = snapshots[fav.id]?.loadTimes != snap.loadTimes
        snapshots[fav.id] = snap
        store.save(snap)
        store.appendRunUpLog(snap)
        if isNew { widgetReload.request() }
        #if !os(tvOS)
        await AlertNotifier.check(snap, favoriteID: fav.id)
        #endif
    }

    /// The open location first (else the last one opened), then the rest.
    func refreshAll(first: String? = nil) async {
        await widgetReload.run {
            await RefreshOrder.run(favorites.map(\.id), first: first ?? store.lastOpened()) { id in
                if let f = self.favorites.first(where: { $0.id == id }) { await self.refresh(f) }
            }
        }
    }
}
