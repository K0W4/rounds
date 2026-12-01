# Rounds — Design Spec

**Date:** 2026-11-30 · **Status:** approved in brainstorm, awaiting final review

## Summary
Rounds is a personal iPhone app that runs Kowa's 10-week bodyweight plan (01/12/2026 → 07/02/2027, `docs/training-plan.md`). It shows today's workout, runs the AMRAP and treadmill interval timers (with a Live Activity mirrored to Apple Watch), saves every session, and charts Cindy rounds plus weekly weight/waist.

## Goals
- Open the app and know exactly what to do today, including warm-up.
- Run a Cindy AMRAP or an interval session hands-free, counting rounds from the phone, Lock Screen or the Watch.
- See progress: Cindy rounds over time (every Cindy is 20 min, so all sessions compare) and weight/waist trend against the plan's 0.3–0.7 kg/week target.

## Non-goals (MVP)
- App Store / TestFlight distribution (installed from Xcode only).
- Reading weight from Health, EventKit/Calendar reading, home-screen widgets. (Native watchOS app and saving workouts to Health came in M6.)
- Editing the plan inside the app, multiple plans, accounts, sync, backend.
- English localization.
- UI tests.

## Decisions (from brainstorm)
| Topic | Decision |
|---|---|
| Location | `~/Developer/playground/Rounds`, public GitHub repo |
| Distribution | Xcode direct install |
| Platform | iOS 27+, iPhone only (raised from 26 on 2026-11-30) |
| Plan source | Hardcoded in `TrainingPlan.swift`, mirrors `docs/training-plan.md` |
| After 07/02/2027 | Keep repeating Phase 3 weekly schedule |
| Cindy duration | Always 20 min in every phase (changed 2026-11-30); no separate test kind. Sat 06/02 is a Cindy instead of the optional day |
| Language | pt-BR UI only |
| Timer in background | Screen kept awake + local notification at end + Live Activity |
| Saving | Summary sheet prefilled at timer end; manual entry also available |
| AMRAP cues | 3-2-1 countdown at start, sound + haptic at end; sounds play with the silent switch on (`.playback`, mixed with music) |
| Pause | No pause in the MVP; "Parar" asks for confirmation and opens the summary |
| Navigation | 3 tabs: Hoje, Histórico, Peso |
| Weight reminder | Weekly repeating local notification |
| Weight insight | Weekly delta vs 0.3–0.7 kg target band |
| Live Activity | Lock Screen + Dynamic Island + Apple Watch Smart Stack, with "+1 round" button |
| Tests | Swift Testing, pure logic only |

## Product

### Hoje
- Header: date, phase name (Base / Construção / Cindy de verdade), week number (1–10, "pós-plano" after week 10).
- Workout card by kind:
  - **Cindy** — AMRAP 20 min and the phase's movement variations. Button "Começar AMRAP".
  - **Esteira + core** — warm walk, interval blocks (8×30/90, 10×40/80, 10×60/60; Phase 3 also lists the 25-min incline walk alternative), core list. Button "Começar intervalos".
  - **Opcional (sáb)** — choose "Cindy livre" (AMRAP with phase duration) or "Caminhada 30–40 min" (log only).
  - **Descanso (dom)** — rest message, light walk suggestion.
- Warm-up checklist (5 items) shown on every training day.
- "Registrar manualmente" entry point for sessions done without the timer.

### AMRAP timer (full screen)
- 3-2-1 countdown, then remaining time (mm:ss) counting down.
- Big "+1 round" button (whole lower half), small undo, extra reps stepper.
- End: sound + haptic, local notification if app is backgrounded, summary sheet prefilled (kind, duration, rounds, extra reps) → Salvar / Descartar.
- Screen stays on while running. Stopping early asks for confirmation inside the UI.

### Interval timer (full screen)
- Phase-defined blocks: optional 5-min warm walk, then N × (fast / walk).
- Shows current block (RÁPIDO / CAMINHANDO), block remaining, round x/N, total remaining.
- Haptic + sound at each transition; same end flow as AMRAP (summary logs kind + completed intervals).

### Live Activity
- Starts with any timer; ends with it.
- Lock Screen / expanded Dynamic Island: kind, remaining time (`Text(timerInterval:)`, no push updates needed), rounds and "+1 round" button (AMRAP only).
- Compact/minimal Dynamic Island: remaining time + rounds.
- Apple Watch Smart Stack via `.supplementalActivityFamilies([.small])`, with the same "+1 round" button.

### Histórico
- List of sessions grouped by week (date, kind, rounds + extra reps / intervals).
- Swift Charts: Cindy rounds per session (rounds only, extra reps were dropped); phase bands in the background.
- Swipe to delete / tap to edit.

### Peso
- Add entry: date (default today), weight (kg, 1 decimal), waist (cm, 1 decimal, optional).
- Chart: weight line; waist in a second chart below.
- Weekly delta card: latest vs previous entry ~7 days earlier, colored inside/outside the 0.3–0.7 kg loss band.
- Settings row: weekly reminder day + time (default Saturday 08:00), toggle on/off (off until turned on, so no permission prompt on first open).

