import Foundation
import Observation

/// App-level owner of the running timer. Every change is persisted, so a session survives
/// the app being killed in the background (and a Live Activity "+1" can still reach it).
@Observable @MainActor
final class TimerStore {
    static let shared = TimerStore()
    private static let key = "runningTimer"

    private(set) var session: TimerSession?

    private init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let snapshot = try? JSONDecoder().decode(TimerSnapshot.self, from: data),
              snapshot.shouldRestore(at: .now) else {
            UserDefaults.standard.removeObject(forKey: Self.key)
            return
        }
        session = TimerSession(snapshot: snapshot)
    }

    func start(_ session: TimerSession) {
        self.session = session
        persist()
        LiveActivityController.start(session)
    }

    /// Timer screen closed (saved, discarded or cancelled during the countdown).
    func clear() {
        session = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
        LiveActivityController.end()
    }

    func addRound() { session?.addRound(); changed() }
    func undoRound() { session?.undoRound(); changed() }
    func setExtraReps(_ value: Int) { session?.setExtraReps(value); changed() }
    func stop(at date: Date) { session?.stop(at: date); changed() }

    private func changed() {
        persist()
        if let session { LiveActivityController.update(session) }
    }

    private func persist() {
        guard let session, let data = try? JSONEncoder().encode(session.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
