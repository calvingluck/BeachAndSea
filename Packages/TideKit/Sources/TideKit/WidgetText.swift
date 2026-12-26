import Foundation

/// What each widget shows and what it is for: one text file per widget kind (user's choice E, December 22, 2026),
/// in Resources/WidgetText. Paragraphs are separated by blank lines; "---" separates the description from the
/// introduction, which the app shows last.
public struct WidgetText: Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case beach = "Beach", sea = "Sea", weather = "SeaWeather", wind = "SeaWind", waves = "SeaWaves", glance = "BeachGlance", value = "BeachValue"
    }

    public let description: [String]
    public let introduction: [String]

    public init(_ kind: Kind) {
        let url = Bundle.module.url(forResource: kind.rawValue, withExtension: "txt")
        self.init(url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
    }

    init(_ file: String) {
        let parts = file.components(separatedBy: "\n---\n").map {
            $0.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        description = parts.first ?? []
        introduction = parts.count > 1 ? parts[1] : []
    }

    #if os(macOS)
    public static let howToAdd = "To add it: Control-click the desktop, choose Edit Widgets, and search for Beach and Sea. Then Control-click the widget, choose Edit Widget, and pick a location."
    #elseif os(tvOS)
    public static let howToAdd = "This card appears at the top of the Home Screen when Beach and Sea is in the top row of apps and you move to it."
    #else
    public static let howToAdd = "To add it: touch and hold an empty part of the Home Screen, tap Edit, then Add Widget, and search for Beach and Sea. Then touch and hold the widget, tap Edit Widget, and pick a location."
    #endif
}
