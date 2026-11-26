import SwiftUI

@main
struct SeaApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
        #if os(macOS)
        // Room for the sidebar plus a large and a medium widget preview side by side.
        .defaultSize(width: 1280, height: 860)
        #endif
    }
}
