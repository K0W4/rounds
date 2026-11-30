# M2 — Timers + salvar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Run a Cindy AMRAP or a treadmill interval session from the Hoje tab with a drift-free timer, cues and an end-of-timer notification, then save it (or any manual entry) to SwiftData and see it in a simple Histórico list.

**Architecture:** One pure value type, `TimerClock` (start date + list of blocks), answers every timer question for a given `now`: countdown, current block, remaining time, worked seconds, completed intervals. AMRAP is a clock with one block; intervals are a clock built from `IntervalSpec.blocks`. A small `@Observable TimerSession` holds only what the user changes (rounds, extra reps, stop time); `TimerScreen` renders `clock.state(at:)` inside a `TimelineView` and plays cues when `state.cueKey` changes. Finishing or stopping opens `WorkoutLogForm` prefilled from a pure `WorkoutDraft`, which also powers manual entry; saving inserts a SwiftData `WorkoutLog`.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, AVFoundation (synthesized beeps), UserNotifications, Swift Testing, XcodeGen, Xcode 27 (iOS 26 deployment target).

**Spec:** `docs/superpowers/specs/2026-11-30-rounds-design.md` (milestone M2). Plan content: `docs/training-plan.md`. Previous milestone: `docs/superpowers/plans/2026-11-30-m1-plan-today.md`.

## Global Constraints

- iOS 26.0 minimum, iPhone only, portrait. No third-party packages.
- UI strings in Brazilian Portuguese; code, comments and commits in English.
- Never commit personal data (weight, waist, height, diet). Workout logs live only in SwiftData on the device.
- Timer math is pure: `TimerClock` never reads `Date.now`; callers pass `now`. Remaining time is derived from the start `Date`, never by counting ticks.
- Tests: Swift Testing, pure logic only (`TimerClock`, `IntervalSpec.blocks`, `WorkoutDraft.manual`). No UI tests.
- The `.xcodeproj` is generated and not committed: run `xcodegen generate` after adding or removing any file.
- Build: `xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
- Test: `xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
- Before saying a task is done: build the app scheme and run the unit tests.
- Commits: `type: description`, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- `WorkoutKind` raw values are persisted: never rename cases.

## Decisions taken for M2 (Kowa, 2026-11-30)

- **No pause** in either timer. "Parar" asks for confirmation, then opens the summary with what was done.
- **Sounds play even with the silent switch on** (`AVAudioSession` category `.playback`, `.mixWithOthers` so music keeps going). Beeps are synthesized, no audio assets.
- **Saturday walk** is logged with a duration in minutes (default 30), as kind `optional`. Saturday "Cindy livre" is logged as kind `cindy`.
- **Saved sessions show in the Histórico tab** as a simple list (newest first, swipe to delete). M4 evolves this same screen.
- `isTest` is not stored: it is `kind == .test`.
- Notification permission is requested the first time a timer starts.

## File structure

```
Rounds/
  RoundsApp.swift                    + .modelContainer(for: WorkoutLog.self)
  RootView.swift                     Histórico tab → HistoryView
  Timer/
    TimerClock.swift                 BlockKind, TimerBlock, TimerState, TimerClock (pure math) + IntervalSpec.blocks
    TimerSession.swift               @Observable running session: rounds, extra reps, stop, draft
    TimerScreen.swift                full-screen timer UI (countdown, AMRAP, intervals, end flow)
    CuePlayer.swift                  synthesized beeps via AVAudioEngine
  Notifications/
    NotificationScheduler.swift      end-of-timer local notification
  Data/
    WorkoutDraft.swift               pure editable values + manual defaults + WorkoutKind log labels
    WorkoutLog.swift                 SwiftData @Model
  Features/
    Log/WorkoutLogForm.swift         summary sheet + manual entry form
    History/HistoryView.swift        temporary list of saved sessions
    Today/TodayView.swift            start buttons, manual entry toolbar button
RoundsTests/
  TimerClockTests.swift              AMRAP clock math
  IntervalClockTests.swift           interval blocks and boundaries
  WorkoutDraftTests.swift            manual entry defaults per plan day
```

Tracker mapping (spec task IDs): Task 1 = M2-1 · Task 2 = M2-3 · Task 3 = M2-6 (starts) · Task 4 = M2-2 + M2-6 · Task 5 = M2-4 · Task 6 = M2-5 · Task 7 = M2 exit.

---

### Task 1: `TimerClock` + AMRAP math tests (M2-1)

**Files:**
- Create: `Rounds/Timer/TimerClock.swift`
- Test: `RoundsTests/TimerClockTests.swift`

