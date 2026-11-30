import Foundation
import Testing
@testable import Rounds

struct IntervalClockTests {
    private let start = TrainingPlan.date(2026, 12, 1)
    /// 5 min walk + 8 × (30 s fast / 90 s walk)
    private let phase1 = TrainingPlan.content(for: .base).intervals
    /// 10 × (60 s / 60 s), no warm-up walk
    private let phase3 = TrainingPlan.content(for: .cindy).intervals

    private func clock(_ spec: IntervalSpec) -> TimerClock { TimerClock(startDate: start, blocks: spec.blocks) }
    /// `seconds` after the countdown ends.
    private func work(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(TimeInterval(TimerClock.countdownSeconds) + seconds)
    }

    @Test func phase1BlocksStartWithWarmUpWalk() {
        let blocks = phase1.blocks
        #expect(blocks.count == 17)
        #expect(blocks[0] == TimerBlock(kind: .warmup, seconds: 300))
        #expect(blocks[1] == TimerBlock(kind: .fast, seconds: 30))
        #expect(blocks[2] == TimerBlock(kind: .walk, seconds: 90))
        #expect(clock(phase1).totalSeconds == 1260)
    }

    @Test func phase3HasNoWarmUp() {
        let blocks = phase3.blocks
        #expect(blocks.count == 20)
        #expect(blocks.first == TimerBlock(kind: .fast, seconds: 60))
        #expect(clock(phase3).totalSeconds == 1200)
    }

    @Test func firstInstantIsWarmUp() {
        #expect(clock(phase1).state(at: work(0)) == .running(blockIndex: 0, blockRemaining: 300, totalRemaining: 1260))
    }

    @Test func blockChangesExactlyAtTransition() {
        let c = clock(phase1)
        #expect(c.state(at: work(299.5)) == .running(blockIndex: 0, blockRemaining: 0.5, totalRemaining: 960.5))
        #expect(c.state(at: work(300)) == .running(blockIndex: 1, blockRemaining: 30, totalRemaining: 960))
        #expect(c.state(at: work(330)) == .running(blockIndex: 2, blockRemaining: 90, totalRemaining: 930))
    }

    @Test func lastBlockThenFinished() {
        let c = clock(phase1)
        #expect(c.state(at: work(1259)) == .running(blockIndex: 16, blockRemaining: 1, totalRemaining: 1))
        #expect(c.state(at: work(1260)) == .finished)
    }

    @Test func roundNumberFollowsFastBlocks() {
        let c = clock(phase1)
        #expect(c.totalRounds == 8)
        #expect(c.round(atBlock: 0) == 0)
        #expect(c.round(atBlock: 1) == 1)
        #expect(c.round(atBlock: 2) == 1)
        #expect(c.round(atBlock: 3) == 2)
        #expect(c.round(atBlock: 16) == 8)
    }

    @Test func completedIntervalsCountFinishedFastBlocks() {
        let c = clock(phase1)
        #expect(c.completedBlocks(of: .fast, at: work(-2)) == 0)
        #expect(c.completedBlocks(of: .fast, at: work(329)) == 0)
        #expect(c.completedBlocks(of: .fast, at: work(330)) == 1)
        #expect(c.completedBlocks(of: .fast, at: work(5000)) == 8)
    }
}
