import HealthKit
import WatchConnectivity

/// iPhone side of the Watch link: pushes every timer change and applies the Watch's +/- commands.
@MainActor
final class PhoneSync: NSObject {
    static let shared = PhoneSync()
    private let healthStore = HKHealthStore()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Opens the Watch app, which starts the Health workout. Fails quietly without a paired Watch.
    func launchWatchApp(for snapshot: TimerSnapshot) {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        healthStore.startWatchApp(with: snapshot.healthConfiguration) { ok, error in
            if !ok { roundsLog.notice("startWatchApp failed: \(error?.localizedDescription ?? "?", privacy: .public)") }
        }
    }

    func send(_ state: WatchPayload.State) {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated,
              session.isPaired, session.isWatchAppInstalled else { return }
        let message = WatchPayload.message(for: state)
        try? session.updateApplicationContext(message) // latest state, also read when the Watch app opens later
        if session.isReachable { session.sendMessage(message, replyHandler: nil) } // faster while it's open
    }
}

extension PhoneSync: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in TimerStore.shared.syncWatch() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() } // switched to another Watch

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { apply(message) }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { apply(userInfo) }

    private nonisolated func apply(_ message: [String: Any]) {
        guard let command = WatchPayload.command(from: message) else { return }
        Task { @MainActor in
            switch command {
            case .addRound: RoundCounter.add() // same duplicate guard as the Live Activity button
            case .undoRound: TimerStore.shared.undoRound()
            }
            TimerStore.shared.syncWatch() // echo even when the guard dropped it, so the Watch corrects its +1
        }
    }
}
