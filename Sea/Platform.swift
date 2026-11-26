import SwiftUI
#if os(tvOS)
import TVServices
#else
import WidgetKit
#endif

/// Tells the system the saved locations or their data changed: widgets on iPhone/iPad/Mac,
/// the Top Shelf on Apple TV.
func reloadWidgets() {
    #if os(tvOS)
    TVTopShelfContentProvider.topShelfContentDidChange()
    #else
    WidgetCenter.shared.reloadAllTimelines()
    #endif
}

extension View {
    /// Text selection where the platform has it (not tvOS).
    @ViewBuilder func selectable() -> some View {
        #if os(tvOS)
        self
        #else
        textSelection(.enabled)
        #endif
    }

    /// On Apple TV, the remote can only scroll by moving focus, so blocks of plain text must be
    /// focusable or the screen can't scroll past them. Elsewhere this does nothing.
    func tvFocusable() -> some View { modifier(TVFocus()) }

    /// Rounded text fields where the platform has them (not tvOS).
    @ViewBuilder func roundedField() -> some View {
        #if os(tvOS)
        self
        #else
        textFieldStyle(.roundedBorder)
        #endif
    }
}

struct TVFocus: ViewModifier {
    #if os(tvOS)
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(focused ? Color.white.opacity(0.14) : .clear))
            .focusable()
            .focused($focused)
            .animation(.easeOut(duration: 0.15), value: focused)
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

#if os(tvOS)
/// tvOS has no GroupBox; this stands in for it with the same call syntax.
struct GroupBox<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(.secondary)
            content
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.06)))
    }
}
#endif

/// Splits NWS text at blank lines so each paragraph can take focus on Apple TV.
struct Paragraphs: View {
    let text: String

    var body: some View {
        #if os(tvOS)
        let parts = text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        ForEach(Array(parts.enumerated()), id: \.offset) { _, p in Text(p).tvFocusable() }
        #else
        Text(text)
        #endif
    }
}
