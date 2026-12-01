import Foundation

struct DayWorkout: Equatable, Sendable {
    let day: Date
    /// 1...10 during the plan; 11+ after it ends.
    let week: Int
    let phase: Phase
    let kind: WorkoutKind

    var content: PhaseContent { TrainingPlan.content(for: phase) }
    var isPostPlan: Bool { week > TrainingPlan.totalWeeks }

    var amrapMinutes: Int? {
        switch kind {
        case .cindy, .optional: TrainingPlan.cindyMinutes
        case .treadmillCore, .rest: nil
        }
    }
}

enum PlanCalendar {
    /// The plan's workout for `date`, or `nil` before the plan starts. Pure: no clock, no storage.
    static func workout(on date: Date) -> DayWorkout? {
        let calendar = TrainingPlan.calendar
        let day = calendar.startOfDay(for: date)
        guard day >= TrainingPlan.startDate else { return nil }
        let daysSinceFirstMonday = calendar.dateComponents([.day], from: TrainingPlan.firstWeekMonday, to: day).day!
        let week = daysSinceFirstMonday / 7 + 1
        return DayWorkout(day: day, week: week, phase: TrainingPlan.phase(forWeek: week), kind: kind(for: day))
    }

    private static func kind(for day: Date) -> WorkoutKind {
        if day == TrainingPlan.lastCindyDate { return .cindy }
        switch TrainingPlan.calendar.component(.weekday, from: day) { // 1 = Sunday ... 7 = Saturday
        case 2, 4, 6: return .cindy
        case 3, 5: return .treadmillCore
        case 7: return .optional
        default: return .rest
        }
    }
}

extension TrainingPlan {
    /// Date range of each phase (weeks 1–3, 4–7, 8–10 from the first Monday), for chart bands.
    static var phaseIntervals: [(phase: Phase, interval: DateInterval)] {
        [(Phase.base, 1, 3), (.build, 4, 7), (.cindy, 8, totalWeeks)].map { phase, firstWeek, lastWeek in
            let start = calendar.date(byAdding: .day, value: (firstWeek - 1) * 7, to: firstWeekMonday)!
            let end = calendar.date(byAdding: .day, value: lastWeek * 7, to: firstWeekMonday)!
            return (phase, DateInterval(start: start, end: end))
        }
    }
}
