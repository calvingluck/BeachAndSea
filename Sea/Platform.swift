import SwiftUI
import TideKit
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
            // One VoiceOver stop that reads everything in the block, not just its last line.
            .accessibilityElement(children: .combine)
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
/// Text shown exactly as written (NOAA's text verbatim); VoiceOver hears abbreviations in words:
/// "knots" not "kilotons", "nautical miles", "51 minutes ago", "west-southwest".
struct SpokenText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).accessibilityLabel(Text(spoken: Speech.spokenAbbreviations(text)))
    }
}

/// The app's own sentences, spoken with full names ("National Weather Service", not "NWS").
/// Never for NOAA's text, which is only spelled out as in `SpokenText`.
struct OwnText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).accessibilityLabel(Text(spoken: Speech.ownText(text)))
    }
}

struct Paragraphs: View {
    let text: String
    /// A small heading shown above the text (on Apple TV, in the first paragraph's block so it's read first).
    var heading: String? = nil

    private var headingText: some View {
        Text(heading ?? "").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }

    var body: some View {
        #if os(tvOS)
        let parts = text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
            VStack(alignment: .leading, spacing: 6) {
                if i == 0, heading != nil { headingText }
                SpokenText(p)
            }
            .tvFocusable()
        }
        #else
        if heading != nil { headingText }
        SpokenText(text)
        #endif
    }
}

/// The user's notice on experimental figures (session 6).
struct ExperimentalNote: View {
    static let text = "EXPERIMENTAL AND NOT OFFICIAL! Please share feedback."

    var body: some View {
        #if os(tvOS)
        // Apple TV has no web browser.
        let text = Text(Self.text)
        #else
        // "Please share feedback." opens the website's Support section.
        let text = Text((try? AttributedString(markdown: "EXPERIMENTAL AND NOT OFFICIAL! [Please share feedback.](\(AppLinks.support.absoluteString))")) ?? AttributedString(Self.text))
        #endif
        Label { text } icon: { Image(systemName: "exclamationmark.triangle.fill") }
            .font(.callout.weight(.bold))
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .tvFocusable()
    }
}

/// A titled section box whose title is a VoiceOver heading, so the rotor can jump between sections.
/// `spoken` replaces a title with symbols or codes ("DPD÷WVHT ratio" → "Dominant wave period divided by wave height ratio").
struct HeadedBox<Content: View>: View {
    let title: String
    var spoken: String?
    /// Shown above the title, e.g. the experimental notice.
    var experimental = false
    let content: Content

    init(_ title: String, spoken: String? = nil, experimental: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.spoken = spoken
        self.experimental = experimental
        self.content = content()
    }

    private var heading: some View {
        Text(title)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel(Text(spoken: spoken ?? title))
    }

    var body: some View {
        #if os(tvOS)
        VStack(alignment: .leading, spacing: 12) {
            if experimental { ExperimentalNote() }
            // Selectable, so VoiceOver on the Apple TV stops on it and reads it as a heading.
            heading.font(.headline).foregroundStyle(.secondary).tvFocusable()
            content
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.06)))
        #else
        GroupBox { content } label: {
            if experimental {
                VStack(alignment: .leading, spacing: 6) {
                    ExperimentalNote()
                    heading
                }
            } else {
                heading
            }
        }
        #endif
    }
}

