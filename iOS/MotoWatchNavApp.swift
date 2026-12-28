import SwiftUI

@main
@MainActor
struct MotoWatchNavApp: App {
    @StateObject private var engine = NavigationEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
        }
    }
}
