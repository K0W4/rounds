import Foundation

/// What iPhone and Watch exchange over WatchConnectivity. Pure: dictionaries in, dictionaries out.
/// Shared by the iPhone and Watch targets.
enum WatchPayload {
    /// iPhone → Watch: the running timer, or none.
    struct State: Equatable, Sendable {
        var snapshot: TimerSnapshot?
        /// Set only when the timer closed: true = summary saved (keep the Health workout), false = discarded.
        var savedToLog: Bool? = nil
    }

    /// Watch → iPhone.
    enum Command: String, Sendable { case addRound, undoRound }

    private static let snapshotKey = "snapshot", savedKey = "savedToLog", commandKey = "command"

    static func message(for state: State) -> [String: Any] {
        var message: [String: Any] = [:]
        if let snapshot = state.snapshot, let data = try? JSONEncoder().encode(snapshot) { message[snapshotKey] = data }
        if let saved = state.savedToLog { message[savedKey] = saved }
        return message
    }

    /// `nil` for command messages.
    static func state(from message: [String: Any]) -> State? {
        guard message[commandKey] == nil else { return nil }
        let snapshot = (message[snapshotKey] as? Data).flatMap { try? JSONDecoder().decode(TimerSnapshot.self, from: $0) }
        return State(snapshot: snapshot, savedToLog: message[savedKey] as? Bool)
    }

    static func message(for command: Command) -> [String: Any] { [commandKey: command.rawValue] }

    static func command(from message: [String: Any]) -> Command? {
        (message[commandKey] as? String).flatMap(Command.init(rawValue:))
    }
}
