import Foundation

/// The user's choice of which alerts send notifications (user-approved labels, session 9).
public enum AlertNotificationMode: String, CaseIterable, Sendable {
    case standard, allUrgent, warningsOnly

    public static let key = "alertNotifications"

    public var title: String {
        switch self {
        case .standard: "Warnings urgent, advisories quiet"
        case .allUrgent: "Every alert urgent"
        case .warningsOnly: "Warnings only"
        }
    }

    public static let footer = "Urgent (Time Sensitive) gets through Focus and can be announced by Siri. Sneaker waves and bar closures count as warnings."

    public enum Level: Sendable, Equatable { case urgent, quiet, none }

    /// `isWarning`: a red alert (tsunami, sneaker waves, any Warning) or the bar restricted or closed.
    public func level(isWarning: Bool, severity: AlertSeverity) -> Level {
        switch self {
        case .allUrgent: .urgent
        case .warningsOnly: isWarning ? .urgent : .none
        case .standard: isWarning ? .urgent : severity == .advisory ? .quiet : .none
        }
    }
}

/// One location's notifications: on, paused until a time, or off (`SharedStore.locationAlerts`).
public enum LocationAlerts: Equatable, Sendable {
    case on, paused(until: Date), off
}

#if canImport(UserNotifications) && !os(tvOS)
import UserNotifications

/// Posts a notification for each alert not yet notified for a location (user-approved, session 9):
/// title the location, body the read-aloud line. Run by the app and by the widgets after each refresh;
/// the shared "notified" list keeps them from both notifying.
public enum AlertNotifier {
    public static let locationKey = "favoriteID"

    struct Item: Equatable {
        var id: String
        var isWarning: Bool
        var severity: AlertSeverity
        var line: String
    }

    static func items(_ d: StationSnapshot.Display, speech: Speech = Speech()) -> [Item] {
        d.warnings.map { w in
            // The bar's id includes its status, so restricted → closed notifies again.
            Item(id: w.kind == .bar ? "bar|\(w.title)|\(w.detail ?? "")" : w.id,
                 isWarning: w.isRed || w.kind == .bar, severity: w.severity, line: speech.warningLine(w, now: d.date))
        } + d.otherAlerts.map { a in
            let s = AlertSeverity(event: a.event)
            return Item(id: a.id, isWarning: s == .warning, severity: s, line: speech.alertLine(a, now: d.date))
        }
    }

    /// Each location's notifications carry its own buttons (registered by the app with its name):
    /// pause that location for 24 hours, or turn its alerts off (session 11).
    public static func category(for favoriteID: String) -> String { "alerts.\(favoriteID)" }
    public static let pauseAction = "pause24"
    public static let offAction = "off"
    public static let pauseLength: TimeInterval = 24 * 3600

    public static func check(_ snap: StationSnapshot, favoriteID: String, now: Date = .now,
                             store: SharedStore = .shared) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        // Not allowed yet: leave the list alone, so turning notifications on still reports current alerts.
        guard status != .notDetermined, status != .denied else { return }
        let d = snap.display(at: now)
        let all = items(d)
        let previous = store.notifiedAlerts(for: favoriteID)
        // Remember only current alerts, so the list doesn't grow forever.
        store.saveNotifiedAlerts(all.map(\.id), for: favoriteID)
        // The first check after notifications are allowed, or for a newly added location, only notes
        // the alerts already in effect: they're in the app, widgets and Siri (user's choice, session 9).
        guard let seen = previous else { return }
        // Paused or off: completely silent (user's choice); alerts that start meanwhile count as seen,
        // so resuming doesn't bring a burst.
        guard store.locationAlerts(for: favoriteID, now: now) == .on else { return }
        let mode = store.alertNotificationMode()
        for item in all where !seen.contains(item.id) {
            let level = mode.level(isWarning: item.isWarning, severity: item.severity)
            guard level != .none else { continue }
            let c = UNMutableNotificationContent()
            c.title = d.stationName
            c.body = item.line
            c.threadIdentifier = favoriteID
            c.categoryIdentifier = category(for: favoriteID)
            c.userInfo = [locationKey: favoriteID]
            c.interruptionLevel = level == .urgent ? .timeSensitive : .active
            if level == .urgent { c.sound = .default }
            // The same identifier from the app and a widget replaces rather than duplicates.
            let req = UNNotificationRequest(identifier: "\(favoriteID)|\(item.id)", content: c, trigger: nil)
            try? await center.add(req)
            DiagnosticLog.log("Notified \(level == .urgent ? "(urgent) " : "")\(DiagnosticLog.label(for: favoriteID)): \(item.line)")
        }
    }
}
#endif
