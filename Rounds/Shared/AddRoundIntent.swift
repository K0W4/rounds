import AppIntents
import os

let roundsLog = Logger(subsystem: "com.k0w4.Rounds", category: "intent")

/// Runs in the app process (LiveActivityIntent). Compiled into the widget too, so it reaches
/// the app's TimerStore only through `RoundCounter`, which the app wires at launch.
struct AddRoundIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mais um round"

    func perform() async throws -> some IntentResult {
        roundsLog.notice("AddRoundIntent.perform in \(Bundle.main.bundleIdentifier ?? "?", privacy: .public)")
        await RoundCounter.add()
        return .result()
    }
}

@MainActor
enum RoundCounter {
    static var handler: (() -> Void)?
    static func add() {
        roundsLog.notice("RoundCounter.add handler=\(handler != nil, privacy: .public)")
        handler?()
    }
}
