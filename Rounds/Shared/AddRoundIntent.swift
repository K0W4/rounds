import AppIntents

/// Runs in the app process (LiveActivityIntent). Compiled into the widget too, so it reaches
/// the app's TimerStore only through `RoundCounter`, which the app wires at launch.
struct AddRoundIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mais um round"

    func perform() async throws -> some IntentResult {
        await RoundCounter.add()
        return .result()
    }
}

@MainActor
enum RoundCounter {
    static var handler: (() -> Void)?
    static func add() { handler?() }
}
