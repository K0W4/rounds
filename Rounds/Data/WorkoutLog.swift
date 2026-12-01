import Foundation
import SwiftData

@Model
final class WorkoutLog {
    var date: Date
    /// `WorkoutKind.rawValue`. `optional` = Saturday walk; Saturday "Cindy livre" is stored as `cindy`.
    var kindRaw: String
    var durationSeconds: Int
    var rounds: Int?
    var extraReps: Int?
    var intervalsCompleted: Int?
    var notes: String?

    var kind: WorkoutKind { WorkoutKind(rawValue: kindRaw) ?? .cindy }
    var isTest: Bool { kind == .test }

    init(_ draft: WorkoutDraft) {
        date = draft.date
        kindRaw = draft.kind.rawValue
        durationSeconds = draft.durationSeconds
        rounds = draft.kind.isAMRAP ? draft.rounds : nil
        extraReps = draft.kind.isAMRAP ? draft.extraReps : nil
        intervalsCompleted = draft.kind == .treadmillCore ? draft.intervalsCompleted : nil
        notes = draft.notes.isEmpty ? nil : draft.notes
    }
}
