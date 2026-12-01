import HealthKit
import SwiftUI
import WatchKit

@main
struct RoundsWatchApp: App {
    @WKApplicationDelegateAdaptor private var delegate: WatchAppDelegate

    var body: some Scene {
        WindowGroup {
            WatchTimerView()
        }
    }
}

/// Opened by hand or by the iPhone's `startWatchApp`; the timer state arrives over WatchConnectivity.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() { WatchStore.shared.activate() }
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) { WatchStore.shared.activate() }
}
