import HealthKit

/// The Health workout behind a Watch timer (Task 5).
@MainActor
final class WorkoutRecorder {
    func requestAuthorization() {}
    func sync(_ snapshot: TimerSnapshot) {}
    func finish(save: Bool) {}
}
