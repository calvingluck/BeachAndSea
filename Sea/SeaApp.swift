import SwiftUI
#if !os(tvOS)
import UserNotifications
#endif
#if os(iOS)
import BackgroundTasks
#endif

@main
struct SeaApp: App {
    @State private var model = AppModel.shared
    #if os(iOS)
    @Environment(\.scenePhase) private var phase
    #endif

    init() {
        #if !os(tvOS)
        UNUserNotificationCenter.current().delegate = AlertNotifications.handler
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
        #if os(macOS)
        // Room for the sidebar plus a large and a medium widget preview side by side.
        .defaultSize(width: 1280, height: 860)
        #endif
        #if os(iOS)
        // Checks saved locations for new alerts about every 30 minutes, when iOS allows.
        .onChange(of: phase) { _, p in if p == .background { AlertNotifications.scheduleRefresh() } }
        .backgroundTask(.appRefresh(AlertNotifications.refreshTask)) {
            await AlertNotifications.scheduleRefresh()
            await AppModel.shared.refreshAll()
        }
        #endif
    }
}
