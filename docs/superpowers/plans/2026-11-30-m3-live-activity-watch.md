# M3 — Live Activity + Apple Watch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While a timer runs, a Live Activity shows it on the Lock Screen, Dynamic Island and Apple Watch Smart Stack, and "+1 round" works from the Lock Screen and the Watch with the in-app counter matching.

**Architecture:** The running `TimerSession` moves from `TodayView`'s `@State` to an app-level `TimerStore.shared`. The store persists a small Codable `TimerSnapshot` in `UserDefaults` (so a session survives the app being killed in the background) and mirrors every change to the Live Activity through `LiveActivityController`. A new widget extension renders the activity. `AddRoundIntent` (a `LiveActivityIntent`, compiled into both targets) runs in the app process and reaches the store through a tiny `RoundCounter` bridge, because the widget target can't see app types.

**Tech Stack:** Swift 6, SwiftUI, ActivityKit, WidgetKit, AppIntents, Swift Testing, XcodeGen, Xcode 27 (iOS 26).

**Spec:** `docs/superpowers/specs/2026-11-30-rounds-design.md` (milestone M3, "Live Activity" and "Live Activity + '+1 round'"). Previous plan: `docs/superpowers/plans/2026-11-30-m2-timers-save.md`.

**Prerequisite:** PRs #1 (M2), #2 (Cindy always 20 min) and #3 (app icon) merged into `main`. Branch `feat/m3-live-activity` from that `main`.

## Global Constraints

- iOS 26.0 minimum, iPhone only. No third-party packages. No backend, no push updates: the activity changes only through `Activity.update` from the app.
- UI strings in Brazilian Portuguese; code and comments in English.
- Timer math stays pure (`TimerClock`, `TimerSnapshot.shouldRestore(at:)` take `now`). Remaining time on the activity uses `Text(timerInterval:countsDown:)`, never per-second updates.
- Tests: Swift Testing for pure logic only (snapshot restore rule, Codable round trip). No UI tests.
- `.xcodeproj` is generated: run `xcodegen generate` after adding files or changing `project.yml`; never edit targets in Xcode's UI.
- Build/test: `xcodebuild build|test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`.
- Commits: `type: description`, **no `Co-Authored-By:` line**.
- Widget bundle id: `com.k0w4.Rounds.Widgets`. Shared files (compiled into app and widget) live in `Rounds/Shared/` and must not reference app-only types.

## Decisions (controller rulings, 2026-11-30)

- **The M3-1 spike is folded into Task 3.** Tasks 1–2 are needed whatever the Watch result, so they are not throwaway; Task 3 ends with the on-device check on the iPhone and Watch. If the Watch button does nothing, Task 3 still ships the `.small` layout (tapping it opens the app) and the issue goes to the spec's Open questions. Cost if wrong: none earlier in the plan depends on the Watch.
- **The interval activity shows no block label.** A suspended app can't update the activity at each block change, and a stale "RÁPIDO" is worse than none. It shows "Intervalos" plus the total time remaining. Cost if wrong: the label can come back later with background audio or a different design. The spec's M3-5 line is updated in Task 4.
- **The session survives an app kill for 1 h after its end** (or after it was stopped), so a Lock Screen "+1" or reopening the app still finds it and the summary can be saved.

## File structure

```
project.yml                                    + RoundsWidgets target, NSSupportsLiveActivities, embed
Rounds/
  RoundsApp.swift                              sets RoundCounter.handler
  Timer/TimerClock.swift                       BlockKind / TimerBlock become Codable
  Timer/TimerSnapshot.swift                    NEW pure Codable snapshot + restore rule
  Timer/TimerStore.swift                       NEW app-level owner: start/clear/addRound/undo/extraReps/stop + persist + activity sync
  Timer/TimerSession.swift                     + snapshot / init(snapshot:)
  Timer/TimerScreen.swift                      mutations go through TimerStore
  Features/Today/TodayView.swift               cover bound to TimerStore.shared.session
  LiveActivity/LiveActivityController.swift    NEW start/update/end
  Shared/TimerActivityAttributes.swift         NEW (app + widget)
  Shared/AddRoundIntent.swift                  NEW AddRoundIntent + RoundCounter (app + widget)
RoundsWidgets/
  RoundsWidgetsBundle.swift                    NEW @main WidgetBundle
  TimerLiveActivity.swift                      NEW Lock Screen, Dynamic Island, Watch .small
RoundsTests/
  TimerSnapshotTests.swift                     NEW
```

