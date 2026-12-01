import SwiftUI

@main
struct RoundsApp: App {
    init() {
        // Lets the Live Activity "+1 round" (AddRoundIntent) reach the running timer.
        RoundCounter.handler = { TimerStore.shared.addRound() }
        // Watch app link: rounds from the wrist, state to the wrist.
        PhoneSync.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(for: [WorkoutLog.self, BodyMeasurement.self])
        }
    }
}
