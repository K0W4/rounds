import SwiftUI

@main
struct RoundsApp: App {
    init() {
        // Lets the Live Activity "+1 round" (AddRoundIntent) reach the running timer.
        RoundCounter.handler = { TimerStore.shared.addRound() }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(for: WorkoutLog.self)
        }
    }
}