Tracker mapping: Task 1 = M3-3 (store part) · Task 2 = M3-2 · Task 3 = M3-1 + M3-3 + M3-4 · Task 4 = M3-5 · Task 5 = M3 exit.

---

### Task 1: `TimerSnapshot` + app-level `TimerStore`

**Files:**
- Create: `Rounds/Timer/TimerSnapshot.swift`, `Rounds/Timer/TimerStore.swift`, `RoundsTests/TimerSnapshotTests.swift`
- Modify: `Rounds/Timer/TimerClock.swift`, `Rounds/Timer/TimerSession.swift`, `Rounds/Timer/TimerScreen.swift`, `Rounds/Features/Today/TodayView.swift`

**Interfaces:**
- Produces: `struct TimerSnapshot: Codable, Equatable, Sendable { kind, startDate, blocks, rounds, extraReps, stoppedAt; static let keepAfterEnd: TimeInterval = 3600; func shouldRestore(at now: Date) -> Bool }`
- Produces: `TimerSession.snapshot: TimerSnapshot`, `TimerSession.init(snapshot:)`, `TimerSession.setExtraReps(_:)`
- Produces: `@Observable @MainActor final class TimerStore { static let shared; private(set) var session: TimerSession?; func start(_:); func clear(); func addRound(); func undoRound(); func setExtraReps(_:); func stop(at:) }` — Task 2 adds the activity calls inside these methods.

- [ ] **Step 1: Write the failing test** — `RoundsTests/TimerSnapshotTests.swift`:

```swift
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
```

- [ ] **Step 2: Run to verify it fails** — `xcodegen generate && xcodebuild test … -only-testing:RoundsTests/TimerSnapshotTests -quiet` → compile error `cannot find 'TimerSnapshot'`.

- [ ] **Step 3: Implement**

In `Rounds/Timer/TimerClock.swift` change the two declarations to:

```swift
enum BlockKind: String, Codable, Sendable {
```
```swift
struct TimerBlock: Codable, Equatable, Sendable {
```

`Rounds/Timer/TimerSnapshot.swift`:

```swift
import Foundation

/// What a running timer needs to come back after the app is killed. Pure: no clock, no storage.
struct TimerSnapshot: Codable, Equatable, Sendable {
    /// How long a finished or stopped session stays restorable, so its summary can still be saved.
    static let keepAfterEnd: TimeInterval = 3600

    var kind: WorkoutKind
    var startDate: Date
    var blocks: [TimerBlock]
    var rounds: Int
    var extraReps: Int
    var stoppedAt: Date?

    func shouldRestore(at now: Date) -> Bool {
        let end = stoppedAt ?? TimerClock(startDate: startDate, blocks: blocks).endDate
        return now < end.addingTimeInterval(Self.keepAfterEnd)
    }
}
```

In `Rounds/Timer/TimerSession.swift`, fix the doc comment (`.cindy` or `.treadmillCore`), and add:

```swift
    convenience init(snapshot: TimerSnapshot) {
        self.init(kind: snapshot.kind, blocks: snapshot.blocks, startDate: snapshot.startDate)
        rounds = snapshot.rounds
        extraReps = snapshot.extraReps
        stoppedAt = snapshot.stoppedAt
    }

    var snapshot: TimerSnapshot {
        TimerSnapshot(kind: kind, startDate: clock.startDate, blocks: clock.blocks,
                      rounds: rounds, extraReps: extraReps, stoppedAt: stoppedAt)
    }

    func setExtraReps(_ value: Int) { extraReps = value }
```

and change `var extraReps = 0` to `private(set) var extraReps = 0` (all writes now go through `TimerStore`).

`Rounds/Timer/TimerStore.swift`:

