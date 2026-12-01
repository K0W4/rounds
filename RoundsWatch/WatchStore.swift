import Observation
import WatchConnectivity

/// Watch mirror of the iPhone timer. The iPhone owns the truth: the Watch sends +/- and shows what comes back.
@Observable @MainActor
final class WatchStore: NSObject {
    static let shared = WatchStore()

    private(set) var snapshot: TimerSnapshot?
    @ObservationIgnored private let recorder = WorkoutRecorder()
    @ObservationIgnored private var activated = false

    func activate() {
        guard !activated else { return }
        activated = true
        recorder.requestAuthorization()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // Optimistic: shows the change at once; the iPhone's echo overwrites it.
    // ponytail: a late echo can flash the old count for a moment; add a sequence number if it shows in practice.
    func addRound() {
        send(.addRound)
        snapshot?.rounds += 1
    }

    func undoRound() {
        guard let rounds = snapshot?.rounds, rounds > 0 else { return }
        send(.undoRound)
        snapshot?.rounds = rounds - 1
    }

    private func send(_ command: WatchPayload.Command) {
        let session = WCSession.default
        guard session.isReachable else {
            session.transferUserInfo(WatchPayload.message(for: command)) // queued until the iPhone app runs
            return
        }
        session.sendMessage(WatchPayload.message(for: command), replyHandler: nil) { _ in
            WCSession.default.transferUserInfo(WatchPayload.message(for: command))
        }
    }

    fileprivate func apply(_ state: WatchPayload.State) {
        snapshot = state.snapshot
        if let snapshot = state.snapshot {
            recorder.sync(snapshot)
        } else if let saved = state.savedToLog {
            recorder.finish(save: saved)
        }
    }
}

extension WatchStore: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        receive(session.receivedApplicationContext) // timer already running when the app opened
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }

    private nonisolated func receive(_ message: [String: Any]) {
        guard let state = WatchPayload.state(from: message) else { return }
        Task { @MainActor in apply(state) }
    }
}
