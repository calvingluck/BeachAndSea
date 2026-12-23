import SwiftUI
import TideKit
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
        DiagnosticLog.log("App launched")
        DiagnosticLog.deleteExport()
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
        .onChange(of: phase) { _, p in
            if p == .background {
                AlertNotifications.scheduleRefresh()
                model.widgetReload.flush()
            }
            // Debug builds only: a copy of the logs where `devicectl` can read them (/wrapup backs them up,
            // session 10). Release builds remove any copy an earlier Debug build left (session 11).
            #if DEBUG
            if p != .inactive { DiagnosticLog.mirrorForDevelopment() }
            #else
            if p == .active { DiagnosticLog.removeDevelopmentMirror() }
            #endif
        }
        .backgroundTask(.appRefresh(AlertNotifications.refreshTask)) {
            await AlertNotifications.scheduleRefresh()
            DiagnosticLog.log("Background refresh started")
            await AppModel.shared.refreshAll()
            DiagnosticLog.log("Background refresh finished")
        }
        #endif
    }
}
