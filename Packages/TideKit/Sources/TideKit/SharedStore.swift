import Foundation

/// Favorites and cached snapshots, shared between the app and the widget extension through an App Group.
/// Falls back to the process's Application Support directory when the group container isn't available
/// (e.g. unsigned development builds), in which case the app and widget won't see each other's data.
public struct SharedStore: Sendable {
    public static let appGroup = "group.cc.gluck.sea"
    public static let shared = SharedStore()

    public let directory: URL
    private let defaultsSuite: String?

    public init(appGroup: String = SharedStore.appGroup) {
        #if canImport(Darwin)
        let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
        #else
        // Linux and Android have no App Groups; on Android the app and its widgets share one sandbox,
        // and the Android app can pass its own files directory through init(directory:).
        let groupURL: URL? = nil
        #endif
        if let url = groupURL {
            #if os(tvOS)
            // tvOS only lets apps write files in Caches (which it may empty when space is short).
            directory = url.appendingPathComponent("Library/Caches/BeachAndSea", isDirectory: true)
            #else
            directory = url
            #endif
            defaultsSuite = appGroup
        } else {
            directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Sea", isDirectory: true)
            defaultsSuite = nil
        }
        try? FileManager.default.createDirectory(at: directory.appendingPathComponent("snapshots"), withIntermediateDirectories: true)
    }

    /// For tests.
    /// Tests: a folder, and optionally a throwaway UserDefaults suite.
    public init(directory: URL, defaultsSuite: String? = nil) {
        self.directory = directory
        self.defaultsSuite = defaultsSuite
        try? FileManager.default.createDirectory(at: directory.appendingPathComponent("snapshots"), withIntermediateDirectories: true)
    }

    private var favoritesURL: URL { directory.appendingPathComponent("favorites.json") }
    private var stationListURL: URL { directory.appendingPathComponent("coops-stations.json") }
    private func snapshotURL(_ id: String) -> URL { directory.appendingPathComponent("snapshots/\(id).json") }

