import SwiftUI

struct TodayView: View {
    /// Injected so previews (and later tests) can render any day of the plan.
    let date: Date
    @State private var manualDraft: WorkoutDraft?

    var body: some View {
        NavigationStack {
            Group {
                if let workout = PlanCalendar.workout(on: date) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            header(for: workout)
                            WorkoutCard(workout: workout)
                            actions(for: workout)
                            if workout.kind != .rest {
                                WarmUpChecklist().id(workout.day)
                            }
                        }
                        .padding()
                    }
                } else {
                    // Outside the ScrollView so it fills the screen and centers (HIG empty state).
                    ContentUnavailableView("O plano começa em 01/12",
                                           systemImage: "calendar",
                                           description: Text("Primeiro treino: esteira + core."))
                }
            }
            .navigationTitle("Hoje")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Registrar manualmente", systemImage: "square.and.pencil") {
                        manualDraft = .manual(for: PlanCalendar.workout(on: date), on: date)
                    }
                }
                #if DEBUG
                // Debug builds only (Xcode installs): short timers to test Live Activity and Watch any day.
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Teste", systemImage: "hammer") {
                        Button("Cindy de teste (2 min)") {
                            TimerStore.shared.start(.amrap(kind: .cindy, minutes: 2, startDate: .now))
                        }
                        Button("Intervalos de teste (4 × 20 s)") {
                            let blocks = [BlockKind.fast, .walk, .fast, .walk].map { TimerBlock(kind: $0, seconds: 20) }
                            TimerStore.shared.start(TimerSession(kind: .treadmillCore, blocks: blocks, startDate: .now))
                        }
                    }
                }
                #endif
            }
            .sheet(item: $manualDraft) { draft in
                WorkoutLogForm(title: "Registrar treino", draft: draft) { _ in manualDraft = nil }
            }
            // A session restored at launch (app was killed mid-timer) reopens the cover by itself.
            .fullScreenCover(item: Binding(get: { TimerStore.shared.session },
                                           set: { if $0 == nil { TimerStore.shared.clear() } })) {
                TimerScreen(session: $0)
            }
        }
    }

    private func dateText(for day: Date) -> String {
        var style = Date.FormatStyle(timeZone: TrainingPlan.calendar.timeZone)
            .weekday(.wide).day().month(.wide)
            .locale(Locale(identifier: "pt_BR"))
        style.calendar = TrainingPlan.calendar
        let text = day.formatted(style)
        return text.prefix(1).uppercased() + text.dropFirst() // first letter only: "Terça-feira, 1 de dezembro"
    }

    @ViewBuilder
    private func actions(for workout: DayWorkout) -> some View {
        switch workout.kind {
        case .cindy:
            startButton("Começar AMRAP") {
                .amrap(kind: .cindy, minutes: workout.amrapMinutes ?? 0, startDate: .now)
            }
        case .optional:
            startButton("Começar Cindy livre") {
                .amrap(kind: .cindy, minutes: workout.amrapMinutes ?? 0, startDate: .now)
            }
            Button {
                manualDraft = .manual(for: workout, on: date)
            } label: {
                Label("Registrar caminhada", systemImage: "figure.walk").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        case .treadmillCore:
            startButton("Começar intervalos") {
                TimerSession(kind: .treadmillCore, blocks: workout.content.intervals.blocks, startDate: .now)
            }
        case .rest:
            EmptyView()
        }
    }

    private func startButton(_ title: String, makeSession: @escaping @MainActor () -> TimerSession) -> some View {
        Button {
            TimerStore.shared.start(makeSession())
        } label: {
            Label(title, systemImage: "play.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private func header(for workout: DayWorkout) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(dateText(for: workout.day))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Fase \(workout.phase.rawValue) · \(workout.phase.title)")
                .font(.headline)
            Text(workout.isPostPlan
                 ? "Pós-plano · repetindo a Fase 3"
                 : "Semana \(workout.week) de \(TrainingPlan.totalWeeks)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WarmUpChecklist: View {
    @State private var done: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aquecimento · 5 min")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(TrainingPlan.warmUp, id: \.self) { item in
                Button {
                    if done.contains(item) { done.remove(item) } else { done.insert(item) }
                } label: {
                    Label(item, systemImage: done.contains(item) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(done.contains(item) ? .secondary : .primary)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .accessibilityAddTraits(done.contains(item) ? .isSelected : [])
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview("01/12 · Esteira F1") { TodayView(date: TrainingPlan.date(2026, 12, 1)) }
#Preview("02/12 · Primeiro Cindy") { TodayView(date: TrainingPlan.date(2026, 12, 2)) }
#Preview("05/12 · Opcional") { TodayView(date: TrainingPlan.date(2026, 12, 5)) }
#Preview("06/12 · Descanso") { TodayView(date: TrainingPlan.date(2026, 12, 6)) }
#Preview("21/12 · Cindy F2") { TodayView(date: TrainingPlan.date(2026, 12, 21)) }
#Preview("10/02 · Pós-plano") { TodayView(date: TrainingPlan.date(2027, 2, 10)) }
#Preview("30/11 · Antes do plano") { TodayView(date: TrainingPlan.date(2026, 11, 30)) }
