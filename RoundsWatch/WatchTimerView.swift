import SwiftUI

struct WatchTimerView: View {
    private let store = WatchStore.shared

    var body: some View {
        if let snapshot = store.snapshot {
            let clock = TimerClock(startDate: snapshot.startDate, blocks: snapshot.blocks)
            TimelineView(.periodic(from: clock.startDate, by: 0.5)) { context in
                // Stopped early on the iPhone: the summary is open there, so show the end here.
                let state = snapshot.stoppedAt == nil ? clock.state(at: context.date) : .finished
                content(for: state, snapshot: snapshot, clock: clock)
                    .sensoryFeedback(trigger: state.cueKey) { _, key in haptic(key) }
            }
            .sensoryFeedback(trigger: snapshot.rounds) { old, new in new > old ? .increase : .decrease }
        } else {
            ContentUnavailableView("Sem treino", systemImage: "iphone",
                                   description: Text("Comece o timer no iPhone."))
        }
    }

    @ViewBuilder
    private func content(for state: TimerState, snapshot: TimerSnapshot, clock: TimerClock) -> some View {
        switch state {
        case .countdown(let secondsLeft):
            Text("\(secondsLeft)")
                .font(.system(size: 90, weight: .black, design: .rounded))
                .foregroundStyle(.orange)
                .contentTransition(.numericText(countsDown: true))
        case .running(let blockIndex, let blockRemaining, let totalRemaining):
            if snapshot.kind.isAMRAP {
                amrap(remaining: totalRemaining, rounds: snapshot.rounds)
            } else {
                interval(clock: clock, blockIndex: blockIndex, blockRemaining: blockRemaining)
            }
        case .finished:
            VStack(spacing: 6) {
                Text("Fim!")
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundStyle(.orange)
                if snapshot.kind.isAMRAP { Text("\(snapshot.rounds) rounds").font(.headline) }
                Text("Salve o resumo no iPhone").font(.footnote).multilineTextAlignment(.center)
            }
        }
    }

    private func amrap(remaining: TimeInterval, rounds: Int) -> some View {
        VStack(spacing: 4) {
            Text(clockText(remaining))
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(.orange)
            Button(action: store.addRound) {
                VStack(spacing: 0) {
                    Text("\(rounds)")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .contentTransition(.numericText())
                    Text("+ Round").font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.black)
                .background(.orange, in: .rect(cornerRadius: 24))
            }
            .buttonStyle(.plain)
            .handGestureShortcut(.primaryAction) // double tap (index + thumb)
            .accessibilityLabel("Mais um round")
            .accessibilityValue("\(rounds) rounds")
            Button("Desfazer", systemImage: "arrow.uturn.backward", action: store.undoRound)
                .font(.footnote)
                .disabled(rounds == 0)
        }
    }

    private func interval(clock: TimerClock, blockIndex: Int, blockRemaining: TimeInterval) -> some View {
        let block = clock.blocks[blockIndex]
        let round = clock.round(atBlock: blockIndex)
        return VStack(spacing: 4) {
            Text(block.kind.label)
                .font(.title3.bold())
                .foregroundStyle(color(for: block.kind))
            Text(clockText(blockRemaining))
                .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(round == 0 ? "\(clock.totalRounds) intervalos a seguir" : "Round \(round)/\(clock.totalRounds)")
                .font(.footnote)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color(for: block.kind).opacity(0.2), in: .rect(cornerRadius: 24))
    }

    // Same colors and format as the iPhone TimerScreen (kept private there).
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

    /// Wrist taps at the same moments as the iPhone cues.
    private func haptic(_ key: Int) -> SensoryFeedback? {
        switch key {
        case ..<0: .selection
        case Int.max: .success
        default: .start
        }
    }
}
