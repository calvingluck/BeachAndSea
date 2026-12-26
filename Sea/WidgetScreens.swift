import SwiftUI
import TideKit
import TideUI

/// One widget preview, and the screen its "more details" link opens (user, December 22, 2026).
struct WidgetPage: Hashable, Identifiable {
    enum Kind: CaseIterable {
        case beach, sea, weather, wind, waves

        var name: String {
            switch self {
            case .beach: "Beach"
            case .sea: "Sea"
            case .weather: "Sea Weather"
            case .wind: "Sea Wind"
            case .waves: "Sea Waves"
            }
        }

        var graph: SeaGraph? {
            switch self {
            case .weather: .weather
            case .wind: .wind
            case .waves: .waves
            case .beach, .sea: nil
            }
        }

        var text: WidgetText {
            switch self {
            case .beach: WidgetText(.beach)
            case .sea: WidgetText(.sea)
            case .weather: WidgetText(.weather)
            case .wind: WidgetText(.wind)
            case .waves: WidgetText(.waves)
            }
        }
    }

    enum Size: String {
        case extraLarge = "extra-large", large, medium, small
    }

    let kind: Kind, size: Size
    var id: Self { self }

    /// "Sea Wind widget"; on Apple TV, "Sea card".
    var title: String {
        #if os(tvOS)
        "\(kind.name) card"
        #else
        "\(kind.name) widget"
        #endif
    }

    /// By size, largest first (user's choice A).
    @MainActor static var previews: [WidgetPage] {
        let extra: [WidgetPage] = WidgetMetrics.hasExtraLarge ? [.init(kind: .beach, size: .extraLarge), .init(kind: .sea, size: .extraLarge)] : []
        return extra + Kind.allCases.map { .init(kind: $0, size: .large) }
            + [Size.medium, .small].flatMap { s in Kind.allCases.filter { $0 != .sea }.map { .init(kind: $0, size: s) } }
    }
}

/// The widget as it looks on the Home Screen.
struct WidgetPreview: View {
    let page: WidgetPage
    let d: StationSnapshot.Display
    let boat: Boat?
    /// The room there is; a wider widget is scaled down to it.
    var width: CGFloat = .infinity

    var body: some View {
        #if os(tvOS)
        Group {
            if page.kind == .sea { ExtraLargeSeaView(d, boat: boat, pager: .disabled) } else { ExtraLargeTideView(d, pager: .disabled) }
        }
        .padding(36)
        .frame(width: 1280, height: 720, alignment: .topLeading)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 24))
        .environment(\.colorScheme, .dark)
        #else
        let size = page.pointSize
        let scale = width > 0 ? min(1, width / size.width) : 1
        widget
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
        #endif
    }

    #if !os(tvOS)
    @ViewBuilder private var widget: some View {
        switch page.size {
        case .extraLarge:
            WidgetFrame(size: WidgetMetrics.extraLarge) {
                if page.kind == .sea { ExtraLargeSeaView(d, boat: boat) } else { ExtraLargeTideView(d) }
            }
        case .large:
            WidgetFrame(size: WidgetMetrics.large) {
                if let g = page.kind.graph { LargeTopicSeaView(d, graph: g, boat: boat) }
                else if page.kind == .sea { LargeSeaView(d, boat: boat) }
                else { LargeTideView(d) }
            }
        case .medium:
            WidgetFrame(size: WidgetMetrics.medium) {
                if let g = page.kind.graph { MediumSeaView(d, graph: g, boat: boat) } else { MediumTideView(d) }
            }
        case .small:
            WidgetFrame(size: WidgetMetrics.small, padding: SmallTideView.margin) {
                if let g = page.kind.graph { SmallSeaView(d, graph: g, boat: boat) } else { SmallTideView(d) }
            }
        }
    }
    #endif
}

#if !os(tvOS)
extension WidgetPage {
    @MainActor var pointSize: CGSize {
        switch size {
        case .extraLarge: WidgetMetrics.extraLarge
        case .large: WidgetMetrics.large
        case .medium: WidgetMetrics.medium
        case .small: WidgetMetrics.small
        }
    }
}
#endif

/// "... more widgets >": Beach Glance and Beach Value (user's choice B). Not on Apple TV.
struct MoreWidgets: View {
    let d: StationSnapshot.Display

    var body: some View {
        #if !os(tvOS)
        FlowRow {
            labeled(Self.glanceTitle) {
                WidgetFrame(size: WidgetMetrics.small) { GlanceView(d) }.accessibilityElement(children: .combine)
            }
            #if os(iOS)
            labeled("Beach Glance: Lock Screen") { lockScreen {
                Text("In the date line").font(.caption).foregroundStyle(.white.opacity(0.8))
                GlanceInlineView(d).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                    .dynamicTypeSize(...DynamicTypeSize.large)   // the Lock Screen's own size doesn't grow
                HStack(spacing: 14) {
                    GlanceRectangularView(d).frame(width: 172, height: 76)
                    GlanceCircularView(d).frame(width: 76, height: 76)
                }
            } }
            labeled("Beach Value: Lock Screen", note: "One widget: add it once for each value you want") { lockScreen {
                HStack(spacing: 10) {
                    ForEach([BeachValue.waveHeight, .gust, .seaTemperature, .nextLow], id: \.self) { ValueCircularView($0, d).frame(width: 66, height: 66) }
                }
                ValueRectangularView(.nextHigh, d).frame(width: 172, height: 76, alignment: .leading)
            } }
            #endif
        }
        #endif
    }

    #if os(iOS)
    private static let glanceTitle = "Beach Glance: Home Screen and CarPlay"
    #else
    private static let glanceTitle = "Beach Glance"
    #endif

    /// Which widget a picture shows and where it goes: without it, one Beach Value widget looked like several.
    private func labeled<V: View>(_ title: String, note: String? = nil, @ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if let note { Text(note).font(.subheadline) }
            content()
        }
        .frame(width: 320, alignment: .leading)   // fixed, so FlowRow measures the wrapped height at large text
        .padding(.bottom, 8)
    }

    /// Lock Screen widgets in white on a dark picture, as on the device.
    private func lockScreen<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 14) { content() }
            .padding(16)
            .frame(width: 320, alignment: .leading)
            .background(LinearGradient(colors: [Color(red: 0.08, green: 0.2, blue: 0.32), Color(red: 0.02, green: 0.07, blue: 0.14)], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .environment(\.colorScheme, .dark)
            .foregroundStyle(.white)
    }
}

/// "... more details and descriptions >" under a widget, and "... more widgets >" after the last one.
struct WidgetLink: View {
    let screen: DetailScreen
    let text: String
    let spoken: String
    let names: [String]

    init(_ page: WidgetPage) {
        screen = .widget(page)
        text = page.size == .small ? "... more details" : "... more details and descriptions"
        #if os(tvOS)
        spoken = "More details and descriptions for the \(page.title)"
        #else
        spoken = "More details and descriptions for the \(page.size.rawValue) \(page.title)"
        #endif
        names = ["\(page.kind.name) \(page.size.rawValue) details", "More details"]
    }

    static let moreWidgets = WidgetLink(screen: .moreWidgets, text: "... more widgets", spoken: "More widgets", names: ["More widgets"])

    private init(screen: DetailScreen, text: String, spoken: String, names: [String]) {
        self.screen = screen
        self.text = text
        self.spoken = spoken
        self.names = names
    }

    var body: some View {
        NavigationLink(value: screen) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(text)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
            }
            .font(.callout)
            .foregroundStyle(Color.accentColor)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(DetailRowStyle())
        .accessibilityLabel(spoken)
        .accessibilityInputLabels(names)
    }
}
