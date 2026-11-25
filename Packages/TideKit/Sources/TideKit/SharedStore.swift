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
            directory = url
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

    // Favorites
    public func favorites() -> [Favorite] { read([Favorite].self, favoritesURL) ?? [] }
    public func saveFavorites(_ favs: [Favorite]) { write(favs, favoritesURL) }

    // Snapshots
    public func snapshot(for id: String) -> StationSnapshot? { read(StationSnapshot.self, snapshotURL(id)) }
    public func save(_ snap: StationSnapshot) { write(snap, snapshotURL(snap.key)) }
    public func deleteSnapshot(for id: String) { try? FileManager.default.removeItem(at: snapshotURL(id)) }

    // CO-OPS station list cache (for search)
    public struct StationList: Codable { public var fetchedAt: Date; public var stations: [TideStation] }
    public func stationList() -> StationList? { read(StationList.self, stationListURL) }
    public func saveStationList(_ stations: [TideStation], at date: Date = .now) { write(StationList(fetchedAt: date, stations: stations), stationListURL) }
}
