import ActivityKit
import Foundation

/// Compiled into the app and the widget extension: keep it free of app-only types.
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var rounds: Int
        var isStopped: Bool
    }

    /// "Cindy" or "Intervalos".
    let title: String
    let isAMRAP: Bool
    /// After the 3-2-1 countdown. No pause, so start and end never change.
    let workStart: Date
    let endDate: Date
}