**Interfaces:**
- Consumes: `TrainingPlan.date(_:_:_:)` (tests only).
- Produces:
  - `enum BlockKind: Sendable { case amrap, warmup, fast, walk }` with `var label: String`
  - `struct TimerBlock: Equatable, Sendable { let kind: BlockKind; let seconds: Int }`
  - `enum TimerState: Equatable, Sendable { case countdown(secondsLeft: Int); case running(blockIndex: Int, blockRemaining: TimeInterval, totalRemaining: TimeInterval); case finished }` with `var cueKey: Int`
  - `struct TimerClock: Equatable, Sendable { static let countdownSeconds = 3; let startDate: Date; let blocks: [TimerBlock]; var totalSeconds: Int; var workStartDate: Date; var endDate: Date; func state(at now: Date) -> TimerState; func workedSeconds(at now: Date) -> Int }`

- [ ] **Step 1: Write the failing test**

`RoundsTests/TimerClockTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:RoundsTests/TimerClockTests -quiet`
Expected: FAIL — compile error `cannot find 'TimerClock' in scope`.

- [ ] **Step 3: Write minimal implementation**

`Rounds/Timer/TimerClock.swift`:

```swift
import Foundation

enum BlockKind: Sendable {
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

struct TimerBlock: Equatable, Sendable {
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: PASS (all `PlanCalendarTests` and `TimerClockTests`).

- [ ] **Step 5: Commit**

```bash
git add Rounds/Timer/TimerClock.swift RoundsTests/TimerClockTests.swift
git commit -m "feat: add pure timer clock with AMRAP math tests"
```

---

### Task 2: Interval blocks + boundary tests (M2-3)

**Files:**
- Modify: `Rounds/Timer/TimerClock.swift` (append two extensions)
- Test: `RoundsTests/IntervalClockTests.swift`

**Interfaces:**
- Consumes: `TimerClock`, `TimerBlock`, `BlockKind` (Task 1); `IntervalSpec`, `TrainingPlan.content(for:)` (M1).
- Produces:
  - `extension IntervalSpec { var blocks: [TimerBlock] }` — optional warm-up walk, then `rounds × (fast, walk)`.
  - `extension TimerClock { var totalRounds: Int; func round(atBlock blockIndex: Int) -> Int; func completedBlocks(of kind: BlockKind, at now: Date) -> Int }`

- [ ] **Step 1: Write the failing test**

`RoundsTests/IntervalClockTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:RoundsTests/IntervalClockTests -quiet`
Expected: FAIL — compile error `value of type 'IntervalSpec' has no member 'blocks'`.

- [ ] **Step 3: Write minimal implementation**

Append to `Rounds/Timer/TimerClock.swift`:

```swift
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: PASS (all suites).

- [ ] **Step 5: Commit**

```bash
git add Rounds/Timer/TimerClock.swift RoundsTests/IntervalClockTests.swift
git commit -m "feat: derive interval blocks and rounds from the timer clock"
```

---

### Task 3: `WorkoutLog` + log form + manual entry + Histórico list (M2-6, part 1)

**Files:**
- Create: `Rounds/Data/WorkoutDraft.swift`, `Rounds/Data/WorkoutLog.swift`, `Rounds/Features/Log/WorkoutLogForm.swift`, `Rounds/Features/History/HistoryView.swift`
- Modify: `Rounds/RoundsApp.swift`, `Rounds/RootView.swift`, `Rounds/Features/Today/TodayView.swift`
- Test: `RoundsTests/WorkoutDraftTests.swift`

**Interfaces:**
- Consumes: `DayWorkout`, `PlanCalendar.workout(on:)`, `TrainingPlan` (M1); `IntervalSpec.blocks` (Task 2).
- Produces:
  - `struct WorkoutDraft: Equatable, Identifiable { var date: Date; var kind: WorkoutKind; var durationSeconds: Int; var rounds = 0; var extraReps = 0; var intervalsCompleted = 0; var notes = ""; var id: Date; static func manual(for workout: DayWorkout?, on date: Date) -> WorkoutDraft }`
  - `extension WorkoutKind { static let loggable: [WorkoutKind]; var logTitle: String; var isAMRAP: Bool }`
  - `@Model final class WorkoutLog { date, kindRaw, durationSeconds, rounds?, extraReps?, intervalsCompleted?, notes?; var kind: WorkoutKind; var isTest: Bool; init(_ draft: WorkoutDraft) }`
  - `struct WorkoutLogForm: View { init(title: String, draft: WorkoutDraft, confirmsDiscard: Bool = false, onFinish: @escaping () -> Void) }`
  - `struct HistoryView: View`

- [ ] **Step 1: Write the failing test**

`RoundsTests/WorkoutDraftTests.swift`:

