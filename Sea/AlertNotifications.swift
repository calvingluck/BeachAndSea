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
        Task {
            let center = UNUserNotificationCenter.current()
            guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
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

        /// Tapping a notification opens its location. UIKit requires `done` on the main thread
        /// (calling it from the async variant's background thread crashed the app).
        func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                    withCompletionHandler done: @escaping () -> Void) {
            let id = r.notification.request.content.userInfo[AlertNotifier.locationKey] as? String
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let id { AppModel.shared.openRequest = id }
                }
                done()
            }
        }
    }
}
#endif
