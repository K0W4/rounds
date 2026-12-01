import Foundation

enum BlockKind: String, Codable, Sendable {
    case amrap, warmup, fast, walk

    var label: String {
        switch self {
        case .amrap: "AMRAP"
        case .warmup: "AQUECENDO"
        case .fast: "RÁPIDO"
        case .walk: "CAMINHANDO"
        }
    }
}

struct TimerBlock: Codable, Equatable, Sendable {
    let kind: BlockKind
    let seconds: Int
}

enum TimerState: Equatable, Sendable {
    case countdown(secondsLeft: Int)
    case running(blockIndex: Int, blockRemaining: TimeInterval, totalRemaining: TimeInterval)
    case finished

    /// Changes exactly when a cue should play: each countdown second, each block start, the end.
    var cueKey: Int {
        switch self {
        case .countdown(let secondsLeft): -secondsLeft
        case .running(let blockIndex, _, _): blockIndex
        case .finished: Int.max
        }
    }
}

/// Pure timer math for both AMRAP (one block) and intervals (many blocks).
/// Everything derives from `startDate`; callers pass `now`. No tick counting, no drift.
struct TimerClock: Equatable, Sendable {
    static let countdownSeconds = 3

    /// When the user tapped start; work begins after the 3-2-1 countdown.
    let startDate: Date
    let blocks: [TimerBlock]

    var totalSeconds: Int { blocks.reduce(0) { $0 + $1.seconds } }
    var workStartDate: Date { startDate.addingTimeInterval(TimeInterval(Self.countdownSeconds)) }
    var endDate: Date { workStartDate.addingTimeInterval(TimeInterval(totalSeconds)) }

    func state(at now: Date) -> TimerState {
        let elapsed = now.timeIntervalSince(workStartDate)
        if elapsed < 0 { return .countdown(secondsLeft: Int((-elapsed).rounded(.up))) }
        let total = TimeInterval(totalSeconds)
        var blockEnd: TimeInterval = 0
        for (index, block) in blocks.enumerated() {
            blockEnd += TimeInterval(block.seconds)
            if elapsed < blockEnd {
                return .running(blockIndex: index, blockRemaining: blockEnd - elapsed, totalRemaining: total - elapsed)
            }
        }
        return .finished
    }

    /// Seconds of actual work done by `now`, clamped to 0...totalSeconds.
    func workedSeconds(at now: Date) -> Int {
        Int(min(max(now.timeIntervalSince(workStartDate), 0), TimeInterval(totalSeconds)))
    }
}

extension TimerClock {
    /// Number of fast blocks (interval rounds) in the session.
    var totalRounds: Int { blocks.filter { $0.kind == .fast }.count }

    /// 1-based interval round that `blockIndex` belongs to; 0 during the warm-up walk.
    func round(atBlock blockIndex: Int) -> Int {
        blocks[...blockIndex].filter { $0.kind == .fast }.count
    }

    /// Blocks of `kind` fully finished by `now`.
    func completedBlocks(of kind: BlockKind, at now: Date) -> Int {
        let elapsed = now.timeIntervalSince(workStartDate)
        var blockEnd: TimeInterval = 0
        var count = 0
        for block in blocks {
            blockEnd += TimeInterval(block.seconds)
            if blockEnd > elapsed { break }
            if block.kind == kind { count += 1 }
        }
        return count
    }
}

extension IntervalSpec {
    /// Optional warm-up walk, then `rounds` × (fast, walk).
    var blocks: [TimerBlock] {
        var blocks: [TimerBlock] = []
        if warmupWalkMinutes > 0 { blocks.append(TimerBlock(kind: .warmup, seconds: warmupWalkMinutes * 60)) }
        for _ in 0..<rounds {
            blocks.append(TimerBlock(kind: .fast, seconds: fastSeconds))
            blocks.append(TimerBlock(kind: .walk, seconds: walkSeconds))
        }
        return blocks
    }
}
