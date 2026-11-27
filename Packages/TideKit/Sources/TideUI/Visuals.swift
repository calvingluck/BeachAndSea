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
        #endif
    }()

    /// Tide and wave-height teal: deeper in light mode so it holds up in sunlight.
    public static let teal: Color = {
        #if canImport(UIKit)
        Color(UIColor { $0.userInterfaceStyle == .dark ? .systemTeal : UIColor(red: 0.0, green: 0.46, blue: 0.52, alpha: 1) })
        #elseif canImport(AppKit)
        Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .systemTeal : NSColor(red: 0.0, green: 0.46, blue: 0.52, alpha: 1) })
        #endif
    }()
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
        Image(systemName: filled)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, fill)
            .overlay(Image(systemName: outline).fontWeight(.heavy).foregroundStyle(.primary))
            .accentable()
            .accessibilityHidden(true)  // the text next to it says the same thing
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
