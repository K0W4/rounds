import Charts
import SwiftData
import SwiftUI

/// Cindy rounds chart (with phase bands) and every session grouped by week; tap to edit, swipe to delete.
struct HistoryView: View {
    @Query(sort: \WorkoutLog.date, order: .reverse) private var logs: [WorkoutLog]
    @Environment(\.modelContext) private var modelContext
    @State private var editing: WorkoutLog?

    var body: some View {
        NavigationStack {
            List {
                let cindys = logs.filter { $0.kind == .cindy && $0.rounds != nil }
                if !cindys.isEmpty {
                    Section("Cindy · rounds em 20 min") { cindyChart(cindys) }
                }
                ForEach(weeks, id: \.start) { week in
                    Section(weekTitle(week.start)) {
                        ForEach(week.logs) { log in
                            Button { editing = log } label: { row(log) }
                                .tint(.primary)
                        }
                        .onDelete { offsets in
                            for index in offsets { modelContext.delete(week.logs[index]) }
                        }
                    }
                }
            }
            .overlay {
                if logs.isEmpty {
                    ContentUnavailableView("Nenhum treino ainda", systemImage: "list.bullet",
                                           description: Text("Termine um timer ou registre manualmente na aba Hoje."))
                }
            }
            .navigationTitle("Histórico")
            .sheet(item: $editing) { log in
                WorkoutLogForm(title: "Editar treino", draft: log.draft, editing: log) { _ in editing = nil }
            }
        }
    }

    /// Newest week first; logs stay newest first inside each week.
    private var weeks: [(start: Date, logs: [WorkoutLog])] {
        let calendar = TrainingPlan.calendar
        let grouped = Dictionary(grouping: logs) { calendar.dateInterval(of: .weekOfYear, for: $0.date)!.start }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0]!) }
    }

    private func weekTitle(_ start: Date) -> String {
        if let week = PlanCalendar.workout(on: start.addingTimeInterval(86_400 * 3))?.week, week <= TrainingPlan.totalWeeks {
            return "Semana \(week)"
        }
        return "Semana de " + start.formatted(.dateTime.day().month().locale(Locale(identifier: "pt_BR")))
    }

    private func cindyChart(_ cindys: [WorkoutLog]) -> some View {
        Chart {
            ForEach(TrainingPlan.phaseIntervals, id: \.phase) { band in
                RectangleMark(xStart: .value("Início", band.interval.start), xEnd: .value("Fim", band.interval.end))
                    .foregroundStyle(by: .value("Fase", band.phase.title))
                    .opacity(0.12)
            }
            ForEach(cindys) { log in
                LineMark(x: .value("Data", log.date), y: .value("Rounds", log.rounds ?? 0))
                    .foregroundStyle(.orange)
                PointMark(x: .value("Data", log.date), y: .value("Rounds", log.rounds ?? 0))
                    .foregroundStyle(.orange)
            }
        }
        .chartXScale(domain: TrainingPlan.firstWeekMonday...TrainingPlan.phaseIntervals.last!.interval.end)
        .chartForegroundStyleScale(range: [Color.blue, .purple, .red])
        .frame(height: 220)
    }

    private func row(_ log: WorkoutLog) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(log.kind.logTitle).font(.headline)
            Text(detail(for: log)).foregroundStyle(.secondary)
            Text(log.date.formatted(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func detail(for log: WorkoutLog) -> String {
        let minutes = "\(log.durationSeconds / 60) min"
        if let rounds = log.rounds { return "\(rounds) rounds · \(minutes)" }
        if let intervals = log.intervalsCompleted { return "\(intervals) intervalos · \(minutes)" }
        return minutes
    }
}

#Preview {
    HistoryView().modelContainer(for: [WorkoutLog.self, BodyMeasurement.self], inMemory: true)
}
