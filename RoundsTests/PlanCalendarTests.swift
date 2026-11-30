import Foundation
import Testing
@testable import Rounds

struct PlanCalendarTests {
    private func workout(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10, minute: Int = 0) -> DayWorkout? {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return PlanCalendar.workout(on: TrainingPlan.calendar.date(from: components)!)
    }

    @Test func dayBeforePlanHasNoWorkout() {
        #expect(workout(2026, 11, 30) == nil)
    }

    @Test func firstDayIsTreadmillInPhase1Week1() throws {
        let w = try #require(workout(2026, 12, 1))
        #expect(w.kind == .treadmillCore)
        #expect(w.phase == .base)
        #expect(w.week == 1)
        #expect(w.amrapMinutes == nil)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 5, rounds: 8, fastSeconds: 30, walkSeconds: 90))
    }

    @Test func lateNightStaysOnTheSameDay() throws {
        let w = try #require(workout(2026, 12, 1, hour: 23, minute: 59))
        #expect(w.kind == .treadmillCore)
    }

    @Test func initialTestOverridesWednesdayCindy() throws {
        let w = try #require(workout(2026, 12, 2))
        #expect(w.kind == .test)
        #expect(w.amrapMinutes == 20)
        #expect(w.testTitle == "Teste inicial")
    }

    @Test func saturdayIsOptionalWithPhaseAMRAP() throws {
        let w = try #require(workout(2026, 12, 5))
        #expect(w.kind == .optional)
        #expect(w.amrapMinutes == 12)
    }

    @Test func sundayIsRest() throws {
        let w = try #require(workout(2026, 12, 6))
        #expect(w.kind == .rest)
        #expect(w.amrapMinutes == nil)
        #expect(w.testTitle == nil)
    }

    @Test func lastDayOfPhase1IsWeek3() throws {
        let w = try #require(workout(2026, 12, 20))
        #expect(w.phase == .base)
        #expect(w.week == 3)
    }

    @Test func phase2StartsMonday21December() throws {
        let w = try #require(workout(2026, 12, 21))
        #expect(w.kind == .cindy)
        #expect(w.phase == .build)
        #expect(w.week == 4)
        #expect(w.amrapMinutes == 16)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 5, rounds: 10, fastSeconds: 40, walkSeconds: 80))
    }

    @Test func phase3StartsMonday18January() throws {
        let w = try #require(workout(2027, 1, 18))
        #expect(w.kind == .cindy)
        #expect(w.phase == .cindy)
        #expect(w.week == 8)
        #expect(w.amrapMinutes == 20)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 0, rounds: 10, fastSeconds: 60, walkSeconds: 60))
    }

    @Test func finalTestIsSaturdayOfWeek10() throws {
        let w = try #require(workout(2027, 2, 6))
        #expect(w.kind == .test)
        #expect(w.week == 10)
        #expect(w.testTitle == "Teste final")
        #expect(!w.isPostPlan)
    }

    @Test func afterThePlanRepeatsPhase3() throws {
        let w = try #require(workout(2027, 2, 10))
        #expect(w.kind == .cindy)
        #expect(w.phase == .cindy)
        #expect(w.week == 11)
        #expect(w.isPostPlan)
    }

    @Test func lastPlanDayIsSundayOfWeek10() throws {
        let w = try #require(workout(2027, 2, 7))
        #expect(w.kind == .rest)
        #expect(w.week == 10)
        #expect(!w.isPostPlan)
    }

    @Test func firstPostPlanDayIsWeek11() throws {
        let w = try #require(workout(2027, 2, 8))
        #expect(w.kind == .cindy)
        #expect(w.week == 11)
        #expect(w.isPostPlan)
    }

    @Test func thursdayIsTreadmill() throws {
        let w = try #require(workout(2026, 12, 3))
        #expect(w.kind == .treadmillCore)
        #expect(w.phase == .base)
    }
}