```swift
import Foundation
import Observation

/// App-level owner of the running timer. Every change is persisted (survives an app kill)
/// and, from Task 2 on, mirrored to the Live Activity.
@Observable @MainActor
final class TimerStore {
    static let shared = TimerStore()
    private static let key = "runningTimer"

    private(set) var session: TimerSession?

    private init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let snapshot = try? JSONDecoder().decode(TimerSnapshot.self, from: data),
              snapshot.shouldRestore(at: .now) else {
            UserDefaults.standard.removeObject(forKey: Self.key)
            return
        }
        session = TimerSession(snapshot: snapshot)
    }

    func start(_ session: TimerSession) {
        self.session = session
        persist()
    }

    /// Timer screen closed (saved, discarded or cancelled during the countdown).
    func clear() {
        session = nil
        UserDefaults.standard.removeObject(forKey: Self.key)
    }

    func addRound() { session?.addRound(); persist() }
    func undoRound() { session?.undoRound(); persist() }
    func setExtraReps(_ value: Int) { session?.setExtraReps(value); persist() }
    func stop(at date: Date) { session?.stop(at: date); persist() }

    private func persist() {
        guard let session, let data = try? JSONEncoder().encode(session.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
```

In `Rounds/Timer/TimerScreen.swift`:
- add `private let store = TimerStore.shared`;
- `Button(action: session.addRound)` → `Button(action: store.addRound)`;
- `action: session.undoRound` → `action: store.undoRound`;
- `Stepper(value: $session.extraReps, in: 0...29)` → `Stepper(value: Binding(get: { session.extraReps }, set: store.setExtraReps), in: 0...29)`;
- in `stop()`, `session.stop(at: now)` → `store.stop(at: now)`.

In `Rounds/Features/Today/TodayView.swift`:
- remove `@State private var session: TimerSession?`;
- `session = makeSession()` → `TimerStore.shared.start(makeSession())`;
- replace `.fullScreenCover(item: $session) { TimerScreen(session: $0) }` with:

```swift
            .fullScreenCover(item: Binding(get: { TimerStore.shared.session },
                                           set: { if $0 == nil { TimerStore.shared.clear() } })) {
                TimerScreen(session: $0)
            }
```

(`TimerStore` is `@Observable`, so reading `.session` in body re-renders when it changes; a session restored at launch opens the cover by itself.)

- [ ] **Step 4: Run the full suite** — build + test → all pass (36 tests). Simulator check: start an AMRAP, add 2 rounds, kill the app from the app switcher, reopen → the timer screen is back with 2 rounds.

- [ ] **Step 5: Commit** — `git commit -m "feat: keep the running timer in an app-level store that survives relaunch"`

---

### Task 2: Widget extension + Live Activity layouts (M3-2)

**Files:**
- Modify: `project.yml`, `Rounds/Timer/TimerStore.swift`
- Create: `Rounds/Shared/TimerActivityAttributes.swift`, `Rounds/LiveActivity/LiveActivityController.swift`, `RoundsWidgets/RoundsWidgetsBundle.swift`, `RoundsWidgets/TimerLiveActivity.swift`

**Interfaces:**
- Consumes: `TimerStore`, `TimerSession.clock.workStartDate/endDate`, `WorkoutKind.isAMRAP` (Task 1, M2).
- Produces: `struct TimerActivityAttributes: ActivityAttributes { struct ContentState { rounds: Int; isStopped: Bool }; title; isAMRAP; workStart; endDate }`; `@MainActor enum LiveActivityController { start(_:), update(_:), end() }`; `TimerLiveActivity` with a placeholder slot for the "+1" button (Task 3).

- [ ] **Step 1: `project.yml`** — in `targets.Rounds.settings.base` add `INFOPLIST_KEY_NSSupportsLiveActivities: YES`; add to `targets.Rounds`:

```yaml
    dependencies:
      - target: RoundsWidgets
```

and a new target:

```yaml
  RoundsWidgets:
    type: app-extension
    platform: iOS
    sources: [RoundsWidgets, Rounds/Shared]
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.k0w4.Rounds.Widgets
        GENERATE_INFOPLIST_FILE: YES
        INFOPLIST_KEY_CFBundleDisplayName: Rounds
        SKIP_INSTALL: YES
    info:
      path: RoundsWidgets/Info.plist
      properties:
        NSExtension:
          NSExtensionPointIdentifier: com.apple.widgetkit-extension
```

