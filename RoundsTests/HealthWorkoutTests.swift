import Foundation
import HealthKit
import Testing
@testable import Rounds

struct HealthWorkoutTests {
    private let start = TrainingPlan.date(2026, 12, 2)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
    private func snapshot(_ kind: WorkoutKind = .cindy, stoppedAt: Date? = nil) -> TimerSnapshot {
        TimerSnapshot(kind: kind, startDate: start, blocks: [TimerBlock(kind: .amrap, seconds: 1200)],
                      rounds: 7, stoppedAt: stoppedAt)
    }

    @Test func activityTypes() {
        #expect(WorkoutKind.cindy.healthActivityType == .functionalStrengthTraining)
        #expect(WorkoutKind.treadmillCore.healthActivityType == .running)
        #expect(snapshot().healthConfiguration.locationType == .indoor)
    }

    @Test func fullSessionCoversTheWorkTime() {
        // 3 s countdown, then 1200 s of work
        #expect(snapshot().workoutInterval == DateInterval(start: at(3), end: at(1203)))
    }

    @Test func earlyStopEndsTheWorkout() {
        #expect(snapshot(stoppedAt: at(303)).workoutInterval == DateInterval(start: at(3), end: at(303)))
    }

    @Test func stopDuringCountdownHasNothingToSave() {
        #expect(snapshot(stoppedAt: at(2)).workoutInterval == nil)
    }
}