## Technical architecture

### Targets
- `Rounds` (iOS app).
- `RoundsWidgets` (Widget Extension, Live Activity only).
- `RoundsTests` (Swift Testing).
- Shared source folder compiled into both app and widget: `TimerActivityAttributes.swift`, `AddRoundIntent.swift`.

### Modules (folders, single app target)
```
Rounds/
  Plan/        TrainingPlan.swift (static data), PlanCalendar.swift (pure date → DayWorkout)
  Timer/       TimerClock.swift (pure math, both timers), TimerSession.swift (@Observable), TimerScreen.swift, CuePlayer.swift
  LiveActivity/ LiveActivityController.swift (ActivityKit start/update/end)
  Shared/      TimerActivityAttributes.swift, AddRoundIntent.swift
  Data/        WorkoutLog.swift, BodyMeasurement.swift (SwiftData @Model)
  Features/    Today/, History/, Weight/
  Notifications/ NotificationScheduler.swift (timer end + weekly weigh-in)
```

### Plan logic
- `enum Phase { base, build, cindy }` with date ranges; `enum WorkoutKind { cindy, treadmillCore, optional, rest }`.
- `func workout(on date: Date, calendar: Calendar) -> DayWorkout` — pure; uses weekday + phase lookup; Sat 06/02/2027 overrides to Cindy; dates after 07/02/2027 map to Phase 3; dates before 01/12/2026 return a "plano começa em 01/12" state.
- `DayWorkout` carries phase, week number, kind, AMRAP minutes or interval spec, movement/core text.

### Timers
- State: `startDate` + block list (AMRAP = one block), no pause; remaining = `total − (now − workStart)`, computed on each `TimelineView` tick. No tick counting → no drift.
- Interval timer derives the current block from elapsed time and the block list (pure function, tested).
- `UIApplication.shared.isIdleTimerDisabled = true` while running.
- On start: schedule a `UNTimeIntervalNotificationTrigger` for the end; cancel it if stopped early.

### Live Activity + "+1 round"
- `TimerActivityAttributes` (static: kind, total duration) + `ContentState` (endDate, rounds, extraReps, block label).
- `AddRoundIntent: LiveActivityIntent` runs in the app process; increments the shared timer model and calls `activity.update`.
- Watch: `.supplementalActivityFamilies([.small])`. **Risk:** a 2024 developer forum report says App Intent buttons in Live Activities did nothing on watchOS 11 (Apple acknowledged a bug). M3 starts with a spike on Kowa's Watch; fallback is tapping the Smart Stack item to open the iPhone app, and a native watchOS app goes to "Later ideas".

### Data (SwiftData)
- `WorkoutLog`: `date`, `kind` (raw string), `durationSeconds`, `rounds?`, `extraReps?`, `intervalsCompleted?`, `notes?`. Legacy `test` rows read as `cindy`. Saturday "Cindy livre" logs as `cindy`; the Saturday walk logs as `optional` with its duration.
- `BodyMeasurement`: `date`, `weightKg`, `waistCm?`.
- Single `ModelContainer` in the app; widget extension does not touch SwiftData.

### Testing
- `PlanCalendarTests`: 01/12/2026 → treadmillCore Phase 1 week 1; 02/12 → cindy 20 min; 05/12 → optional; 06/12 → rest; 21/12 → cindy 20 min Phase 2 week 4; 18/01/2027 → cindy 20 min Phase 3; 06/02 → cindy 20 min; 10/02/2027 → Phase 3 repeat; 30/11/2026 → before-plan state.
- `TimerMathTests`: remaining time at given instants, interval block at boundaries (0 s, exactly at transition, end), weekly weight delta classification.

## Milestones

### M1 — Plano + Hoje
- [ ] M1-1 Create Xcode project (iOS 26, iPhone, SwiftData template off), folder structure, test target
- [ ] M1-2 `TrainingPlan.swift` + `PlanCalendar` pure logic
- [ ] M1-3 `PlanCalendarTests` (cases listed above)
- [ ] M1-4 Hoje tab with all workout kinds + warm-up checklist
- [ ] M1-5 TabView shell (Hoje, Histórico placeholder, Peso placeholder)
- [ ] M1-6 Install on iPhone

**Exit:** tests pass; the app runs on the iPhone showing today's workout; Xcode previews of Hoje for 01/12, 02/12 and 21/12 (date injected) show Esteira+core F1, Teste 20 min and Cindy 16 min.

### M2 — Timers + salvar
- [ ] M2-1 `AMRAPTimer` model + `TimerMathTests`
- [ ] M2-2 AMRAP screen (3-2-1, +1 round, undo, extra reps, end sound/haptic)
- [ ] M2-3 `IntervalTimer` model + block tests
- [ ] M2-4 Interval screen with transition cues
- [ ] M2-5 Screen awake + end-of-timer local notification
- [ ] M2-6 SwiftData `WorkoutLog` + summary sheet + manual entry

