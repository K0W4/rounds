import Foundation
import Observation

/// One running timer. Displayed time always comes from `clock` + the current date;
/// this object only holds what the user changes.
@Observable @MainActor
final class TimerSession: Identifiable {
    nonisolated let id = UUID()
    /// What gets logged: `.cindy` or `.treadmillCore`.
    let kind: WorkoutKind
    let clock: TimerClock
    private(set) var rounds = 0
    private(set) var extraReps = 0
    /// Set when the user stops early; freezes the display at that instant.
    private(set) var stoppedAt: Date?

    init(kind: WorkoutKind, blocks: [TimerBlock], startDate: Date) {
        self.kind = kind
        clock = TimerClock(startDate: startDate, blocks: blocks)
    }

    static func amrap(kind: WorkoutKind, minutes: Int, startDate: Date) -> TimerSession {
        TimerSession(kind: kind, blocks: [TimerBlock(kind: .amrap, seconds: minutes * 60)], startDate: startDate)
    }

    convenience init(snapshot: TimerSnapshot) {
        self.init(kind: snapshot.kind, blocks: snapshot.blocks, startDate: snapshot.startDate)
        rounds = snapshot.rounds
        extraReps = snapshot.extraReps
        stoppedAt = snapshot.stoppedAt
    }

    var snapshot: TimerSnapshot {
        TimerSnapshot(kind: kind, startDate: clock.startDate, blocks: clock.blocks,
                      rounds: rounds, extraReps: extraReps, stoppedAt: stoppedAt)
    }

    func addRound() { rounds += 1 }
    func setExtraReps(_ value: Int) { extraReps = value }
    func undoRound() { rounds = max(0, rounds - 1) }
    func stop(at date: Date) { stoppedAt = date }

    /// Summary prefilled with what was done by `now`.
    func draft(at now: Date) -> WorkoutDraft {
        WorkoutDraft(date: clock.startDate, kind: kind,
                     durationSeconds: clock.workedSeconds(at: now),
                     rounds: rounds, extraReps: extraReps,
                     intervalsCompleted: clock.completedBlocks(of: .fast, at: now))
    }
}
