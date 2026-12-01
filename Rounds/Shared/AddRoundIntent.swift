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
    /// A Watch tap can deliver the intent twice; a real round never takes under a second.
    static let minimumGap: TimeInterval = 1
    static var handler: (() -> Void)?
    private static var lastAdd: Date?

    static func add(now: Date = .now) {
        if let lastAdd, now.timeIntervalSince(lastAdd) < minimumGap {
            roundsLog.notice("RoundCounter.add ignored duplicate")
            return
        }
        lastAdd = now
        roundsLog.notice("RoundCounter.add handler=\(handler != nil, privacy: .public)")
        handler?()
    }
}
