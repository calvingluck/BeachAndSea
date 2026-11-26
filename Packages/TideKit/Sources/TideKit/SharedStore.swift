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
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            #if os(tvOS)
            // tvOS only lets apps write files in Caches (which it may empty when space is short).
            directory = url.appendingPathComponent("Library/Caches/BeachCast", isDirectory: true)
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
    public init(directory: URL) {
        self.directory = directory
        defaultsSuite = nil
        try? FileManager.default.createDirectory(at: directory.appendingPathComponent("snapshots"), withIntermediateDirectories: true)
    }

    private var favoritesURL: URL { directory.appendingPathComponent("favorites.json") }
    private var stationListURL: URL { directory.appendingPathComponent("coops-stations.json") }
    private func snapshotURL(_ id: String) -> URL { directory.appendingPathComponent("snapshots/\(id).json") }

    private static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; return e }()
    private static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d }

    private func read<T: Decodable>(_ type: T.Type, _ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder().decode(type, from: data)
    }

    private func write<T: Encodable>(_ value: T, _ url: URL) {
        guard let data = try? Self.encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// False when the App Group container isn't available, so the app and its extensions can't
    /// see each other's data.
    public var usesAppGroup: Bool { defaultsSuite != nil }
    private var defaults: UserDefaults? { defaultsSuite.flatMap { UserDefaults(suiteName: $0) } }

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
