import Foundation
import Testing
@testable import Rounds

struct WeightTrendTests {
    private func day(_ d: Int) -> Date { TrainingPlan.date(2026, 12, d) }

    @Test func noPairNoDelta() {
        #expect(WeightTrend.weeklyDelta([]) == nil)
        #expect(WeightTrend.weeklyDelta([WeightPoint(date: day(5), kg: 90)]) == nil)
        // Only 3 days apart: not a weekly comparison.
        #expect(WeightTrend.weeklyDelta([WeightPoint(date: day(5), kg: 90), WeightPoint(date: day(8), kg: 89.5)]) == nil)
    }

    @Test func comparesWithTheNewestEntryAboutAWeekBefore() {
        let points = [WeightPoint(date: day(12), kg: 89.5), WeightPoint(date: day(1), kg: 91),
                      WeightPoint(date: day(5), kg: 90), WeightPoint(date: day(10), kg: 89.8)]
        #expect(WeightTrend.weeklyDelta(points) == WeightDelta(kg: 89.5 - 90, days: 7))
    }

    @Test func targetBand() {
        #expect(WeightDelta(kg: -0.5, days: 7).isOnTarget)
        #expect(!WeightDelta(kg: -0.1, days: 7).isOnTarget)
        #expect(!WeightDelta(kg: -1.2, days: 7).isOnTarget)
        #expect(!WeightDelta(kg: 0.4, days: 7).isOnTarget)
        #expect(WeightDelta(kg: -1.0, days: 14).isOnTarget) // 0.5 kg/week
    }

    @Test func phaseIntervalsMatchThePlanWeeks() {
        let intervals = TrainingPlan.phaseIntervals
        #expect(intervals.map(\.phase) == [.base, .build, .cindy])
        #expect(intervals[0].interval.start == TrainingPlan.firstWeekMonday)
        #expect(intervals[1].interval.start == TrainingPlan.date(2026, 12, 21)) // week 4
        #expect(intervals[2].interval.end == TrainingPlan.date(2027, 2, 8)) // after week 10
        #expect(PlanCalendar.workout(on: TrainingPlan.date(2026, 12, 21))?.phase == .build)
        #expect(PlanCalendar.workout(on: TrainingPlan.date(2027, 1, 18))?.phase == .cindy)
    }
}