```swift
import Foundation
import Testing
@testable import Rounds

struct WorkoutDraftTests {
    private func draft(_ year: Int, _ month: Int, _ day: Int) -> WorkoutDraft {
        let date = TrainingPlan.date(year, month, day)
        return WorkoutDraft.manual(for: PlanCalendar.workout(on: date), on: date)
    }

    @Test func initialTestDefaultsToTwentyMinuteTest() {
        let d = draft(2026, 12, 2)
        #expect(d.kind == .test)
        #expect(d.durationSeconds == 1200)
        #expect(d.rounds == 0)
    }

    @Test func cindyDayUsesPhaseMinutes() {
        let d = draft(2026, 12, 21)
        #expect(d.kind == .cindy)
        #expect(d.durationSeconds == 960)
    }

    @Test func treadmillDayPrefillsAllIntervals() {
        let d = draft(2026, 12, 1)
        #expect(d.kind == .treadmillCore)
        #expect(d.durationSeconds == 1260)
        #expect(d.intervalsCompleted == 8)
    }

    @Test func saturdayDefaultsToThirtyMinuteWalk() {
        let d = draft(2026, 12, 5)
        #expect(d.kind == .optional)
        #expect(d.durationSeconds == 1800)
    }

    @Test func beforePlanDefaultsToPhase1Cindy() {
        let d = draft(2026, 11, 30)
        #expect(d.kind == .cindy)
        #expect(d.durationSeconds == 720)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:RoundsTests/WorkoutDraftTests -quiet`
Expected: FAIL — compile error `cannot find 'WorkoutDraft' in scope`.

- [ ] **Step 3: Write `WorkoutDraft` (pure)**

`Rounds/Data/WorkoutDraft.swift`:

```swift
import Foundation

/// Editable values behind the timer summary and manual entry. Pure: no SwiftData, no clock.
struct WorkoutDraft: Equatable, Identifiable {
    var date: Date
    var kind: WorkoutKind
    var durationSeconds: Int
    var rounds = 0
    var extraReps = 0
    var intervalsCompleted = 0
    var notes = ""

    var id: Date { date }

    /// Defaults for logging by hand, from that day's plan workout (`nil` = before the plan starts).
    static func manual(for workout: DayWorkout?, on date: Date) -> WorkoutDraft {
        guard let workout else {
            return WorkoutDraft(date: date, kind: .cindy,
                                durationSeconds: TrainingPlan.content(for: .base).amrapMinutes * 60)
        }
        switch workout.kind {
        case .cindy, .test:
            return WorkoutDraft(date: date, kind: workout.kind, durationSeconds: (workout.amrapMinutes ?? 0) * 60)
        case .treadmillCore:
            let spec = workout.content.intervals
            return WorkoutDraft(date: date, kind: .treadmillCore,
                                durationSeconds: spec.blocks.reduce(0) { $0 + $1.seconds },
                                intervalsCompleted: spec.rounds)
        case .optional, .rest:
            return WorkoutDraft(date: date, kind: .optional, durationSeconds: 30 * 60)
        }
    }
}

extension WorkoutKind {
    /// What the log form offers. `.optional` means the Saturday walk; Saturday "Cindy livre" logs as `.cindy`.
    static let loggable: [WorkoutKind] = [.cindy, .test, .treadmillCore, .optional]

    var logTitle: String {
        switch self {
        case .cindy: "Cindy"
        case .test: "Teste (Cindy 20 min)"
        case .treadmillCore: "Esteira + core"
        case .optional: "Caminhada"
        case .rest: "Descanso"
        }
    }

    var isAMRAP: Bool { self == .cindy || self == .test }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: PASS (all suites).

- [ ] **Step 5: Write `WorkoutLog`**

`Rounds/Data/WorkoutLog.swift`:

```swift
import Foundation
import SwiftData

@Model
final class WorkoutLog {
    var date: Date
    /// `WorkoutKind.rawValue`. `optional` = Saturday walk; Saturday "Cindy livre" is stored as `cindy`.
    var kindRaw: String
    var durationSeconds: Int
    var rounds: Int?
    var extraReps: Int?
    var intervalsCompleted: Int?
    var notes: String?

    var kind: WorkoutKind { WorkoutKind(rawValue: kindRaw) ?? .cindy }
    var isTest: Bool { kind == .test }

    init(_ draft: WorkoutDraft) {
        date = draft.date
        kindRaw = draft.kind.rawValue
        durationSeconds = draft.durationSeconds
        rounds = draft.kind.isAMRAP ? draft.rounds : nil
        extraReps = draft.kind.isAMRAP ? draft.extraReps : nil
        intervalsCompleted = draft.kind == .treadmillCore ? draft.intervalsCompleted : nil
        notes = draft.notes.isEmpty ? nil : draft.notes
    }
}
```

- [ ] **Step 6: Write the form**

`Rounds/Features/Log/WorkoutLogForm.swift`:

```swift
import SwiftData
import SwiftUI

