import Foundation
import Testing
@testable import Rounds

struct TimerSnapshotTests {
    private let start = TrainingPlan.date(2026, 12, 2)
    private func snapshot(stoppedAt: Date? = nil) -> TimerSnapshot {
        TimerSnapshot(kind: .cindy, startDate: start, blocks: [TimerBlock(kind: .amrap, seconds: 1200)],
                      rounds: 7, extraReps: 12, stoppedAt: stoppedAt)
    }
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func runningSessionIsRestored() {
        #expect(snapshot().shouldRestore(at: at(600)))
    }

    @Test func finishedSessionIsKeptForAnHour() {
        // end = 3 s countdown + 1200 s
        #expect(snapshot().shouldRestore(at: at(1203 + 3599)))
        #expect(!snapshot().shouldRestore(at: at(1203 + 3600)))
    }

    @Test func stoppedSessionCountsFromStopTime() {
        let stopped = snapshot(stoppedAt: at(300))
        #expect(stopped.shouldRestore(at: at(300 + 3599)))
        #expect(!stopped.shouldRestore(at: at(300 + 3600)))
    }

    @Test func roundTripsThroughJSON() throws {
        let original = snapshot(stoppedAt: at(300))
        let decoded = try JSONDecoder().decode(TimerSnapshot.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }
}
