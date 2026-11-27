import AppIntents
import TideKit
import WidgetKit

/// A saved location, offered in the widget's "Edit Widget" picker.
struct StationEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Location"
    static let defaultQuery = StationQuery()

    var id: String
    var name: String
    var tideStation: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(tideStation)")
    }

    init(_ favorite: Favorite) {
        id = favorite.id
        name = favorite.displayName
        tideStation = "Tide: \(favorite.station.displayName)"
    }
}

struct StationQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [StationEntity] {
        SharedStore.shared.favorites().filter { identifiers.contains($0.id) }.map(StationEntity.init)
    }

    func suggestedEntities() async throws -> [StationEntity] {
        SharedStore.shared.favorites().map(StationEntity.init)
    }

    func defaultResult() async -> StationEntity? {
        SharedStore.shared.favorites().first.map(StationEntity.init)
    }
}

struct SelectStationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Location"
    static let description = IntentDescription("Choose one of your saved locations. Add locations in the Beach & Sea app.")

    @Parameter(title: "Location")
    var station: StationEntity?
}

/// Tap-to-page: the page number in a widget's corner runs this to show the next page.
struct NextPageIntent: AppIntent {
    static let title: LocalizedStringResource = "Next page"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var key: String
    @Parameter(title: "Pages") var count: Int

    init() {}

    init(key: String, count: Int) {
        self.key = key
        self.count = count
    }

    func perform() async throws -> some IntentResult {
        SharedStore.shared.advanceWidgetPage(key, count: count)
        return .result()
    }
}