/// Summary sheet at the end of a timer, and manual entry from Hoje.
struct WorkoutLogForm: View {
    let title: String
    /// Timer summaries ask before throwing a finished workout away; manual entry just cancels.
    let confirmsDiscard: Bool
    let onFinish: () -> Void

    @State private var draft: WorkoutDraft
    @State private var askingDiscard = false
    @Environment(\.modelContext) private var modelContext

    init(title: String, draft: WorkoutDraft, confirmsDiscard: Bool = false, onFinish: @escaping () -> Void) {
        self.title = title
        self.confirmsDiscard = confirmsDiscard
        self.onFinish = onFinish
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Treino", selection: $draft.kind) {
                        ForEach(WorkoutKind.loggable, id: \.self) { Text($0.logTitle).tag($0) }
                    }
                    DatePicker("Data", selection: $draft.date, in: ...Date.now, displayedComponents: .date)
                    Stepper("Duração: \(minutes.wrappedValue) min", value: minutes, in: 1...120)
                }
                if draft.kind.isAMRAP {
                    Section("Resultado") {
                        Stepper("Rounds: \(draft.rounds)", value: $draft.rounds, in: 0...99)
                        Stepper("Reps extras: \(draft.extraReps)", value: $draft.extraReps, in: 0...29)
                    }
                }
                if draft.kind == .treadmillCore {
                    Section("Resultado") {
                        Stepper("Intervalos: \(draft.intervalsCompleted)", value: $draft.intervalsCompleted, in: 0...20)
                    }
                }
                Section("Notas") {
                    TextField("Opcional", text: $draft.notes, axis: .vertical)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(confirmsDiscard ? "Descartar" : "Cancelar") {
                        if confirmsDiscard { askingDiscard = true } else { onFinish() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        modelContext.insert(WorkoutLog(draft))
                        try? modelContext.save()
                        onFinish()
                    }
                }
            }
            .confirmationDialog("Descartar este treino?", isPresented: $askingDiscard, titleVisibility: .visible) {
                Button("Descartar", role: .destructive, action: onFinish)
            }
        }
        .interactiveDismissDisabled(confirmsDiscard)
    }

    /// Edits whole minutes; untouched timer durations keep their exact seconds.
    private var minutes: Binding<Int> {
        Binding(get: { max(1, draft.durationSeconds / 60) },
                set: { draft.durationSeconds = $0 * 60 })
    }
}

#Preview {
    WorkoutLogForm(title: "Resumo",
                   draft: WorkoutDraft(date: .now, kind: .cindy, durationSeconds: 720, rounds: 7, extraReps: 12),
                   confirmsDiscard: true) {}
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
```

- [ ] **Step 7: Write the Histórico list**

`Rounds/Features/History/HistoryView.swift`:

```swift
import SwiftData
import SwiftUI

/// Temporary M2 list of saved sessions. M4 adds week grouping, charts and editing.
struct HistoryView: View {
    @Query(sort: \WorkoutLog.date, order: .reverse) private var logs: [WorkoutLog]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            List {
                ForEach(logs) { log in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(log.kind.logTitle).font(.headline)
                        Text(detail(for: log)).foregroundStyle(.secondary)
                        Text(log.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onDelete { offsets in
                    for index in offsets { modelContext.delete(logs[index]) }
                }
            }
            .overlay {
                if logs.isEmpty {
                    ContentUnavailableView("Nenhum treino ainda", systemImage: "list.bullet",
                                           description: Text("Termine um timer ou registre manualmente na aba Hoje."))
                }
            }
            .navigationTitle("Histórico")
        }
    }

    private func detail(for log: WorkoutLog) -> String {
        let minutes = "\(log.durationSeconds / 60) min"
        if let rounds = log.rounds { return "\(rounds) rounds + \(log.extraReps ?? 0) reps · \(minutes)" }
        if let intervals = log.intervalsCompleted { return "\(intervals) intervalos · \(minutes)" }
        return minutes
    }
}

#Preview {
    HistoryView().modelContainer(for: WorkoutLog.self, inMemory: true)
}
```

- [ ] **Step 8: Wire the container, the tab and the manual entry button**

`Rounds/RoundsApp.swift` — replace `RootView()` inside `WindowGroup` with:

```swift
            RootView()
                .modelContainer(for: WorkoutLog.self)
```

`Rounds/RootView.swift` — replace the whole `Tab("Histórico", …) { … }` block with:

```swift
            Tab("Histórico", systemImage: "chart.line.uptrend.xyaxis") {
                HistoryView()
            }
```

and the preview with:

```swift
#Preview {
    RootView()
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
```

`Rounds/Features/Today/TodayView.swift` — add below `let date: Date`:

```swift
    @State private var manualDraft: WorkoutDraft?
