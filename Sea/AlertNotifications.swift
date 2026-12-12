#if !os(tvOS)
import Foundation
import TideKit
import UserNotifications
#if os(iOS)
import BackgroundTasks
#endif

/// The app's side of alert notifications: permission, taps, and background refresh. Which alerts
/// notify and what they say is `AlertNotifier` in TideKit, shared with the widgets.
enum AlertNotifications {
    static let refreshTask = "cc.gluck.sea.refresh"
    static let handler = Handler()

    /// Asks once, when there's a saved location to watch.
    static func requestPermission() {
        #if DEBUG
        // Simulator screenshots: `-noPermissionPrompt` keeps the system dialog off the page.
        if ProcessInfo.processInfo.arguments.contains("-noPermissionPrompt") { return }
        #endif
        Task {
            let center = UNUserNotificationCenter.current()
            guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
    }

    /// Each location's buttons, named for it (press and hold a notification): "Pause Southbeach for
    /// 24 hours" and "Turn off Southbeach alerts" (user-approved, session 11). Re-registered whenever the
    /// saved locations change; the widgets' notifications use the same categories.
    static func registerActions(for favorites: [Favorite]) {
        let categories = favorites.map { f in
            UNNotificationCategory(identifier: AlertNotifier.category(for: f.id), actions: [
                UNNotificationAction(identifier: AlertNotifier.pauseAction, title: "Pause \(f.displayName) for 24 hours", options: []),
                UNNotificationAction(identifier: AlertNotifier.offAction, title: "Turn off \(f.displayName) alerts", options: [.destructive]),
            ], intentIdentifiers: [], options: [])
        }
        UNUserNotificationCenter.current().setNotificationCategories(Set(categories))
    }

    /// Sets one location's notifications, from a notification button or the location page.
    @MainActor static func set(_ state: LocationAlerts, for id: String) {
        SharedStore.shared.setLocationAlerts(state, for: id)
        AppModel.shared.locationAlertsChanged += 1
        let what = switch state {
        case .on: "on"
        case .off: "off"
        case .paused: "paused for 24 h"
        }
        DiagnosticLog.log("Notifications \(what) for \(DiagnosticLog.label(for: id))")
    }

    #if os(iOS)
    static func scheduleRefresh() {
        let r = BGAppRefreshTaskRequest(identifier: refreshTask)
        r.earliestBeginDate = .now + 30 * 60
        try? BGTaskScheduler.shared.submit(r)
    }
    #endif

    final class Handler: NSObject, UNUserNotificationCenterDelegate {
        /// While the app is open it already plays its own alert sound (`AlertFeedback`), so show without one.
        func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                    withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
            done([.banner, .list])
        }

        /// Tapping a notification opens its location; its buttons pause or turn off that location's
        /// notifications without opening the app. UIKit requires `done` on the main thread
        /// (calling it from the async variant's background thread crashed the app).
        func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                    withCompletionHandler done: @escaping () -> Void) {
            let id = r.notification.request.content.userInfo[AlertNotifier.locationKey] as? String
            let action = r.actionIdentifier
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let id {
                        switch action {
                        case AlertNotifier.pauseAction: AlertNotifications.set(.paused(until: .now + AlertNotifier.pauseLength), for: id)
                        case AlertNotifier.offAction: AlertNotifications.set(.off, for: id)
                        case UNNotificationDefaultActionIdentifier: AppModel.shared.openRequest = id
                        default: break
                        }
                    }
                }
                done()
            }
        }
    }
}
#endif
