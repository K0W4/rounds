import Foundation

/// Editable values behind the timer summary and manual entry. Pure: no SwiftData, no clock.
struct WorkoutDraft: Equatable, Identifiable {
    var date: Date
    var kind: WorkoutKind
    var durationSeconds: Int
    var rounds = 0
    var extraReps = 0
    var intervalsCompleted = 0
    var notes = ""

    var id: Date { date }

    /// Defaults for logging by hand, from that day's plan workout (`nil` = before the plan starts).
    static func manual(for workout: DayWorkout?, on date: Date) -> WorkoutDraft {
        guard let workout else {
            return WorkoutDraft(date: date, kind: .cindy,
                                durationSeconds: TrainingPlan.content(for: .base).amrapMinutes * 60)
        }
        switch workout.kind {
        case .cindy, .test:
            return WorkoutDraft(date: date, kind: workout.kind, durationSeconds: (workout.amrapMinutes ?? 0) * 60)
        case .treadmillCore:
            let spec = workout.content.intervals
            return WorkoutDraft(date: date, kind: .treadmillCore,
                                durationSeconds: spec.blocks.reduce(0) { $0 + $1.seconds },
                                intervalsCompleted: spec.rounds)
        case .optional, .rest:
            return WorkoutDraft(date: date, kind: .optional, durationSeconds: 30 * 60)
        }
    }
}

extension WorkoutKind {
    /// What the log form offers. `.optional` means the Saturday walk; Saturday "Cindy livre" logs as `.cindy`.
    static let loggable: [WorkoutKind] = [.cindy, .test, .treadmillCore, .optional]

    var logTitle: String {
        switch self {
        case .cindy: "Cindy"
        case .test: "Teste (Cindy 20 min)"
        case .treadmillCore: "Esteira + core"
        case .optional: "Caminhada"
        case .rest: "Descanso"
        }
    }

    var isAMRAP: Bool { self == .cindy || self == .test }
}