```

and right after `.navigationTitle("Hoje")` add:

```swift
            .toolbar {
                Button("Registrar manualmente", systemImage: "square.and.pencil") {
                    manualDraft = .manual(for: PlanCalendar.workout(on: date), on: date)
                }
            }
            .sheet(item: $manualDraft) { draft in
                WorkoutLogForm(title: "Registrar treino", draft: draft) { manualDraft = nil }
            }
```

- [ ] **Step 9: Build and test**

Run: `xcodegen generate && xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: build succeeds, all tests PASS. In the simulator: Hoje → pencil button → Salvar → the entry shows in Histórico; swipe deletes it.

- [ ] **Step 10: Commit**

```bash
git add Rounds/Data Rounds/Features/Log Rounds/Features/History RoundsTests/WorkoutDraftTests.swift Rounds/RoundsApp.swift Rounds/RootView.swift Rounds/Features/Today/TodayView.swift
git commit -m "feat: save workouts with SwiftData, manual entry and history list"
```

---

### Task 4: AMRAP screen with cues and summary (M2-2, M2-6 part 2)

**Files:**
- Create: `Rounds/Timer/TimerSession.swift`, `Rounds/Timer/CuePlayer.swift`, `Rounds/Timer/TimerScreen.swift`
- Modify: `Rounds/Features/Today/TodayView.swift`

**Interfaces:**
- Consumes: `TimerClock`, `TimerState.cueKey`, `TimerClock.completedBlocks(of:at:)` (Tasks 1–2); `WorkoutDraft`, `WorkoutKind.isAMRAP`/`logTitle`, `WorkoutLogForm` (Task 3).
- Produces:
  - `@Observable @MainActor final class TimerSession: Identifiable { nonisolated let id: UUID; let kind: WorkoutKind; let clock: TimerClock; private(set) var rounds: Int; var extraReps: Int; private(set) var stoppedAt: Date?; init(kind:blocks:startDate:); func addRound(); func undoRound(); func stop(at:); func draft(at:) -> WorkoutDraft; static func amrap(kind:minutes:startDate:) -> TimerSession }`
  - `@MainActor final class CuePlayer { static let shared; enum Cue { tick, go, end }; func activate(); func deactivate(); func play(_:) }`
  - `struct TimerScreen: View { @Bindable var session: TimerSession }` with a private `intervalView(...)` slot filled in Task 5.

- [ ] **Step 1: Write `TimerSession`**

`Rounds/Timer/TimerSession.swift`:

```swift
import Foundation
import Observation

/// One running timer. Displayed time always comes from `clock` + the current date;
/// this object only holds what the user changes.
@Observable @MainActor
final class TimerSession: Identifiable {
    nonisolated let id = UUID()
    /// What gets logged: `.cindy`, `.test` or `.treadmillCore`.
    let kind: WorkoutKind
    let clock: TimerClock
    private(set) var rounds = 0
    var extraReps = 0
    /// Set when the user stops early; freezes the display at that instant.
    private(set) var stoppedAt: Date?

    init(kind: WorkoutKind, blocks: [TimerBlock], startDate: Date) {
        self.kind = kind
        clock = TimerClock(startDate: startDate, blocks: blocks)
    }

    static func amrap(kind: WorkoutKind, minutes: Int, startDate: Date) -> TimerSession {
        TimerSession(kind: kind, blocks: [TimerBlock(kind: .amrap, seconds: minutes * 60)], startDate: startDate)
    }

    func addRound() { rounds += 1 }
    func undoRound() { rounds = max(0, rounds - 1) }
    func stop(at date: Date) { stoppedAt = date }

    /// Summary prefilled with what was done by `now`.
    func draft(at now: Date) -> WorkoutDraft {
        WorkoutDraft(date: clock.startDate, kind: kind,
                     durationSeconds: clock.workedSeconds(at: now),
                     rounds: rounds, extraReps: extraReps,
                     intervalsCompleted: clock.completedBlocks(of: .fast, at: now))
    }
}
```

- [ ] **Step 2: Write `CuePlayer`**

`Rounds/Timer/CuePlayer.swift`:

```swift
import AVFoundation

/// Short synthesized beeps (no audio assets). Category `.playback` so they play with the
/// silent switch on; `.mixWithOthers` so music keeps playing.
@MainActor
final class CuePlayer {
    static let shared = CuePlayer()

    enum Cue {
        case tick, go, end

        var frequency: Double { self == .tick ? 660 : 880 }
        var duration: Double {
            switch self {
            case .tick: 0.15
            case .go: 0.4
            case .end: 1.2
            }
        }
    }

    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private init() {
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
    }

    func activate() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        try? engine.start()
    }

    func deactivate() {
        node.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func play(_ cue: Cue) {
        if !engine.isRunning { try? engine.start() } // restarts after interruptions (calls, Siri)
        let frameCount = AVAudioFrameCount(cue.duration * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Double(i) / format.sampleRate
            let fadeOut = min(1, (cue.duration - t) * 20) // 50 ms fade avoids a click at the end
            samples[i] = Float(sin(2 * .pi * cue.frequency * t) * 0.6 * fadeOut)
        }
        node.scheduleBuffer(buffer)
        node.play()
    }
}
```

