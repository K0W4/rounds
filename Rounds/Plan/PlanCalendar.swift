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
        case .cindy, .optional: content.amrapMinutes
        case .test: TrainingPlan.testAMRAPMinutes
        case .treadmillCore, .rest: nil
        }
    }

    var testTitle: String? {
        guard kind == .test else { return nil }
        return day == TrainingPlan.initialTestDate ? "Teste inicial" : "Teste final"
    }
}

enum PlanCalendar {
    /// The plan's workout for `date`, or `nil` before the plan starts. Pure: no clock, no storage.
    static func workout(on date: Date, calendar: Calendar = TrainingPlan.calendar) -> DayWorkout? {
        let day = calendar.startOfDay(for: date)
        guard day >= TrainingPlan.startDate else { return nil }
        let daysSinceFirstMonday = calendar.dateComponents([.day], from: TrainingPlan.firstWeekMonday, to: day).day!
        let week = daysSinceFirstMonday / 7 + 1
        return DayWorkout(day: day, week: week, phase: TrainingPlan.phase(forWeek: week), kind: kind(for: day, calendar: calendar))
    }

    private static func kind(for day: Date, calendar: Calendar) -> WorkoutKind {
        if day == TrainingPlan.initialTestDate || day == TrainingPlan.finalTestDate { return .test }
        switch calendar.component(.weekday, from: day) { // 1 = Sunday ... 7 = Saturday
        case 2, 4, 6: return .cindy
        case 3, 5: return .treadmillCore
        case 7: return .optional
        default: return .rest
        }
    }
}
