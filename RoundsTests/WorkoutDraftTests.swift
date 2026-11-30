import Foundation
import Testing
@testable import Rounds

struct WorkoutDraftTests {
    private func draft(_ year: Int, _ month: Int, _ day: Int) -> WorkoutDraft {
        let date = TrainingPlan.date(year, month, day)
        return WorkoutDraft.manual(for: PlanCalendar.workout(on: date), on: date)
    }

    @Test func initialTestDefaultsToTwentyMinuteTest() {
        let d = draft(2026, 12, 2)
        #expect(d.kind == .test)
        #expect(d.durationSeconds == 1200)
        #expect(d.rounds == 0)
    }

    @Test func cindyDayUsesPhaseMinutes() {
        let d = draft(2026, 12, 21)
        #expect(d.kind == .cindy)
        #expect(d.durationSeconds == 960)
    }

    @Test func treadmillDayPrefillsAllIntervals() {
        let d = draft(2026, 12, 1)
        #expect(d.kind == .treadmillCore)
        #expect(d.durationSeconds == 1260)
        #expect(d.intervalsCompleted == 8)
    }

    @Test func saturdayDefaultsToThirtyMinuteWalk() {
        let d = draft(2026, 12, 5)
        #expect(d.kind == .optional)
        #expect(d.durationSeconds == 1800)
    }

    @Test func beforePlanDefaultsToPhase1Cindy() {
        let d = draft(2026, 11, 30)
        #expect(d.kind == .cindy)
        #expect(d.durationSeconds == 720)
    }
}
