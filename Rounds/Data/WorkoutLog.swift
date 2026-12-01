import Foundation
import SwiftData

/// Synced to iCloud (CloudKit): every stored property needs a default or must be optional,
/// and no `@Attribute(.unique)`.
@Model
final class WorkoutLog {
    var date: Date = Date.distantPast
    /// `WorkoutKind.rawValue`. `optional` = Saturday walk; Saturday "Cindy livre" is stored as `cindy`.
    var kindRaw: String = WorkoutKind.cindy.rawValue
    var durationSeconds: Int = 0
    var rounds: Int?
    /// Legacy: extra reps were dropped (rounds only). Kept so stored/synced rows need no migration.
    var extraReps: Int?
    var intervalsCompleted: Int?
    var notes: String?

    var kind: WorkoutKind { WorkoutKind(rawValue: kindRaw) ?? .cindy }

    init(_ draft: WorkoutDraft) { apply(draft) }

    func apply(_ draft: WorkoutDraft) {
        date = draft.date
        kindRaw = draft.kind.rawValue
        durationSeconds = draft.durationSeconds
        rounds = draft.kind.isAMRAP ? draft.rounds : nil
        intervalsCompleted = draft.kind == .treadmillCore ? draft.intervalsCompleted : nil
        notes = draft.notes.isEmpty ? nil : draft.notes
    }

    /// Editable copy for the log form.
    var draft: WorkoutDraft {
        WorkoutDraft(date: date, kind: kind, durationSeconds: durationSeconds, rounds: rounds ?? 0,
                     intervalsCompleted: intervalsCompleted ?? 0, notes: notes ?? "")
    }
}
