import SwiftUI
import UIKit

struct TimerScreen: View {
    @Bindable var session: TimerSession
    /// All changes go through the store: it persists them and mirrors them to the Live Activity.
    private let store = TimerStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var askingStop = false
    @State private var summary: WorkoutDraft?

    var body: some View {
        TimelineView(.periodic(from: session.clock.startDate, by: 0.25)) { context in
            let state = session.clock.state(at: session.stoppedAt ?? context.date)
            content(for: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                .onChange(of: state.cueKey, initial: true) { _, key in cue(key) }
                .sensoryFeedback(trigger: state.cueKey) { _, key in haptic(key) }
        }
        .safeAreaInset(edge: .top) { topBar }
        .background(.black)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.increase, trigger: session.rounds)
        .confirmationDialog("Parar o treino?", isPresented: $askingStop, titleVisibility: .visible) {
            Button("Parar e revisar", role: .destructive, action: stop)
        }
        .sheet(item: $summary) { draft in
            WorkoutLogForm(title: "Resumo", draft: draft, confirmsDiscard: true) { dismiss() }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            CuePlayer.shared.activate()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            CuePlayer.shared.deactivate()
            NotificationScheduler.cancelTimerEnd() // stopped early or closed: no stale "Tempo!"
        }
        .task { await NotificationScheduler.scheduleTimerEnd(at: session.clock.endDate) }
    }

    private var topBar: some View {
        HStack {
            Text(session.kind.isAMRAP ? session.kind.logTitle : "Intervalos")
                .font(.headline)
            Spacer()
            if summary == nil {
                Button("Parar", role: .destructive) { askingStop = true }
                    .buttonStyle(.glass)
            } else {
                Button("Ver resumo", action: showSummary) // escape hatch if the sheet was dropped
                    .buttonStyle(.glass)
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private func content(for state: TimerState) -> some View {
        switch state {
        case .countdown(let secondsLeft):
            Text("\(secondsLeft)")
                .font(.system(size: 180, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.orange)
                .contentTransition(.numericText(countsDown: true))
        case .running(let blockIndex, let blockRemaining, let totalRemaining):
            if session.kind.isAMRAP {
                amrapView(remaining: totalRemaining)
            } else {
                intervalView(blockIndex: blockIndex, blockRemaining: blockRemaining, totalRemaining: totalRemaining)
            }
        case .finished:
            VStack(spacing: 24) {
                Text("Fim!")
                    .font(.system(size: 96, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(.orange)
                Button("Ver resumo", action: showSummary)
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .controlSize(.large)
            }
        }
    }

    private func amrapView(remaining: TimeInterval) -> some View {
        VStack(spacing: 16) {
            ProgressRing(progress: remaining / Double(session.clock.totalSeconds), color: .orange) {
                Text(clockText(remaining))
                    .font(.system(size: 96, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
            }
            .frame(maxHeight: 280)
            Button(action: store.addRound) {
                VStack(spacing: 8) {
                    Text("\(session.rounds)")
                        .font(.system(size: 120, weight: .black, design: .rounded))
                        .contentTransition(.numericText())
                    Text("+1 round").font(.title.bold())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.black)
                .background(.orange, in: .rect(cornerRadius: 32))
            }
            .accessibilityLabel("Mais um round")
            .accessibilityValue("\(session.rounds) rounds")
            HStack {
                Button("Desfazer", systemImage: "arrow.uturn.backward", action: store.undoRound)
                    .disabled(session.rounds == 0)
                Spacer()
                Stepper(value: Binding(get: { session.extraReps }, set: store.setExtraReps), in: 0...29) {
                    Text("Reps extras: \(session.extraReps)")
                }
                .fixedSize()
            }
        }
    }

    private func intervalView(blockIndex: Int, blockRemaining: TimeInterval, totalRemaining: TimeInterval) -> some View {
        let block = session.clock.blocks[blockIndex]
        let round = session.clock.round(atBlock: blockIndex)
        let total = session.clock.totalRounds
        return VStack(spacing: 24) {
            Text(block.kind.label)
                .font(.system(size: 56, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(color(for: block.kind))
            ProgressRing(progress: blockRemaining / Double(block.seconds), color: color(for: block.kind)) {
                Text(clockText(blockRemaining))
                    .font(.system(size: 120, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
            }
            .frame(maxHeight: 320)
            Text(round == 0 ? "\(total) intervalos a seguir" : "Round \(round)/\(total)")
                .font(.title2.bold())
            Text("Total restante \(clockText(totalRemaining))")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color(for: block.kind).opacity(0.15), in: .rect(cornerRadius: 32))
    }

    private func color(for kind: BlockKind) -> Color {
        switch kind {
        case .fast, .amrap: .orange
        case .walk: .green
        case .warmup: .blue
        }
    }

    private func clockText(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up)).formatted(.time(pattern: .minuteSecond))
    }

    private func cue(_ key: Int) {
        switch key {
        case ..<0:
            CuePlayer.shared.play(.tick)
        case Int.max:
            CuePlayer.shared.play(.end)
            askingStop = false // a sheet can't present over the open stop dialog
            if summary == nil { summary = session.draft(at: session.clock.endDate) }
        default:
            CuePlayer.shared.play(.go)
        }
    }

    private func haptic(_ key: Int) -> SensoryFeedback? {
        switch key {
        case ..<0: .impact(weight: .light)
        case Int.max: .success
        default: .impact(weight: .heavy)
        }
    }

    /// Fallback if the automatic summary presentation was dropped.
    private func showSummary() {
        let draft = summary ?? session.draft(at: session.clock.endDate)
        summary = nil
        Task { @MainActor in summary = draft }
    }

    private func stop() {
        guard summary == nil else { return }
        let now = Date.now
        NotificationScheduler.cancelTimerEnd()
        if case .countdown = session.clock.state(at: now) {
            dismiss() // nothing done yet: no summary
            return
        }
        store.stop(at: now)
        summary = session.draft(at: now)
    }
}

/// Clock-app style ring that empties as time runs out (1 = full, 0 = empty).
private struct ProgressRing<Content: View>: View {
    let progress: Double
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            content.padding(32)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview("AMRAP") {
    TimerScreen(session: .amrap(kind: .cindy, minutes: 12, startDate: .now))
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}

#Preview("Intervalos F1") {
    TimerScreen(session: TimerSession(kind: .treadmillCore,
                                      blocks: TrainingPlan.content(for: .base).intervals.blocks,
                                      startDate: .now.addingTimeInterval(-300)))
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
