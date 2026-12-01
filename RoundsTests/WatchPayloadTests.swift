import Foundation
import Testing
@testable import Rounds

struct WatchPayloadTests {
    private let snapshot = TimerSnapshot(kind: .cindy, startDate: TrainingPlan.date(2026, 12, 2),
                                         blocks: [TimerBlock(kind: .amrap, seconds: 1200)], rounds: 7, stoppedAt: nil)

    @Test func runningStateRoundTrips() {
        let state = WatchPayload.State(snapshot: snapshot, savedToLog: nil)
        #expect(WatchPayload.state(from: WatchPayload.message(for: state)) == state)
    }

    @Test func clearedStateKeepsTheOutcome() {
        let state = WatchPayload.State(snapshot: nil, savedToLog: true)
        #expect(WatchPayload.state(from: WatchPayload.message(for: state)) == state)
    }

    @Test func emptyContextMeansNoTimer() {
        #expect(WatchPayload.state(from: [:]) == WatchPayload.State(snapshot: nil, savedToLog: nil))
    }

    @Test func commandsRoundTripAndAreNotStates() {
        let message = WatchPayload.message(for: .undoRound)
        #expect(WatchPayload.command(from: message) == .undoRound)
        #expect(WatchPayload.state(from: message) == nil)
        #expect(WatchPayload.command(from: WatchPayload.message(for: WatchPayload.State(snapshot: snapshot))) == nil)
    }
}