Add `RoundsWidgets/Info.plist` to `.gitignore` only if XcodeGen regenerates it on every run; otherwise commit it.

- [ ] **Step 2: Shared attributes** — `Rounds/Shared/TimerActivityAttributes.swift`:

```swift
import ActivityKit
import Foundation

/// Compiled into the app and the widget extension: keep it free of app-only types.
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var rounds: Int
        var isStopped: Bool
    }

    /// "Cindy" or "Intervalos".
    let title: String
    let isAMRAP: Bool
    /// After the 3-2-1 countdown. No pause, so start and end never change.
    let workStart: Date
    let endDate: Date
}
```

- [ ] **Step 3: Controller** — `Rounds/LiveActivity/LiveActivityController.swift`:

```swift
import ActivityKit
import Foundation

/// Mirrors the running timer to its Live Activity. Finds activities via `Activity.activities`,
/// so it also works after the app was relaunched.
@MainActor
enum LiveActivityController {
    static func start(_ session: TimerSession) {
        end() // one timer at a time
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = TimerActivityAttributes(
            title: session.kind.isAMRAP ? session.kind.logTitle : "Intervalos",
            isAMRAP: session.kind.isAMRAP,
            workStart: session.clock.workStartDate,
            endDate: session.clock.endDate)
        _ = try? Activity.request(attributes: attributes, content: content(for: session), pushType: nil)
    }

    static func update(_ session: TimerSession) {
        let content = content(for: session)
        for activity in Activity<TimerActivityAttributes>.activities {
            Task { await activity.update(content) }
        }
    }

    static func end() {
        for activity in Activity<TimerActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private static func content(for session: TimerSession) -> ActivityContent<TimerActivityAttributes.ContentState> {
        ActivityContent(state: .init(rounds: session.rounds, isStopped: session.stoppedAt != nil),
                        staleDate: session.clock.endDate.addingTimeInterval(60))
    }
}
```

If Swift 6 rejects sending `activity` into the `Task`, make the smallest fix (e.g. `Task { @MainActor in … }` or a `nonisolated` helper) and note it in the report.

- [ ] **Step 4: Wire the store** — in `TimerStore`: `start` calls `LiveActivityController.start(session)` after `persist()`; `clear` calls `LiveActivityController.end()`; add a private `func changed() { persist(); if let session { LiveActivityController.update(session) } }` and make `addRound`, `undoRound`, `setExtraReps`, `stop(at:)` call `changed()` instead of `persist()`.

- [ ] **Step 5: Widget** — `RoundsWidgets/RoundsWidgetsBundle.swift`:

```swift
import SwiftUI
import WidgetKit

@main
struct RoundsWidgetsBundle: WidgetBundle {
    var body: some Widget { TimerLiveActivity() }
}
```

`RoundsWidgets/TimerLiveActivity.swift`:

```swift
import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            TimerActivityView(context: context)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.orange)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.title).font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.attributes.isAMRAP { Text("\(context.state.rounds) rounds").font(.headline) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    RemainingText(context: context).font(.largeTitle.bold().monospacedDigit())
                }
            } compactLeading: {
                RemainingText(context: context).monospacedDigit().frame(maxWidth: 56)
            } compactTrailing: {
                Text(context.attributes.isAMRAP ? "\(context.state.rounds)" : "⏱").foregroundStyle(.orange)
            } minimal: {
                Text(context.attributes.isAMRAP ? "\(context.state.rounds)" : "⏱").foregroundStyle(.orange)
            }
            .keylineTint(.orange)
        }
        .supplementalActivityFamilies([.small])
    }
}

struct TimerActivityView: View {
    let context: ActivityViewContext<TimerActivityAttributes>
    @Environment(\.activityFamily) private var family

    var body: some View {
        if family == .small {
            // Apple Watch Smart Stack / CarPlay.
            VStack(spacing: 4) {
                RemainingText(context: context).font(.title3.bold().monospacedDigit())
                if context.attributes.isAMRAP { Text("\(context.state.rounds) rounds") }
            }
        } else {
            HStack {
                VStack(alignment: .leading) {
                    Text(context.attributes.title).font(.headline)
                    RemainingText(context: context).font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                }
                Spacer()
                if context.attributes.isAMRAP {
                    Text("\(context.state.rounds)").font(.system(size: 44, weight: .black, design: .rounded))
                }
            }
            .foregroundStyle(.white)
            .padding()
        }
    }
}

struct RemainingText: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        if context.state.isStopped {
            Text("Parado")
        } else {
            Text(timerInterval: context.attributes.workStart...context.attributes.endDate, countsDown: true)
        }
    }
}
```

