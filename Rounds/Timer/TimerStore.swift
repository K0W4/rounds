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
        syncWatch()
        PhoneSync.shared.launchWatchApp(for: session.snapshot)
    }

    /// Timer screen closed (saved, discarded or cancelled during the countdown).
    /// `savedToLog` tells the Watch to save or discard its Health workout.
    func clear(savedToLog: Bool = false) {
        let hadSession = session != nil
        session = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
        LiveActivityController.end()
        // Only once: the cover's binding calls clear() again after a summary save.
        if hadSession { PhoneSync.shared.send(.init(snapshot: nil, savedToLog: savedToLog)) }
    }

    func syncWatch() { PhoneSync.shared.send(.init(snapshot: session?.snapshot)) }

    func addRound() { session?.addRound(); changed() }
    func undoRound() { session?.undoRound(); changed() }
    func stop(at date: Date) { session?.stop(at: date); changed() }

    private func changed() {
        persist()
        if let session { LiveActivityController.update(session) }
        syncWatch()
    }

    private func persist() {
        guard let session, let data = try? JSONEncoder().encode(session.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
