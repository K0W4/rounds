import Foundation

/// What a running timer needs to come back after the app is killed. Pure: no clock, no storage.
struct TimerSnapshot: Codable, Equatable, Sendable {
    /// How long a finished or stopped session stays restorable, so its summary can still be saved.
    static let keepAfterEnd: TimeInterval = 3600

    var kind: WorkoutKind
    var startDate: Date
    var blocks: [TimerBlock]
    var rounds: Int
    var extraReps: Int
    var stoppedAt: Date?

    func shouldRestore(at now: Date) -> Bool {
        let end = stoppedAt ?? TimerClock(startDate: startDate, blocks: blocks).endDate
        return now < end.addingTimeInterval(Self.keepAfterEnd)
    }
}
