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

    /// An alert's key across NWS updates (code review, session 13): NWS gives every update of an alert
    /// (continued, extended) a new id, so the id notified again each time. The key is the name and the NWS
    /// event (VTEC), else the start: an extension can move the start (Hazardous Seas Warning, Dec 10, 2026:
    /// 10:00 AM, then 11:05 AM), which notified again. "v3|" marks the format.
    static func key(_ event: String, _ start: Date?, eventKey: String? = nil) -> String {
        "v3|\(event)|" + (eventKey ?? "\(start.map { Int($0.timeIntervalSince1970) } ?? 0)")
    }

    /// A bar's key: its name and status only (1.0.1; user-approved December 12, 2026). Restricted ↔ closed
    /// notifies again; a reworded or changed size limit doesn't (Depoe Bay notified 3 times as the Coast Guard
    /// wrote "30'", "30ft" and "30 feet"). Until 1.0.1 the key ended with the whole detail.
    static func barKey(_ title: String, _ detail: String?) -> String {
        "v3|bar|\(title)|" + (detail?.hasPrefix("Closed") == true ? "Closed" : "Restricted")
    }

    /// Converts bar keys saved before 1.0.1 ("v3|bar|<title>|Restricted – 30ft recreational") to `barKey`,
    /// so the update doesn't notify a restriction already notified.
    static func migrated(_ seen: Set<String>) -> Set<String> {
        Set(seen.map { s in
            guard s.hasPrefix("v3|bar|") else { return s }
            let parts = s.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false)
            guard parts.count == 4 else { return s }
            return barKey(String(parts[2]), String(parts[3]))
        })
    }

    static func items(_ d: StationSnapshot.Display, speech: Speech = Speech()) -> [Item] {
        d.warnings.map { w in
            Item(id: w.kind == .bar ? barKey(w.title, w.detail) : key(w.title, w.start, eventKey: w.eventKey),
                 isWarning: w.isRed || w.kind == .bar, severity: w.severity, line: speech.warningLine(w, now: d.date))
        } + d.otherAlerts.map { a in
            let s = AlertSeverity(event: a.event)
            return Item(id: key(a.event, a.onset, eventKey: a.eventKey), isWarning: s == .warning, severity: s, line: speech.alertLine(a, now: d.date))
        }
    }

    /// Each location's notifications carry its own buttons (registered by the app with its name):
    /// pause that location for 24 hours, or turn its alerts off (session 11).
    public static func category(for favoriteID: String) -> String { "alerts.\(favoriteID)" }
    public static let pauseAction = "pause24"
    public static let offAction = "off"
    public static let pauseLength: TimeInterval = 24 * 3600
}

// Posting uses Apple's notification center. The logic above (which alerts notify, their keys and
// wording) is shared, so another platform (Android) can post the same notifications its own way.
#if canImport(UserNotifications) && !os(tvOS)
import UserNotifications

extension AlertNotifier {
    public static func check(_ snap: StationSnapshot, favoriteID: String, now: Date = .now,
                             store: SharedStore = .shared) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        // Not allowed yet: leave the list alone, so turning notifications on still reports current alerts.
        guard status != .notDetermined, status != .denied else { return }
        // Alerts not loaded (yet): nothing to compare, and saving an empty list would make the next check
        // notify every alert already in effect (code review, session 13).
        guard snap.warnings != nil else { return }
        let d = snap.display(at: now)
        let all = items(d)
        var previous = store.notifiedAlerts(for: favoriteID)
        // A list saved in an older format (before "v3|"): count it as a first check, so the update brings no burst.
        if let p = previous, !p.isEmpty, !p.contains(where: { $0.hasPrefix("v3|") }) { previous = nil }
        // Remember only current alerts, so the list doesn't grow forever.
        let current = all.map(\.id)
        // The first check after notifications are allowed, or for a newly added location, only notes
        // the alerts already in effect: they're in the app, widgets and Siri (user's choice, session 9).
        guard let seen = previous.map(migrated) else { store.saveNotifiedAlerts(current, for: favoriteID); return }
        // Paused or off: completely silent (user's choice); alerts that start meanwhile count as seen,
        // so resuming doesn't bring a burst.
        guard store.locationAlerts(for: favoriteID, now: now) == .on else { store.saveNotifiedAlerts(current, for: favoriteID); return }
        let mode = store.alertNotificationMode()
        // An alert counts as notified only once it's posted (code review, session 13): one that fails is tried again.
        var failed: Set<String> = []
        defer { store.saveNotifiedAlerts(current.filter { !failed.contains($0) }, for: favoriteID) }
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
            do { try await center.add(req) } catch { failed.insert(item.id); continue }
            DiagnosticLog.log("Notified \(level == .urgent ? "(urgent) " : "")\(DiagnosticLog.label(for: favoriteID)): \(item.line)")
        }
    }
}
#endif