- [ ] **Step 3: Write `TimerScreen` (AMRAP)**

`Rounds/Timer/TimerScreen.swift`:

```swift
import SwiftUI

struct TimerScreen: View {
    @Bindable var session: TimerSession
    @Environment(\.dismiss) private var dismiss
    @State private var askingStop = false
    @State private var summary: WorkoutDraft?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let state = session.clock.state(at: session.stoppedAt ?? context.date)
            content(for: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                .onChange(of: state.cueKey, initial: true) { _, key in cue(key) }
                .sensoryFeedback(trigger: state.cueKey) { _, key in haptic(key) }
        }
        .safeAreaInset(edge: .top) { topBar }
        .background(.black)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.increase, trigger: session.rounds)
        .confirmationDialog("Parar o treino?", isPresented: $askingStop, titleVisibility: .visible) {
            Button("Parar e revisar", role: .destructive, action: stop)
        }
        .sheet(item: $summary) { draft in
            WorkoutLogForm(title: "Resumo", draft: draft, confirmsDiscard: true) { dismiss() }
        }
        .onAppear { CuePlayer.shared.activate() }
        .onDisappear { CuePlayer.shared.deactivate() }
    }

    private var topBar: some View {
        HStack {
            Text(session.kind.isAMRAP ? session.kind.logTitle : "Intervalos")
                .font(.headline)
            Spacer()
            if summary == nil {
                Button("Parar", role: .destructive) { askingStop = true }
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private func content(for state: TimerState) -> some View {
        switch state {
        case .countdown(let secondsLeft):
            Text("\(secondsLeft)")
                .font(.system(size: 180, weight: .black, design: .rounded))
                .foregroundStyle(.orange)
                .contentTransition(.numericText(countsDown: true))
        case .running(let blockIndex, let blockRemaining, let totalRemaining):
            if session.kind.isAMRAP {
                amrapView(remaining: totalRemaining)
            } else {
                intervalView(blockIndex: blockIndex, blockRemaining: blockRemaining, totalRemaining: totalRemaining)
            }
        case .finished:
            Text("Fim!")
                .font(.system(size: 96, weight: .black, design: .rounded))
                .foregroundStyle(.orange)
        }
    }

    private func amrapView(remaining: TimeInterval) -> some View {
        VStack(spacing: 16) {
            Text(clockText(remaining))
                .font(.system(size: 96, weight: .bold, design: .rounded).monospacedDigit())
            Button(action: session.addRound) {
                VStack(spacing: 8) {
                    Text("\(session.rounds)")
                        .font(.system(size: 120, weight: .black, design: .rounded))
                        .contentTransition(.numericText())
                    Text("+1 round").font(.title.bold())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.black)
                .background(.orange, in: .rect(cornerRadius: 32))
            }
            .accessibilityLabel("Mais um round")
            .accessibilityValue("\(session.rounds) rounds")
            HStack {
                Button("Desfazer", systemImage: "arrow.uturn.backward", action: session.undoRound)
                    .disabled(session.rounds == 0)
                Spacer()
                Stepper(value: $session.extraReps, in: 0...29) {
                    Text("Reps extras: \(session.extraReps)")
                }
                .fixedSize()
            }
        }
    }

    /// Filled in Task 5.
    private func intervalView(blockIndex: Int, blockRemaining: TimeInterval, totalRemaining: TimeInterval) -> some View {
        Text(clockText(totalRemaining))
            .font(.system(size: 96, weight: .bold, design: .rounded).monospacedDigit())
    }

    private func clockText(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds.rounded(.up)).formatted(.time(pattern: .minuteSecond))
    }

    private func cue(_ key: Int) {
        switch key {
        case ..<0:
            CuePlayer.shared.play(.tick)
        case Int.max:
            CuePlayer.shared.play(.end)
            if summary == nil { summary = session.draft(at: session.clock.endDate) }
        default:
            CuePlayer.shared.play(.go)
        }
    }

    private func haptic(_ key: Int) -> SensoryFeedback? {
        switch key {
        case ..<0: .impact(weight: .light)
        case Int.max: .success
        default: .impact(weight: .heavy)
        }
    }

    private func stop() {
        guard summary == nil else { return }
        let now = Date.now
        if case .countdown = session.clock.state(at: now) {
            dismiss() // nothing done yet: no summary
            return
        }
        session.stop(at: now)
        summary = session.draft(at: now)
    }
}

#Preview("AMRAP") {
    TimerScreen(session: .amrap(kind: .cindy, minutes: 12, startDate: .now))
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
```