    /// Sorted keys, so the same data always encodes to the same bytes (dictionary order varies between
    /// processes) and `write` can tell when nothing changed.
    private static let encoder: JSONEncoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; e.outputFormatting = .sortedKeys; return e
    }()
    private static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d }

    private func read<T: Decodable>(_ type: T.Type, _ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder().decode(type, from: data)
    }

    private func write<T: Encodable>(_ value: T, _ url: URL) {
        guard let data = try? Self.encoder.encode(value) else { return }
        // Unchanged data isn't written again (session 13): every widget reload saved its location's
        // ~100 KB snapshot, and iOS reported the widget for 1 GB of disk writes in 19 hours.
        if let old = try? Data(contentsOf: url), old == data { return }
        try? data.write(to: url, options: .atomic)
    }

    /// False when the App Group container isn't available, so the app and its extensions can't
    /// see each other's data.
    public var usesAppGroup: Bool { defaultsSuite != nil }
    private var defaults: UserDefaults? { defaultsSuite.flatMap { UserDefaults(suiteName: $0) } }

    // Run-up index log switch (session 10): off by default; a device that already had run-up logs before the
    // switch existed starts with it on, so the developer's winter comparison carries on (user's choice).
    public static let runUpLoggingKey = "runUpLogging"

    public var runUpLoggingEnabled: Bool {
        // No App Group (tests, unsigned builds): log, as before the switch existed.
        guard let defaults else { return true }
        if let on = defaults.object(forKey: Self.runUpLoggingKey) as? Bool { return on }
        let had = !runUpLogFiles().isEmpty
        defaults.set(had, forKey: Self.runUpLoggingKey)
        return had
    }

    /// Turning it off deletes every run-up log on this device.
    public func setRunUpLogging(_ on: Bool) {
        defaults?.set(on, forKey: Self.runUpLoggingKey)
        if !on { for f in runUpLogFiles() { try? FileManager.default.removeItem(at: f) } }
    }

    /// The run-up CSVs and their ".last" markers (only those: other files may share the folder).
    func runUpLogFiles() -> [URL] {
        let dir = directory.appendingPathComponent("logs", isDirectory: true)
        return ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("runup-") }
    }

    // Favorites
    // tvOS may purge files at any time (only UserDefaults is kept), so on Apple TV the favorites
    // also go in the group's UserDefaults, which the Top Shelf extension reads too.
    public func favorites() -> [Favorite] {
        #if os(tvOS)
        if let data = defaults?.data(forKey: "favorites"), let favs = try? Self.decoder().decode([Favorite].self, from: data) {
            return favs
        }
        #endif
        return read([Favorite].self, favoritesURL) ?? []
    }
    public func saveFavorites(_ favs: [Favorite]) {
        #if os(tvOS)
        if let data = try? Self.encoder.encode(favs) { defaults?.set(data, forKey: "favorites") }
        #endif
        write(favs, favoritesURL)
    }

    // My boat: one setting for every location. In UserDefaults (shared through the App Group) so it
    // survives tvOS cache purges; also a file for unsigned builds without a group.
    private var boatURL: URL { directory.appendingPathComponent("boat.json") }
    public func boat() -> Boat? {
        if let data = defaults?.data(forKey: "boat") { return try? Self.decoder().decode(Boat.self, from: data) }
        return read(Boat.self, boatURL)
    }
    public func saveBoat(_ boat: Boat?) {
        if let boat {
            if let data = try? Self.encoder.encode(boat) { defaults?.set(data, forKey: "boat") }
            write(boat, boatURL)
        } else {
            defaults?.removeObject(forKey: "boat")
            try? FileManager.default.removeItem(at: boatURL)
        }
    }

    // Tap-to-page widgets: the page each widget (kind, size and location) is on. It goes back to page 1
    // after `pageResetAfter`, so the most important item (warnings first) is what people see first.
    public static let pageResetAfter: TimeInterval = 10 * 60

    public func widgetPage(_ key: String, now: Date = .now) -> Int {
        guard let entry = defaults?.dictionary(forKey: "widgetPages")?[key] as? [Double], entry.count == 2,
              now.timeIntervalSince1970 - entry[1] < Self.pageResetAfter else { return 0 }
        return Int(entry[0])
    }

    /// Turns to the next page (wrapping back to page 1 after the last).
    public func advanceWidgetPage(_ key: String, count: Int, now: Date = .now) {
        guard let defaults else { return }
        let next = count > 0 ? (widgetPage(key, now: now) + 1) % count : 0
        var all = defaults.dictionary(forKey: "widgetPages") ?? [:]
        all[key] = [Double(next), now.timeIntervalSince1970]
        defaults.set(all, forKey: "widgetPages")
    }

    // Which alerts send notifications: Settings → Apps → Beach and Sea on iPhone and iPad (the settings
    // page writes to the App Group), the About screen on the Mac.
    public func alertNotificationMode() -> AlertNotificationMode {
        defaults?.string(forKey: AlertNotificationMode.key).flatMap(AlertNotificationMode.init) ?? .standard
    }

    // Alerts already notified, per location (shared, so the app and widgets don't both notify).
    public func notifiedAlerts(for id: String) -> Set<String>? {
        defaults?.stringArray(forKey: "notifiedAlerts.\(id)").map(Set.init)
    }
    public func saveNotifiedAlerts(_ ids: [String], for id: String) {
        defaults?.set(ids, forKey: "notifiedAlerts.\(id)")
    }

    /// Notifications for one location (session 11): paused for 24 hours or turned off from a notification's
    /// buttons or the location page. Stored as a time: 0 on, -1 off, else paused until then.
    public func locationAlerts(for id: String, now: Date = .now) -> LocationAlerts {
        let v = defaults?.double(forKey: "locationAlerts.\(id)") ?? 0
        if v < 0 { return .off }
        return v > now.timeIntervalSince1970 ? .paused(until: Date(timeIntervalSince1970: v)) : .on
    }
    public func setLocationAlerts(_ state: LocationAlerts, for id: String) {
        switch state {
        case .on: defaults?.removeObject(forKey: "locationAlerts.\(id)")
        case .off: defaults?.set(-1.0, forKey: "locationAlerts.\(id)")
        case .paused(let until): defaults?.set(until.timeIntervalSince1970, forKey: "locationAlerts.\(id)")
        }
    }

    // The location last opened in the app: Siri's fallback when there's no GPS fix.
    public func lastOpened() -> String? { defaults?.string(forKey: "lastOpened") }
    public func saveLastOpened(_ id: String) { defaults?.set(id, forKey: "lastOpened") }

    // Top Shelf diagnostics (Apple TV): what the extension did the last time it ran.
    public func topShelfStatus() -> TopShelfStatus? {
        defaults?.data(forKey: "topShelfStatus").flatMap { try? Self.decoder().decode(TopShelfStatus.self, from: $0) }
    }
    public func saveTopShelfStatus(_ status: TopShelfStatus) {
        if let data = try? Self.encoder.encode(status) { defaults?.set(data, forKey: "topShelfStatus") }
    }

    // Snapshots
    public func snapshot(for id: String) -> StationSnapshot? { read(StationSnapshot.self, snapshotURL(id)) }
    public func save(_ snap: StationSnapshot) { write(snap, snapshotURL(snap.key)) }
    public func deleteSnapshot(for id: String) { try? FileManager.default.removeItem(at: snapshotURL(id)) }

    // CO-OPS station list cache (for search)
    public struct StationList: Codable { public var fetchedAt: Date; public var stations: [TideStation] }
    public func stationList() -> StationList? { read(StationList.self, stationListURL) }
    public func saveStationList(_ stations: [TideStation], at date: Date = .now) { write(StationList(fetchedAt: date, stations: stations), stationListURL) }
}

public struct TopShelfStatus: Codable, Sendable {
    public var ran: Date
    public var locations: Int
    public var cards = 0
    public var problems: [String] = []
    public init(ran: Date, locations: Int) { self.ran = ran; self.locations = locations }
}