- [ ] **Step 6: Build, test, check** — `xcodegen generate`, build, full suite. Simulator: start an AMRAP, lock (⌘L) → Lock Screen shows "Cindy", countdown and rounds; add a round in the app → the activity shows it; close the timer → the activity disappears.

- [ ] **Step 7: Commit** — `git commit -m "feat: show the running timer as a Live Activity"`

---

### Task 3: "+1 round" from the Lock Screen and Watch (M3-1, M3-3, M3-4)

**Files:**
- Create: `Rounds/Shared/AddRoundIntent.swift`
- Modify: `Rounds/RoundsApp.swift`, `RoundsWidgets/TimerLiveActivity.swift`

- [ ] **Step 1: Intent + bridge** — `Rounds/Shared/AddRoundIntent.swift`:

```swift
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
```

- [ ] **Step 2: Wire it** — `Rounds/RoundsApp.swift`:

```swift
@main
struct RoundsApp: App {
    init() {
        RoundCounter.handler = { TimerStore.shared.addRound() }
    }
    // body unchanged
}
```

- [ ] **Step 3: Buttons** — in `TimerLiveActivity.swift` add:

```swift
struct AddRoundButton: View {
    var body: some View {
        Button(intent: AddRoundIntent()) {
            Label("+1 round", systemImage: "plus").font(.headline)
        }
        .tint(.orange)
    }
}
```

and show it when `context.attributes.isAMRAP && !context.state.isStopped`: in the Lock Screen `HStack` after the rounds number, in the Dynamic Island `.bottom` region (in an `HStack` with the time), and in the `.small` `VStack` under the rounds.

- [ ] **Step 4: Build, test, commit** — build + full suite; `git commit -m "feat: add a round from the Live Activity and Watch"`.

- [ ] **Step 5: On-device check (M3-1, Kowa)** — install from Xcode on the iPhone; start an AMRAP; lock the phone:
  1. Tap "+1 round" on the Lock Screen 3× → reopen the app → counter shows 3.
  2. On the Apple Watch, raise the wrist / turn the crown to the Smart Stack → the activity appears → tap "+1 round" → iPhone counter goes up.
  3. If step 2 does nothing: record it in the spec's Open questions ("Watch button does nothing on watchOS X.Y") and keep the `.small` layout. Tapping it still opens the iPhone app.

---

### Task 4: Interval Live Activity (M3-5)

Intervals already get an activity from Task 2 (`isAMRAP == false`: title "Intervalos", time left, no rounds, no button). This task only checks it and updates the spec.

- [ ] **Step 1:** Simulator: start intervals, lock → "Intervalos" with the total time left, "⏱" in the compact island, no button.
- [ ] **Step 2:** In the spec, change M3-5 to "Interval timer Live Activity (total time left, no block label — see M3 plan decisions)" and the Live Activity bullet "rounds (AMRAP) or block (intervals)" to "rounds (AMRAP only)".
- [ ] **Step 3:** `git commit -m "docs: record interval Live Activity without block label"`

---

### Task 5: M3 exit check (Kowa, on device)

- During a real Cindy: rounds go up from the Lock Screen and from the Watch, and the in-app counter matches (or Lock Screen only, with the Watch issue recorded).
- Kill the app mid-AMRAP from the app switcher, tap "+1" on the Lock Screen → reopen → the count is right.
- Build + full suite green.

## Tracker updates

Tracker: https://claude.ai/artifact/Kc2stJsYtZN9Yv2ygFujkH (collection `tasks`). After each task, `get` then `update {"status": "done"}` with `if_version`:

| Plan task | Tracker rows |
|---|---|
| Task 1 | M3-3 → `doing` |
| Task 2 | M3-2 |
| Task 3 | M3-3, M3-4; M3-1 after Kowa's Watch check |
| Task 4 | M3-5 |
