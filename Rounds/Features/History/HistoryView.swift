import SwiftData
import SwiftUI

/// Temporary M2 list of saved sessions. M4 adds week grouping, charts and editing.
struct HistoryView: View {
    @Query(sort: \WorkoutLog.date, order: .reverse) private var logs: [WorkoutLog]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            List {
                ForEach(logs) { log in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(log.kind.logTitle).font(.headline)
                        Text(detail(for: log)).foregroundStyle(.secondary)
                        Text(log.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onDelete { offsets in
                    for index in offsets { modelContext.delete(logs[index]) }
                }
            }
            .overlay {
                if logs.isEmpty {
                    ContentUnavailableView("Nenhum treino ainda", systemImage: "list.bullet",
                                           description: Text("Termine um timer ou registre manualmente na aba Hoje."))
                }
            }
            .navigationTitle("Histórico")
        }
    }

    private func detail(for log: WorkoutLog) -> String {
        let minutes = "\(log.durationSeconds / 60) min"
        if let rounds = log.rounds { return "\(rounds) rounds + \(log.extraReps ?? 0) reps · \(minutes)" }
        if let intervals = log.intervalsCompleted { return "\(intervals) intervalos · \(minutes)" }
        return minutes
    }
}

#Preview {
    HistoryView().modelContainer(for: WorkoutLog.self, inMemory: true)
}
