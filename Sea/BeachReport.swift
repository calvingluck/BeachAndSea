#if !os(tvOS)
import AppIntents
import CoreLocation
import TideKit

/// "Hey Siri, beach report in Beach and Sea": the brief spoken report (the widgets' wording) for the
/// nearest beach to where you are, saved or not, or for a saved location you name. A beach that
/// isn't saved yet is added to the list, as Add Location would (user's choice, session 9).
struct BeachReportIntent: AppIntent {
    static let title: LocalizedStringResource = "Beach report"
    static let description = IntentDescription("Hear the beach-safety report for the nearest beach, or for a saved location.")

    @Parameter(title: "Report", default: .beach)
    var report: ReportType

    @Parameter(title: "Location")
    var location: SavedLocationEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$report) report for \(\.$location)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        DiagnosticLog.log("Siri: \(report) report\(location == nil ? "" : " for a saved location")")
        let text = await BeachReport.text(report.speech, named: location?.id)
        return .result(dialog: "\(text)")
    }
}

struct BeachReportShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: BeachReportIntent(),
            phrases: [
                "Beach report in \(.applicationName)",
                "What's the beach report in \(.applicationName)",
                "\(.applicationName) beach report",
                "Beach report for \(\.$location) in \(.applicationName)",
                // "Waves report in Beach and Sea", and Wind, Weather, Sea (session 9).
                "\(\.$report) report in \(.applicationName)",
                "What's the \(\.$report) report in \(.applicationName)",
            ],
            shortTitle: "Beach report",
            systemImageName: "water.waves"
        )
    }
}

/// Which report: one per widget type, with that widget's spoken words.
enum ReportType: String, AppEnum {
    case beach, waves, wind, weather, sea

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Report"
    static let caseDisplayRepresentations: [ReportType: DisplayRepresentation] = [
        .beach: "Beach", .waves: "Waves", .wind: "Wind", .weather: "Weather", .sea: "Sea",
    ]

    var speech: Speech.Report { Speech.Report(rawValue: rawValue) ?? .beach }
}

/// A saved location, for "Beach report for Southbeach in Beach and Sea".
struct SavedLocationEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Location"
    static let defaultQuery = SavedLocationQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ f: Favorite) {
        id = f.id
        name = f.displayName
    }
}

struct SavedLocationQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [SavedLocationEntity] {
        SharedStore.shared.favorites().filter { identifiers.contains($0.id) }.map(SavedLocationEntity.init)
    }

    func suggestedEntities() async throws -> [SavedLocationEntity] {
        SharedStore.shared.favorites().map(SavedLocationEntity.init)
    }
}

@MainActor
enum BeachReport {
    static let gpsTimeout: TimeInterval = 5
    /// A fresh load for a new beach takes about 3 s; Siri waits this long before using saved data.
    static let loadTimeout: TimeInterval = 12
    /// A saved location this close to the nearest beach is that beach.
    static let sameBeachNM = 1.0

    static func text(_ kind: Speech.Report = .beach, named id: String?) async -> String {
        let model = AppModel.shared
        let store = SharedStore.shared
        if let id, let f = model.favorites.first(where: { $0.id == id }) {
            return await report(f, kind, pick: .named)
        }
        if let here = await CurrentLocation().quick(timeout: gpsTimeout),
           let f = await nearest(to: here.coordinate) {
            return await report(f.0, kind, pick: .nearest(miles: f.1))
        }
        if let id = store.lastOpened(), let f = model.favorites.first(where: { $0.id == id }) {
            return await report(f, kind, pick: .lastOpened)
        }
        if let f = model.favorites.first { return await report(f, kind, pick: .firstSaved) }
        return Speech.noLocationNoSaved
    }

    /// The nearest beach and its distance in miles: a saved location at that beach, or a new one
    /// added the way Add Location does.
    private static func nearest(to c: CLLocationCoordinate2D) async -> (Favorite, Double)? {
        let model = AppModel.shared
        guard let beach = await Task.detached(operation: { Coast.shared.nearestBeach(latitude: c.latitude, longitude: c.longitude) }).value
        else { return nil }
        let miles = beach.distanceNM * 1.15078
        if let saved = model.favorites
            .map({ ($0, Geo.distanceNM(lat1: beach.latitude, lon1: beach.longitude, lat2: $0.latitude, lon2: $0.longitude)) })
            .filter({ $0.1 <= sameBeachNM }).min(by: { $0.1 < $1.1 }) {
            return (saved.0, miles)
        }
        await model.loadStationsIfNeeded()
        guard let station = model.allStations.best(forLatitude: beach.latitude, longitude: beach.longitude) else { return nil }
        let name = await Geocode.name(latitude: beach.latitude, longitude: beach.longitude) ?? station.displayName
        return (model.addLocation(name: name, beach: beach, station: station, refreshNow: false), miles)
    }

    private static func report(_ f: Favorite, _ kind: Speech.Report, pick: Speech.Pick) async -> String {
        let model = AppModel.shared
        let work = Task { await model.refresh(f) }
        await wait(for: work, upTo: loadTimeout)
        guard let snap = model.snapshots[f.id], snap.tide != nil || snap.buoy != nil else {
            return Speech.couldNotLoad(f.displayName)
        }
        return Speech().report(kind, snap.display(at: .now), boat: model.boat, pick: pick)
    }

    /// Waits for `work` to finish or for `seconds`, whichever comes first, without cancelling it,
    /// so a slow load still completes and saves for the app and widgets.
    private static func wait(for work: Task<Void, Never>, upTo seconds: TimeInterval) async {
        final class Once: @unchecked Sendable {
            private var c: CheckedContinuation<Void, Never>?
            private let lock = NSLock()
            init(_ c: CheckedContinuation<Void, Never>) { self.c = c }
            func resume() {
                lock.lock(); let c = self.c; self.c = nil; lock.unlock()
                c?.resume()
            }
        }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let once = Once(c)
            Task { await work.value; once.resume() }
            Task { try? await Task.sleep(for: .seconds(seconds)); once.resume() }
        }
    }
}
#endif