Note: the `intervalView` body above is a real (minimal) view so the file compiles and is usable; Task 5 replaces it with the full layout. Only AMRAP sessions can be started until Task 5.

- [ ] **Step 4: Add the start buttons to Hoje**

`Rounds/Features/Today/TodayView.swift` — add below `@State private var manualDraft: WorkoutDraft?`:

```swift
    @State private var session: TimerSession?
```

inside the `VStack`, right after `WorkoutCard(workout: workout)`, add:

```swift
                        actions(for: workout)
```

after the `.sheet(item: $manualDraft) { … }` modifier, add:

```swift
            .fullScreenCover(item: $session) { TimerScreen(session: $0) }
```

and add these methods inside `TodayView` (after `header(for:)`):

```swift
    @ViewBuilder
    private func actions(for workout: DayWorkout) -> some View {
        switch workout.kind {
        case .cindy, .test:
            startButton("Começar AMRAP") {
                .amrap(kind: workout.kind, minutes: workout.amrapMinutes ?? 0, startDate: .now)
            }
        case .optional:
            startButton("Começar Cindy livre") {
                .amrap(kind: .cindy, minutes: workout.amrapMinutes ?? 0, startDate: .now)
            }
            Button {
                manualDraft = .manual(for: workout, on: date)
            } label: {
                Label("Registrar caminhada", systemImage: "figure.walk").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        case .treadmillCore, .rest:
            EmptyView()
        }
    }

    private func startButton(_ title: String, makeSession: @escaping @MainActor () -> TimerSession) -> some View {
        Button {
            session = makeSession()
        } label: {
            Label(title, systemImage: "play.fill").frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
```

- [ ] **Step 5: Build and test**

Run: `xcodegen generate && xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: build succeeds, all tests PASS. In the simulator (or the `TimerScreen` preview): 3-2-1 with beeps, time counts down from 12:00, "+1 round" increments, Desfazer decrements, Parar → confirm → summary prefilled → Salvar → entry in Histórico.

- [ ] **Step 6: Commit**

```bash
git add Rounds/Timer Rounds/Features/Today/TodayView.swift
git commit -m "feat: add AMRAP timer screen with cues and save summary"
```

---

### Task 5: Interval screen with transition cues (M2-4)

**Files:**
- Modify: `Rounds/Timer/TimerScreen.swift`, `Rounds/Features/Today/TodayView.swift`

**Interfaces:**
- Consumes: `IntervalSpec.blocks`, `TimerClock.round(atBlock:)`, `totalRounds`, `BlockKind.label` (Task 2); `TimerSession`, `TimerScreen` (Task 4).
- Produces: nothing new for later tasks.

Block transitions already beep and vibrate: `cueKey` equals the block index while running, so every block change triggers `cue(_:)` (`.go`) and the heavy haptic.

- [ ] **Step 1: Replace the interval placeholder**

In `Rounds/Timer/TimerScreen.swift`, replace the whole `/// Filled in Task 5.` `intervalView(...)` method with:

```swift
    private func intervalView(blockIndex: Int, blockRemaining: TimeInterval, totalRemaining: TimeInterval) -> some View {
        let block = session.clock.blocks[blockIndex]
        let round = session.clock.round(atBlock: blockIndex)
        let total = session.clock.totalRounds
        return VStack(spacing: 24) {
            Text(block.kind.label)
                .font(.system(size: 56, weight: .black, design: .rounded))
                .foregroundStyle(color(for: block.kind))
            Text(clockText(blockRemaining))
                .font(.system(size: 120, weight: .bold, design: .rounded).monospacedDigit())
            Text(round == 0 ? "\(total) intervalos a seguir" : "Round \(round)/\(total)")
                .font(.title2.bold())
            Text("Total restante \(clockText(totalRemaining))")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color(for: block.kind).opacity(0.15), in: .rect(cornerRadius: 32))
    }

    private func color(for kind: BlockKind) -> Color {
        switch kind {
        case .fast, .amrap: .orange
        case .walk: .green
        case .warmup: .blue
        }
    }
```

and add a second preview at the end of the file:

```swift
#Preview("Intervalos F1") {
    TimerScreen(session: TimerSession(kind: .treadmillCore,
                                      blocks: TrainingPlan.content(for: .base).intervals.blocks,
                                      startDate: .now.addingTimeInterval(-300)))
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
```

- [ ] **Step 2: Add the start button to Hoje**

In `Rounds/Features/Today/TodayView.swift`, inside `actions(for:)`, replace:

```swift
        case .treadmillCore, .rest:
            EmptyView()
```

with:

```swift
        case .treadmillCore:
            startButton("Começar intervalos") {
                TimerSession(kind: .treadmillCore, blocks: workout.content.intervals.blocks, startDate: .now)
            }
        case .rest:
            EmptyView()
```

