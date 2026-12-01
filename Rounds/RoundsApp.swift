import SwiftUI

@main
struct RoundsApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(for: WorkoutLog.self)
        }
    }
}
