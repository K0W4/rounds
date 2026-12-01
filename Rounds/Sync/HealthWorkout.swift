import Foundation
import HealthKit

extension WorkoutKind {
    /// Cindy logs as functional strength; treadmill intervals as an indoor run.
    var healthActivityType: HKWorkoutActivityType {
        self == .treadmillCore ? .running : .functionalStrengthTraining
    }
}

extension TimerSnapshot {
    /// Work time saved to Health: after the 3-2-1 countdown until the end or the early stop.
    /// `nil` when stopped during the countdown (nothing to save).
    var workoutInterval: DateInterval? {
        let clock = TimerClock(startDate: startDate, blocks: blocks)
        let end = min(stoppedAt ?? clock.endDate, clock.endDate)
        return end > clock.workStartDate ? DateInterval(start: clock.workStartDate, end: end) : nil
    }

    var healthConfiguration: HKWorkoutConfiguration {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = kind.healthActivityType
        configuration.locationType = .indoor
        return configuration
    }
}