- [ ] **Step 3: Build and test**

Run: `xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: build succeeds, all tests PASS. The "Intervalos F1" preview shows RÁPIDO, 0:30 counting down, "Round 1/8"; a beep plays at the switch to CAMINHANDO.

- [ ] **Step 4: Commit**

```bash
git add Rounds/Timer/TimerScreen.swift Rounds/Features/Today/TodayView.swift
git commit -m "feat: add interval timer screen with block transition cues"
```

---

### Task 6: Screen awake + end-of-timer notification (M2-5)

**Files:**
- Create: `Rounds/Notifications/NotificationScheduler.swift`
- Modify: `Rounds/Timer/TimerScreen.swift`

**Interfaces:**
- Consumes: `TimerClock.endDate` (Task 1), `TimerScreen` (Task 4).
- Produces: `@MainActor enum NotificationScheduler { static func scheduleTimerEnd(at endDate: Date) async; static func cancelTimerEnd() }`

- [ ] **Step 1: Write the scheduler**

`Rounds/Notifications/NotificationScheduler.swift`:

```swift
import Foundation
import UserNotifications

/// Local notification at the end of a running timer, so a backgrounded app still says it's over.
/// No delegate: while the app is in the foreground the notification is not shown (the screen cues cover it).
@MainActor
enum NotificationScheduler {
    private static let timerEndID = "timer-end"

    static func scheduleTimerEnd(at endDate: Date) async {
        let center = UNUserNotificationCenter.current()
        // First call shows the permission prompt; later calls return the saved answer.
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true,
              !Task.isCancelled else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Tempo!"
        content.body = "Treino terminado. Abra o Rounds pra salvar."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: timerEndID, content: content, trigger: trigger))
    }

    static func cancelTimerEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timerEndID])
    }
}
```

- [ ] **Step 2: Hook it and the idle timer into `TimerScreen`**

In `Rounds/Timer/TimerScreen.swift`, add `import UIKit` below `import SwiftUI`, then replace:

```swift
        .onAppear { CuePlayer.shared.activate() }
        .onDisappear { CuePlayer.shared.deactivate() }
```

with:

```swift
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            CuePlayer.shared.activate()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            CuePlayer.shared.deactivate()
            NotificationScheduler.cancelTimerEnd() // stopped early or closed: no stale "Tempo!"
        }
        .task { await NotificationScheduler.scheduleTimerEnd(at: session.clock.endDate) }
```

In `stop()`, add `NotificationScheduler.cancelTimerEnd()` right after `let now = Date.now`, so stopping early cancels it even while the summary sheet is still open:

```swift
        let now = Date.now
        NotificationScheduler.cancelTimerEnd()
```

- [ ] **Step 3: Build and test**

Run: `xcodegen generate && xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: build succeeds, all tests PASS. In the simulator: start an AMRAP, allow notifications, press Home (⇧⌘H), wait for the end → "Tempo!" banner; reopen → "Fim!" and summary sheet. Start again and stop early → no banner at the original end time.

- [ ] **Step 4: Commit**

```bash
git add Rounds/Notifications Rounds/Timer/TimerScreen.swift
git commit -m "feat: keep screen awake and notify at timer end"
```

---

### Task 7: Install on iPhone + M2 exit check

**Files:** none (manual verification by Kowa).

- [ ] **Step 1: Install**

Open `Rounds.xcodeproj` in Xcode (after `xcodegen generate`), pick Kowa's iPhone as destination, Run (⌘R). The SwiftData store starts empty; the M1 app data is unaffected.

- [ ] **Step 2: Exit check (spec M2)**

1. Do a full Cindy with the timer (02/12 is the initial test — good real run): 3-2-1 beeps with the silent switch on, rounds counted, end beep + vibration, summary prefilled → Salvar → visible in Histórico.
2. Start any timer, lock the phone or switch apps, wait for the end → "Tempo!" notification arrives.
3. Screen did not auto-lock while the timer screen was open.

- [ ] **Step 3: Final verification**

Run: `xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
Expected: build succeeds, all tests PASS.

---

## Tracker updates

Tracker: https://claude.ai/artifact/Kc2stJsYtZN9Yv2ygFujkH (collection `tasks`, doc id = task code).
After each task, `ArtifactData` `get` the row(s) to read their `version`, then `update` with `{"status": "done"}` and `if_version` set to that version:

| Plan task | Tracker rows |
|---|---|
| Task 1 | M2-1 |
| Task 2 | M2-3 |
| Task 3 | M2-6 → `doing` |
| Task 4 | M2-2, M2-6 |
| Task 5 | M2-4 |
| Task 6 | M2-5 |
| Task 7 | M2 row in `milestones` → `done` (after Kowa confirms the exit check) |
