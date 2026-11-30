# Rounds — project rules

Personal iOS workout app. Spec: `docs/superpowers/specs/2026-11-30-rounds-design.md`. Plan content: `docs/training-plan.md`.

## Stack
- SwiftUI + SwiftData + Swift Charts + ActivityKit, iOS 26 minimum, iPhone only. No backend, no login, no third-party packages.
- Installed on Kowa's iPhone straight from Xcode (no TestFlight / App Store).

## Content and language
- UI strings in Brazilian Portuguese only (no String Catalog translations). Code, comments, commits in English.
- `docs/training-plan.md` is the source of truth for workouts; `TrainingPlan.swift` must match it. If they diverge, ask which one is right.
- Never commit personal data (weight, waist, height, diet, health info). The repo is public; measurements live only in SwiftData on the device.

## Code
- Date → workout logic and timer math are pure functions (no `Date.now`, no SwiftData inside); pass the date/clock in.
- Timers derive remaining time from a start `Date`, never by counting ticks.
- Tests: Swift Testing for pure logic only (plan calendar, timer math). No UI tests.
- Before saying a task is done: build the app scheme and run the unit tests.

## Progress tracker
- Milestone/task status lives in the "Rounds Tracker" artifact (URL in the spec, "Tracking" section). When a task is finished, update its row there via `ArtifactData`.