**Exit:** a full Cindy done on the iPhone with the timer is saved and visible (temporary list is fine); backgrounding the app still notifies at the end.

### M3 — Live Activity + Apple Watch
- [ ] M3-1 Spike: minimal Live Activity with a `LiveActivityIntent` button, verified on Kowa's iPhone **and** Apple Watch Smart Stack
- [ ] M3-2 Widget extension + `TimerActivityAttributes` + Lock Screen / Dynamic Island layouts
- [ ] M3-3 `AddRoundIntent` wired to the running timer
- [ ] M3-4 Smart Stack `.small` layout with "+1 round"
- [ ] M3-5 Interval timer Live Activity (total time left, no block label: a suspended app can't update it at each block change)

**Exit:** during an AMRAP, rounds go up from the Lock Screen and from the Watch, and the in-app counter matches. If the Watch button doesn't work (M3-1), the exit is the Lock Screen only and the Watch issue is recorded in Open questions.

### M4 — Histórico + Peso
- [ ] M4-1 History list (grouped by week, edit/delete)
- [ ] M4-2 Cindy rounds chart with phase bands
- [ ] M4-3 `BodyMeasurement` + add entry form
- [ ] M4-4 Weight + waist charts and weekly delta card
- [ ] M4-5 Weekly weigh-in notification with day/time setting

**Exit:** the chart shows Kowa's real logged Cindy sessions (including the first one on 02/12) and at least one real weight entry with its delta card.

### M5 — Polimento visual (HIG)
- [ ] M5-1 Timer floating buttons (Parar / Ver resumo) with Liquid Glass (`.buttonStyle(.glass)`)
- [ ] M5-2 Progress ring around the timer's time (Clock app style)
- [ ] M5-3 Hoje card on a system fill (`.fill.tertiary`), orange only on title and buttons

**Exit:** timer with progress ring and glass buttons; Hoje card on a system background; app checked with Reduce Motion and a large text size.

### M6 — App nativo no Apple Watch
- [ ] M6-1 watchOS app target (XcodeGen) embedded in the iPhone app
- [ ] M6-2 WatchConnectivity sync: running timer state iPhone ↔ Watch (start, rounds, stop)
- [ ] M6-3 Watch timer screen: time left, rounds, big "+ Round" and "Desfazer"
- [ ] M6-4 Double tap (`.handGestureShortcut(.primaryAction)`) adds a round; screen stays on during the workout
- [ ] M6-5 On-device check during a real Cindy

**Decisions (Kowa, 30/11):**
- The iPhone stays the source of truth (`TimerStore.shared`); the Watch sends `addRound`/`undoRound` over WatchConnectivity and shows the state the iPhone pushes back.
- Only the iPhone starts a timer; starting it opens the Watch app (`HKHealthStore.startWatchApp`). The Watch can't stop the workout.
- Screen on = an `HKWorkoutSession` on the Watch. The workout is saved to Health only when the iPhone summary is saved (discard = discard). Cindy → Functional Strength Training (rounds in metadata), treadmill intervals → indoor running.
- Intervals on the Watch: block label, block time left, "Round x/y" (no round buttons). Wrist haptics at countdown, block changes, end and each round change.
- Plan: `docs/superpowers/plans/2026-11-30-m6-watch-app.md`.

**Exit:** during a Cindy, the Watch app stays open, "+ Round" (tap or double tap) and "Desfazer" update the iPhone counter, and both show the same rounds.

## Tracking
Milestone and task status is mirrored in the **Rounds Tracker** artifact: https://claude.ai/artifact/Kc2stJsYtZN9Yv2ygFujkH (private; data in collections `milestones` and `tasks`, doc id = task code, `status` ∈ `todo` | `doing` | `done`). Task IDs (M1-1 …) match this spec.

## Timeline note
The plan starts 01/12/2026 and the first Cindy is 02/12; M2 landed on 30/11, so it can be done with the timer.

## Later ideas (out of MVP)
- Start a timer from the Watch (M6 only mirrors timers started on the iPhone).
- HealthKit: read weight from Health (saving workouts landed in M6).
- EventKit: read the "Treino" calendar instead of the hardcoded schedule.
- Home-screen widget with today's workout.

## Open questions
| Question | Resolved in |
|---|---|
| Does the `LiveActivityIntent` button work in the Watch Smart Stack on Kowa's current watchOS? | M3-1 |
| Rounds chart score: is `rounds + extraReps/30` readable, or show rounds and reps separately? | **Resolved (M4):** rounds only (extra reps were dropped) |
| Do Saturday "Caminhada" sessions need a duration field, or just "done"? | **Resolved (M2):** duration in minutes, default 30 |
| Does the Watch app open by itself (`startWatchApp`) and stay on screen during a full Cindy? | M6-5 |
