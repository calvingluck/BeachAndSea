import SwiftUI
import TideKit
#if canImport(WidgetKit) && !os(tvOS)
import WidgetKit
#endif
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Colors tuned for reading outdoors in bright sun: darker in light mode, unchanged in dark mode.
public enum Contrast {
    /// Secondary text: darker grey than the system's in light mode.
    public static let secondary: Color = {
        #if canImport(UIKit)
        Color(UIColor { $0.userInterfaceStyle == .dark ? .secondaryLabel : UIColor(white: 0.30, alpha: 1) })
        #elseif canImport(AppKit)
        Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .secondaryLabelColor : NSColor(white: 0.30, alpha: 1) })
        #else
        Color("ContrastSecondary", bundle: .module)  // Android: light/dark color set in Module.xcassets
        #endif
    }()

    /// Tide and wave-height teal: deeper in light mode so it holds up in sunlight.
    public static let teal: Color = {
        #if canImport(UIKit)
        Color(UIColor { $0.userInterfaceStyle == .dark ? .systemTeal : UIColor(red: 0.0, green: 0.46, blue: 0.52, alpha: 1) })
        #elseif canImport(AppKit)
        Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .systemTeal : NSColor(red: 0.0, green: 0.46, blue: 0.52, alpha: 1) })
        #else
        Color("ContrastTeal", bundle: .module)
        #endif
    }()

    /// One color in light mode, another in dark (0xRRGGBB).
    static func adaptive(light: UInt32, dark: UInt32, android name: String) -> Color {
        #if os(Android)
        return Color(name, bundle: .module)
        #else
        func rgb(_ v: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat((v >> 16) & 0xFF) / 255, CGFloat((v >> 8) & 0xFF) / 255, CGFloat(v & 0xFF) / 255)
        }
        let l = rgb(light), d = rgb(dark)
        #if canImport(UIKit)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: d.0, green: d.1, blue: d.2, alpha: 1) : UIColor(red: l.0, green: l.1, blue: l.2, alpha: 1) })
        #elseif canImport(AppKit)
        return Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(red: d.0, green: d.1, blue: d.2, alpha: 1) : NSColor(red: l.0, green: l.1, blue: l.2, alpha: 1) })
        #endif
        #endif
    }

    // Session 7 chart colors. Lines need 3:1 against the widget background, text 4.5:1; each pair
    // below meets both in its own mode (checked against white and #1C1C1E).
    /// Run-up index (purple): 6.5:1 light, 6.3:1 dark.
    public static let runUp = adaptive(light: 0x7B3FB8, dark: 0xC77DFF, android: "ContrastRunUp")
    /// DPD ÷ WVHT lane (yellow in dark mode; dark gold in light mode, where yellow can't be read).
    public static let ratio = adaptive(light: 0x8A6D00, dark: 0xFFD60A, android: "ContrastRatio")
    /// Chance of rain bars and label.
    public static let rain = adaptive(light: 0x0A6FB0, dark: 0x5AC8FA, android: "ContrastRain")
    /// "Feels like": magenta #D63AAF (user's choice, session 7), about 4.1:1 in both modes; its text
    /// uses a slightly deeper or lighter magenta to reach 4.5:1.
    public static let feelsLike = Color(red: 0xD6 / 255, green: 0x3A / 255, blue: 0xAF / 255)
    public static let feelsLikeText = adaptive(light: 0xB8308F, dark: 0xE36BC4, android: "ContrastFeelsLikeText")
}

/// Severity by shape as well as color, so it survives color blindness, tinted Home Screens and red
/// filters: a dark outline around the shape and a white symbol inside.
/// Octagon = warning, triangle = advisory (and sneaker waves), square "i" = watch or statement.
public struct SeverityBadge: View {
    let severity: AlertSeverity
    let red: Bool

    public init(_ severity: AlertSeverity, red: Bool = false) {
        self.severity = severity
        self.red = red
    }

    public init(_ w: BeachWarning) {
        self.init(w.severity, red: w.isRed)
    }

    private var filled: String {
        switch severity {
        case .warning: "exclamationmark.octagon.fill"
        case .advisory: "exclamationmark.triangle.fill"
        case .statement: "info.square.fill"
        }
    }

    private var outline: String {
        switch severity {
        case .warning: "octagon"
        case .advisory: "triangle"
        case .statement: "square"
        }
    }

    private var fill: Color {
        if red { return .red }
        return switch severity {
        case .warning: .red
        case .advisory: .orange
        case .statement: .blue
        }
    }

    public var body: some View {
        #if os(Android)
        DrawnSeverityBadge(severity: severity, fill: fill)  // Skip trial: drawn shapes, see Portability.swift
            .accessibilityHidden(true)
        #else
        Image(systemName: filled)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, fill)
            .overlay(Image(systemName: outline).fontWeight(.heavy).foregroundStyle(.primary))
            .accentable()
            .accessibilityHidden(true)  // the text next to it says the same thing
        #endif
    }
}

extension View {
    /// On tinted and clear Home Screens, StandBy and CarPlay, the system draws widgets in one or two
    /// tones; marks with meaning (severity shapes, ROUGH, boat status) go in the accent tone.
    @ViewBuilder func accentable() -> some View {
        #if canImport(WidgetKit) && !os(tvOS)
        widgetAccentable()
        #else
        self
        #endif
    }
}
