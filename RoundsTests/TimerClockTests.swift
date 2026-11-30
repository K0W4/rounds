import Foundation
import Testing
@testable import Rounds

struct TimerClockTests {
    private let start = TrainingPlan.date(2026, 12, 2)
    private var amrap12: TimerClock {
        TimerClock(startDate: start, blocks: [TimerBlock(kind: .amrap, seconds: 720)])
    }

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func countdownRunsThreeTwoOne() {
        #expect(amrap12.state(at: at(0)) == .countdown(secondsLeft: 3))
        #expect(amrap12.state(at: at(0.5)) == .countdown(secondsLeft: 3))
        #expect(amrap12.state(at: at(1)) == .countdown(secondsLeft: 2))
        #expect(amrap12.state(at: at(2.5)) == .countdown(secondsLeft: 1))
    }

    @Test func workStartsRightAfterCountdown() {
        #expect(amrap12.workStartDate == at(3))
        #expect(amrap12.state(at: at(3)) == .running(blockIndex: 0, blockRemaining: 720, totalRemaining: 720))
    }

    @Test func remainingIsDerivedFromStartDate() {
        #expect(amrap12.state(at: at(63)) == .running(blockIndex: 0, blockRemaining: 660, totalRemaining: 660))
        #expect(amrap12.state(at: at(722.5)) == .running(blockIndex: 0, blockRemaining: 0.5, totalRemaining: 0.5))
    }

    @Test func finishesExactlyAtEndDate() {
        #expect(amrap12.endDate == at(723))
        #expect(amrap12.state(at: at(723)) == .finished)
        #expect(amrap12.state(at: at(5000)) == .finished)
    }

    @Test func workedSecondsIsClamped() {
        #expect(amrap12.workedSeconds(at: at(1)) == 0)
        #expect(amrap12.workedSeconds(at: at(103)) == 100)
        #expect(amrap12.workedSeconds(at: at(5000)) == 720)
    }

    @Test func cueKeyChangesOnlyAtCues() {
        #expect(amrap12.state(at: at(63)).cueKey == amrap12.state(at: at(400)).cueKey)
        #expect(amrap12.state(at: at(0)).cueKey != amrap12.state(at: at(1)).cueKey)
        #expect(amrap12.state(at: at(723)).cueKey == Int.max)
    }
}
