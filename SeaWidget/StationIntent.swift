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
    static let description = IntentDescription("Choose one of your saved locations. Add locations in the Beach and Sea app.")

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


#if os(iOS)
/// The Beach Value widget's choices (session 9).
enum ValueChoice: String, AppEnum {
    case waveHeight, dominantPeriod, averagePeriod, ratio, runUp, swellHeight, swellPeriod
    case windSpeed, gust, windDirection
    case airTemperature, seaTemperature, feelsLike, pressure
    case tideNow, nextHigh, nextLow, nextTide
    case alerts

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Value"
    static let caseDisplayRepresentations: [ValueChoice: DisplayRepresentation] = [
        .waveHeight: "Wave height (WVHT)", .dominantPeriod: "Dominant wave period (DPD)",
        .averagePeriod: "Average wave period (APD)", .ratio: "DPD÷WVHT ratio",
        .runUp: "Run-up index (experimental)", .swellHeight: "Swell height (SwH)", .swellPeriod: "Swell period (SwP)",
        .windSpeed: "Wind speed (WSPD)", .gust: "Wind gust (GST)", .windDirection: "Wind direction (WDIR)",
        .airTemperature: "Air temperature", .seaTemperature: "Sea temperature", .feelsLike: "Feels like",
        .pressure: "Air pressure (PRES)", .tideNow: "Tide now", .nextHigh: "Next high tide",
        .nextLow: "Next low tide", .nextTide: "Next tide", .alerts: "Active alerts",
    ]

    var beachValue: BeachValue { BeachValue(rawValue: rawValue) ?? .waveHeight }
}

struct SelectValueIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Value"
    static let description = IntentDescription("Choose a saved location and the reading to show.")

    @Parameter(title: "Location")
    var station: StationEntity?

    @Parameter(title: "Value", default: .waveHeight)
    var value: ValueChoice
}
#endif
