import SwiftUI
import TideKit
#if os(iOS)
import UIKit
import AudioToolbox
#elseif os(macOS)
import AppKit
#endif

/// A vibration and sound when a refresh finds an alert the user hasn't been told about (user-approved,
/// session 6). Widgets can't do this; only the open app can. Each alert sounds once, ever.
///   - New red alert (tsunami, sneaker waves, any Warning) or bar closed: strong vibration + alert sound
///     (iPhone; the sound follows the Silent switch), alert sound on the Mac.
///   - New advisory, watch or statement, or bar restricted: one light vibration (iPhone only).
///   - VoiceOver announces each new alert. Nothing on Apple TV.
@MainActor
enum AlertFeedback {
    static let settingKey = "alertFeedback"

    struct New {
        var strong: Bool
        var spoken: [String]
    }

    /// The alerts in `d` not yet seen for this location, and marks them seen.
    static func takeNew(_ d: StationSnapshot.Display, favoriteID: String, defaults: UserDefaults = .standard) -> New? {
        let speech = Speech()
        var items: [(id: String, strong: Bool, line: String)] = d.warnings.map { w in
            // The bar's id includes its status, so restricted → closed counts as new.
            let id = w.kind == .bar ? "bar|\(w.title)|\(w.detail ?? "")" : w.id
            let closed = w.kind == .bar && w.detail?.lowercased().hasPrefix("closed") == true
            return (id, w.kind == .bar ? closed : w.isRed, speech.warningLine(w, now: d.date))
        }
        items += d.otherAlerts.map { ($0.id, AlertSeverity(event: $0.event) == .warning, speech.alertLine($0, now: d.date)) }

        let key = "seenAlerts.\(favoriteID)"
        let seen = Set(defaults.stringArray(forKey: key) ?? [])
        let fresh = items.filter { !seen.contains($0.id) }
        // Remember only current alerts, so the list doesn't grow forever.
        defaults.set(items.map(\.id), forKey: key)
        guard !fresh.isEmpty else { return nil }
        return New(strong: fresh.contains { $0.strong }, spoken: fresh.map { "New alert: \($0.line)" })
    }

    static func play(_ new: New) {
        #if os(iOS)
        if new.strong {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            AudioServicesPlaySystemSound(1005)
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        #elseif os(macOS)
        if new.strong { NSSound.beep() }
        #endif
        #if !os(tvOS)
        AccessibilityNotification.Announcement(new.spoken.joined(separator: " ")).post()
        #endif
    }
}
