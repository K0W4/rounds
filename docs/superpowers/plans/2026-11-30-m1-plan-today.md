# M1 — Plano + Hoje Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An iPhone app whose "Hoje" tab shows the correct workout of the 10-week plan for any date, backed by tested pure date logic.

**Architecture:** XcodeGen generates the Xcode project from `project.yml` (the `.xcodeproj` is not committed). The plan is static Swift data (`TrainingPlan`) plus one pure function (`PlanCalendar.workout(on:)`) that maps a date to a `DayWorkout`. SwiftUI views only render a `DayWorkout`; the date is injected so previews can show any day.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing, XcodeGen, Xcode 27 (iOS 26 deployment target).

**Spec:** `docs/superpowers/specs/2026-11-30-rounds-design.md` (milestone M1). Plan content: `docs/training-plan.md`.

## Global Constraints

- iOS 26.0 minimum, iPhone only (`TARGETED_DEVICE_FAMILY = 1`), portrait.
- No third-party packages in the app. XcodeGen is build tooling only.
- UI strings in Brazilian Portuguese; code, comments and commits in English.
- Never commit personal data (weight, waist, height, diet).
- Date → workout logic is pure: no `Date.now`, no SwiftData inside; the date is passed in.
- Tests: Swift Testing, pure logic only, no UI tests.
- Before saying a task is done: build the app scheme and run the unit tests.
- Commits: `type: description`, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Signing: team `2U54MVQ5ZR`, bundle id `com.k0w4.Rounds`.
- Tracker: after each task, mark its tracker rows `done` (see "Tracker updates" at the end).

## Plan calendar facts (verified)

- 01/12/2026 is a **Tuesday**. Plan weeks run Monday–Sunday; week 1 is the partial week of Monday 30/11/2026 (training starts 01/12).
- Week 1–3 → Phase 1 (01/12–20/12), weeks 4–7 → Phase 2 (21/12–17/01), weeks 8–10 → Phase 3 (18/01–07/02). Week ≥ 11 → post-plan, repeats Phase 3.
- Weekday rule: Mon/Wed/Fri Cindy · Tue/Thu Esteira + core · Sat Opcional · Sun Descanso.
- Test days override the weekday: Wed 02/12/2026 (Teste inicial), Sat 06/02/2027 (Teste final), both Cindy 20 min.
- Time zone: `America/Sao_Paulo` (no DST since 2019).

## File structure

```
project.yml                              XcodeGen spec (app + test targets, scheme)
Rounds/
  RoundsApp.swift                        @main, shows RootView
  RootView.swift                         TabView: Hoje, Histórico (placeholder), Peso (placeholder)
  Plan/
    TrainingPlan.swift                   static plan data: calendar, dates, phases, content, warm-up
    PlanCalendar.swift                   DayWorkout + pure workout(on:) lookup
  Features/Today/
    TodayView.swift                      header, workout card host, warm-up checklist, previews
    WorkoutCard.swift                    one card per WorkoutKind
RoundsTests/
  PlanCalendarTests.swift                date → workout cases from the spec
```

Tracker mapping: Task 1 = M1-1 + M1-5 · Task 2 = M1-2 + M1-3 · Task 3 = M1-4 · Task 4 = M1-6.

---

### Task 1: Project scaffold + tab shell (M1-1, M1-5)

**Files:**
- Create: `project.yml`, `Rounds/RoundsApp.swift`, `Rounds/RootView.swift`
- Modify: `.gitignore`, `CLAUDE.md`

**Interfaces:**
- Produces: `RootView` (a `TabView` with tabs "Hoje", "Histórico", "Peso"); Task 3 replaces the "Hoje" placeholder.

- [ ] **Step 1: Write `project.yml`**

```yaml
name: Rounds
options:
  bundleIdPrefix: com.k0w4
  developmentLanguage: pt-BR
  deploymentTarget:
    iOS: "26.0"
  createIntermediateGroups: true
settings:
  base:
    DEVELOPMENT_TEAM: 2U54MVQ5ZR
    CODE_SIGN_STYLE: Automatic
    SWIFT_VERSION: "6.0"
    TARGETED_DEVICE_FAMILY: "1"
    MARKETING_VERSION: 0.1.0
    CURRENT_PROJECT_VERSION: 1
targets:
  Rounds:
    type: application
    platform: iOS
    sources: [Rounds]
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.k0w4.Rounds
        GENERATE_INFOPLIST_FILE: YES
        INFOPLIST_KEY_CFBundleDisplayName: Rounds
        INFOPLIST_KEY_UILaunchScreen_Generation: YES
        INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait
schemes:
  Rounds:
    build:
      targets:
        Rounds: all
```

- [ ] **Step 2: Ignore the generated project** — append to `.gitignore`:

```gitignore

# XcodeGen output (regenerate with `xcodegen generate`)
*.xcodeproj
```

- [ ] **Step 3: Write `Rounds/RoundsApp.swift`**

```swift
import SwiftUI

@main
struct RoundsApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
```

- [ ] **Step 4: Write `Rounds/RootView.swift`**

```swift
import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Hoje", systemImage: "figure.strengthtraining.functional") {
                ContentUnavailableView("Em breve", systemImage: "calendar")
            }
            Tab("Histórico", systemImage: "chart.line.uptrend.xyaxis") {
                ContentUnavailableView("Em breve", systemImage: "chart.line.uptrend.xyaxis",
                                       description: Text("O histórico chega no M4."))
            }
            Tab("Peso", systemImage: "scalemass") {
                ContentUnavailableView("Em breve", systemImage: "scalemass",
                                       description: Text("O registro de peso chega no M4."))
            }
        }
        .tint(.orange)
    }
}

#Preview {
    RootView()
}
```

- [ ] **Step 5: Generate and build**

Run:
```bash
xcodegen generate && xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet
```
Expected: `Created project at …/Rounds.xcodeproj`, then the build ends with no errors.

- [ ] **Step 6: Add build commands to `CLAUDE.md`** — insert this section after "## Stack":

```markdown
## Build
- The Xcode project is generated by XcodeGen from `project.yml` and is not committed. Run `xcodegen generate` after cloning or after changing `project.yml`; add new targets/settings in `project.yml`, never in Xcode's UI.
- Build: `xcodebuild build -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
- Test: `xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet`
```

- [ ] **Step 7: Commit**

```bash
git add project.yml .gitignore CLAUDE.md Rounds/
git commit -m "chore: scaffold XcodeGen project with tab shell

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Training plan data + `PlanCalendar` (M1-2, M1-3)

**Files:**
- Modify: `project.yml` (add test target + scheme test action)
- Create: `Rounds/Plan/TrainingPlan.swift`, `Rounds/Plan/PlanCalendar.swift`
- Test: `RoundsTests/PlanCalendarTests.swift`

**Interfaces:**
- Produces (used by Task 3 and later milestones):
  - `enum Phase: Int { case base = 1, build, cindy }` with `var title: String`
  - `enum WorkoutKind: String, Codable { case cindy, treadmillCore, optional, rest, test }`
  - `struct IntervalSpec: Equatable { warmupWalkMinutes, rounds, fastSeconds, walkSeconds: Int }`
  - `struct PhaseContent: Equatable { amrapMinutes: Int; cindyMovements: [String]; intervals: IntervalSpec; intervalAlternative: String?; core: [String] }`
  - `enum TrainingPlan` with `calendar: Calendar`, `date(_:_:_:) -> Date`, `startDate`, `totalWeeks`, `testAMRAPMinutes`, `initialTestDate`, `finalTestDate`, `warmUp: [String]`, `phase(forWeek:) -> Phase`, `content(for: Phase) -> PhaseContent`
  - `struct DayWorkout: Equatable { day: Date; week: Int; phase: Phase; kind: WorkoutKind; content: PhaseContent; isPostPlan: Bool; amrapMinutes: Int?; testTitle: String? }`
  - `enum PlanCalendar { static func workout(on: Date, calendar: Calendar = TrainingPlan.calendar) -> DayWorkout? }` — `nil` before 01/12/2026.

- [ ] **Step 1: Add the test target to `project.yml`** — add under `targets:` (after `Rounds`), and add the `test:` block to the `Rounds` scheme:

```yaml
  RoundsTests:
    type: bundle.unit-test
    platform: iOS
    sources: [RoundsTests]
    dependencies:
      - target: Rounds
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
```

```yaml
schemes:
  Rounds:
    build:
      targets:
        Rounds: all
    test:
      targets:
        - RoundsTests
```

- [ ] **Step 2: Write the failing tests** — `RoundsTests/PlanCalendarTests.swift`:

```swift
import Foundation
import Testing
@testable import Rounds

struct PlanCalendarTests {
    private func workout(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10, minute: Int = 0) -> DayWorkout? {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return PlanCalendar.workout(on: TrainingPlan.calendar.date(from: components)!)
    }

    @Test func dayBeforePlanHasNoWorkout() {
        #expect(workout(2026, 11, 30) == nil)
    }

    @Test func firstDayIsTreadmillInPhase1Week1() throws {
        let w = try #require(workout(2026, 12, 1))
        #expect(w.kind == .treadmillCore)
        #expect(w.phase == .base)
        #expect(w.week == 1)
        #expect(w.amrapMinutes == nil)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 5, rounds: 8, fastSeconds: 30, walkSeconds: 90))
    }

    @Test func lateNightStaysOnTheSameDay() throws {
        let w = try #require(workout(2026, 12, 1, hour: 23, minute: 59))
        #expect(w.kind == .treadmillCore)
    }

    @Test func initialTestOverridesWednesdayCindy() throws {
        let w = try #require(workout(2026, 12, 2))
        #expect(w.kind == .test)
        #expect(w.amrapMinutes == 20)
        #expect(w.testTitle == "Teste inicial")
    }

    @Test func saturdayIsOptionalWithPhaseAMRAP() throws {
        let w = try #require(workout(2026, 12, 5))
        #expect(w.kind == .optional)
        #expect(w.amrapMinutes == 12)
    }

    @Test func sundayIsRest() throws {
        let w = try #require(workout(2026, 12, 6))
        #expect(w.kind == .rest)
        #expect(w.amrapMinutes == nil)
        #expect(w.testTitle == nil)
    }

    @Test func lastDayOfPhase1IsWeek3() throws {
        let w = try #require(workout(2026, 12, 20))
        #expect(w.phase == .base)
        #expect(w.week == 3)
    }

    @Test func phase2StartsMonday21December() throws {
        let w = try #require(workout(2026, 12, 21))
        #expect(w.kind == .cindy)
        #expect(w.phase == .build)
        #expect(w.week == 4)
        #expect(w.amrapMinutes == 16)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 5, rounds: 10, fastSeconds: 40, walkSeconds: 80))
    }

    @Test func phase3StartsMonday18January() throws {
        let w = try #require(workout(2027, 1, 18))
        #expect(w.kind == .cindy)
        #expect(w.phase == .cindy)
        #expect(w.week == 8)
        #expect(w.amrapMinutes == 20)
        #expect(w.content.intervals == IntervalSpec(warmupWalkMinutes: 0, rounds: 10, fastSeconds: 60, walkSeconds: 60))
    }

    @Test func finalTestIsSaturdayOfWeek10() throws {
        let w = try #require(workout(2027, 2, 6))
        #expect(w.kind == .test)
        #expect(w.week == 10)
        #expect(w.testTitle == "Teste final")
        #expect(!w.isPostPlan)
    }

    @Test func afterThePlanRepeatsPhase3() throws {
        let w = try #require(workout(2027, 2, 10))
        #expect(w.kind == .cindy)
        #expect(w.phase == .cindy)
        #expect(w.week == 11)
        #expect(w.isPostPlan)
    }
}
```

- [ ] **Step 3: Run tests to verify they fail**

Run:
```bash
xcodegen generate && xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet
```
Expected: compile FAIL — `cannot find 'PlanCalendar' in scope` (and `TrainingPlan`, `DayWorkout`, `IntervalSpec`).

- [ ] **Step 4: Write `Rounds/Plan/TrainingPlan.swift`** (content mirrors `docs/training-plan.md`)

```swift
import Foundation

enum Phase: Int, CaseIterable, Sendable {
    case base = 1, build, cindy

    var title: String {
        switch self {
        case .base: "Base"
        case .build: "Construção"
        case .cindy: "Cindy de verdade"
        }
    }
}

enum WorkoutKind: String, Codable, Sendable {
    case cindy, treadmillCore, optional, rest, test
}

struct IntervalSpec: Equatable, Sendable {
    let warmupWalkMinutes: Int
    let rounds: Int
    let fastSeconds: Int
    let walkSeconds: Int
}

struct PhaseContent: Equatable, Sendable {
    let amrapMinutes: Int
    let cindyMovements: [String]
    let intervals: IntervalSpec
    let intervalAlternative: String?
    let core: [String]
}

/// Static content of the 10-week plan. Source of truth: docs/training-plan.md.
enum TrainingPlan {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        calendar.locale = Locale(identifier: "pt_BR")
        calendar.firstWeekday = 2 // Monday
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    static let startDate = date(2026, 12, 1)
    /// Monday of plan week 1 (the plan starts on a Tuesday).
    static let firstWeekMonday = date(2026, 11, 30)
    static let totalWeeks = 10
    static let testAMRAPMinutes = 20
    static let initialTestDate = date(2026, 12, 2)
    static let finalTestDate = date(2027, 2, 6)

    static let warmUp = [
        "1 min de polichinelo",
        "10 rotações de braço",
        "10 agachamentos lentos",
        "10 flexões inclinadas",
        "30 s de prancha",
    ]

    static func phase(forWeek week: Int) -> Phase {
        switch week {
        case ...3: .base
        case 4...7: .build
        default: .cindy
        }
    }

    static func content(for phase: Phase) -> PhaseContent {
        switch phase {
        case .base:
            PhaseContent(
                amrapMinutes: 12,
                cindyMovements: [
                    "5 remadas invertidas embaixo de mesa firme (ou barra: 5 negativas de 3 s)",
                    "10 flexões inclinadas (mãos no sofá/cadeira)",
                    "15 agachamentos",
                ],
                intervals: IntervalSpec(warmupWalkMinutes: 5, rounds: 8, fastSeconds: 30, walkSeconds: 90),
                intervalAlternative: nil,
                core: ["Prancha 3×30 s", "Abdominal 3×12", "Dead bug 3×10"]
            )
        case .build:
            PhaseContent(
                amrapMinutes: 16,
                cindyMovements: [
                    "5 remadas invertidas com pés mais à frente (ou barra: puxada com pulo + descida lenta)",
                    "10 flexões no chão (no joelho quando cansar)",
                    "15 agachamentos",
                ],
                intervals: IntervalSpec(warmupWalkMinutes: 5, rounds: 10, fastSeconds: 40, walkSeconds: 80),
                intervalAlternative: nil,
                core: ["Prancha 3×40 s", "Abdominal 3×15", "Elevação de pernas 3×10"]
            )
        case .cindy:
            PhaseContent(
                amrapMinutes: 20,
                cindyMovements: [
                    "5 barras",
                    "10 flexões",
                    "15 agachamentos",
                ],
                intervals: IntervalSpec(warmupWalkMinutes: 0, rounds: 10, fastSeconds: 60, walkSeconds: 60),
                intervalAlternative: "ou 25 min de caminhada inclinada (8–12%)",
                core: ["Prancha 3×45 s", "Abdominal 3×15", "Elevação de pernas 3×12"]
            )
        }
    }
}
```

- [ ] **Step 5: Write `Rounds/Plan/PlanCalendar.swift`**

```swift
import Foundation

struct DayWorkout: Equatable, Sendable {
    let day: Date
    /// 1...10 during the plan; 11+ after it ends.
    let week: Int
    let phase: Phase
    let kind: WorkoutKind

    var content: PhaseContent { TrainingPlan.content(for: phase) }
    var isPostPlan: Bool { week > TrainingPlan.totalWeeks }

    var amrapMinutes: Int? {
        switch kind {
        case .cindy, .optional: content.amrapMinutes
        case .test: TrainingPlan.testAMRAPMinutes
        case .treadmillCore, .rest: nil
        }
    }

    var testTitle: String? {
        guard kind == .test else { return nil }
        return day == TrainingPlan.initialTestDate ? "Teste inicial" : "Teste final"
    }
}

enum PlanCalendar {
    /// The plan's workout for `date`, or `nil` before the plan starts. Pure: no clock, no storage.
    static func workout(on date: Date, calendar: Calendar = TrainingPlan.calendar) -> DayWorkout? {
        let day = calendar.startOfDay(for: date)
        guard day >= TrainingPlan.startDate else { return nil }
        let daysSinceFirstMonday = calendar.dateComponents([.day], from: TrainingPlan.firstWeekMonday, to: day).day!
        let week = daysSinceFirstMonday / 7 + 1
        return DayWorkout(day: day, week: week, phase: TrainingPlan.phase(forWeek: week), kind: kind(for: day, calendar: calendar))
    }

    private static func kind(for day: Date, calendar: Calendar) -> WorkoutKind {
        if day == TrainingPlan.initialTestDate || day == TrainingPlan.finalTestDate { return .test }
        switch calendar.component(.weekday, from: day) { // 1 = Sunday ... 7 = Saturday
        case 2, 4, 6: return .cindy
        case 3, 5: return .treadmillCore
        case 7: return .optional
        default: return .rest
        }
    }
}
```

- [ ] **Step 6: Run tests to verify they pass**

Run:
```bash
xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet
```
Expected: `** TEST SUCCEEDED **`, 11 tests passed.

- [ ] **Step 7: Commit**

```bash
git add project.yml Rounds/Plan RoundsTests
git commit -m "feat: add training plan data and date-to-workout lookup

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Hoje tab (M1-4)

**Files:**
- Create: `Rounds/Features/Today/TodayView.swift`, `Rounds/Features/Today/WorkoutCard.swift`
- Modify: `Rounds/RootView.swift` (Hoje tab)

**Interfaces:**
- Consumes: `PlanCalendar.workout(on:)`, `DayWorkout`, `TrainingPlan.warmUp`, `TrainingPlan.content(for:)`, `TrainingPlan.date(_:_:_:)`.
- Produces: `TodayView(date: Date)`; `WorkoutCard(workout: DayWorkout)`. M2 adds the "Começar" buttons to `WorkoutCard`.

- [ ] **Step 1: Write `Rounds/Features/Today/WorkoutCard.swift`**

```swift
import SwiftUI

struct WorkoutCard: View {
    let workout: DayWorkout

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
            if let subtitle {
                Text(subtitle)
                    .foregroundStyle(.secondary)
            }
            ForEach(lines, id: \.self) { line in
                Label(line, systemImage: "circle.fill")
                    .labelStyle(BulletLabelStyle())
            }
            if workout.kind == .treadmillCore {
                Text("Core 8 min")
                    .font(.headline)
                    .padding(.top, 4)
                ForEach(workout.content.core, id: \.self) { line in
                    Label(line, systemImage: "circle.fill")
                        .labelStyle(BulletLabelStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 16))
    }

    private var title: String {
        switch workout.kind {
        case .cindy: "Cindy · AMRAP \(workout.content.amrapMinutes) min"
        case .test: "\(workout.testTitle ?? "Teste") · Cindy \(TrainingPlan.testAMRAPMinutes) min"
        case .treadmillCore: "Esteira + core"
        case .optional: "Opcional"
        case .rest: "Descanso"
        }
    }

    private var subtitle: String? {
        switch workout.kind {
        case .test: "Anote rounds completos + reps extras. Adapte só o que ainda não sair inteiro."
        case .optional: "Cindy livre (AMRAP \(workout.content.amrapMinutes) min) ou caminhada de 30–40 min."
        case .rest: "Caminhada leve se quiser."
        case .cindy, .treadmillCore: nil
        }
    }

    private var lines: [String] {
        switch workout.kind {
        case .cindy, .optional:
            return workout.content.cindyMovements
        case .test:
            return TrainingPlan.content(for: .cindy).cindyMovements
        case .treadmillCore:
            let spec = workout.content.intervals
            var lines: [String] = []
            if spec.warmupWalkMinutes > 0 { lines.append("\(spec.warmupWalkMinutes) min de caminhada") }
            lines.append("\(spec.rounds)× (\(spec.fastSeconds) s rápido / \(spec.walkSeconds) s caminhando)")
            if let alternative = workout.content.intervalAlternative { lines.append(alternative) }
            return lines
        case .rest:
            return []
        }
    }
}

private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon
                .font(.system(size: 6))
                .foregroundStyle(.orange)
            configuration.title
        }
    }
}
```

- [ ] **Step 2: Write `Rounds/Features/Today/TodayView.swift`**

```swift
import SwiftUI

struct TodayView: View {
    /// Injected so previews (and later tests) can render any day of the plan.
    let date: Date

    var body: some View {
        NavigationStack {
            ScrollView {
                if let workout = PlanCalendar.workout(on: date) {
                    VStack(alignment: .leading, spacing: 20) {
                        header(for: workout)
                        WorkoutCard(workout: workout)
                        if workout.kind != .rest {
                            WarmUpChecklist()
                        }
                    }
                    .padding()
                } else {
                    ContentUnavailableView("O plano começa em 01/12",
                                           systemImage: "calendar",
                                           description: Text("Primeiro treino: esteira + core."))
                }
            }
            .navigationTitle("Hoje")
        }
    }

    private func header(for workout: DayWorkout) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "pt_BR"))))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Fase \(workout.phase.rawValue) · \(workout.phase.title)")
                .font(.headline)
            Text(workout.isPostPlan
                 ? "Pós-plano · repetindo a Fase 3"
                 : "Semana \(workout.week) de \(TrainingPlan.totalWeeks)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WarmUpChecklist: View {
    @State private var done: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aquecimento · 5 min")
                .font(.headline)
            ForEach(TrainingPlan.warmUp, id: \.self) { item in
                Button {
                    if done.contains(item) { done.remove(item) } else { done.insert(item) }
                } label: {
                    Label(item, systemImage: done.contains(item) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(done.contains(item) ? .secondary : .primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview("01/12 · Esteira F1") { TodayView(date: TrainingPlan.date(2026, 12, 1)) }
#Preview("02/12 · Teste inicial") { TodayView(date: TrainingPlan.date(2026, 12, 2)) }
#Preview("05/12 · Opcional") { TodayView(date: TrainingPlan.date(2026, 12, 5)) }
#Preview("06/12 · Descanso") { TodayView(date: TrainingPlan.date(2026, 12, 6)) }
#Preview("21/12 · Cindy F2") { TodayView(date: TrainingPlan.date(2026, 12, 21)) }
#Preview("10/02 · Pós-plano") { TodayView(date: TrainingPlan.date(2027, 2, 10)) }
#Preview("30/11 · Antes do plano") { TodayView(date: TrainingPlan.date(2026, 11, 30)) }
```

- [ ] **Step 3: Wire the Hoje tab** — in `Rounds/RootView.swift`, replace the Hoje tab body:

```swift
            Tab("Hoje", systemImage: "figure.strengthtraining.functional") {
                // Re-renders every minute so the day flips at midnight while the app is open.
                TimelineView(.everyMinute) { context in
                    TodayView(date: context.date)
                }
            }
```

- [ ] **Step 4: Build and run the tests**

Run:
```bash
xcodebuild test -project Rounds.xcodeproj -scheme Rounds -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet
```
Expected: `** TEST SUCCEEDED **` (11 tests; the build compiles the new views).

- [ ] **Step 5: Check the previews** — render the 01/12, 02/12 and 21/12 previews (Xcode canvas, or the Xcode MCP `RenderPreview`) and confirm:
  - 01/12: "Fase 1 · Base", "Semana 1 de 10", "Esteira + core", "5 min de caminhada", "8× (30 s rápido / 90 s caminhando)", Core 8 min list, warm-up checklist.
  - 02/12: "Teste inicial · Cindy 20 min", movements "5 barras / 10 flexões / 15 agachamentos".
  - 21/12: "Fase 2 · Construção", "Semana 4 de 10", "Cindy · AMRAP 16 min".
  - 06/12: "Descanso", no warm-up. 30/11: "O plano começa em 01/12".

- [ ] **Step 6: Commit**

```bash
git add Rounds/Features Rounds/RootView.swift
git commit -m "feat: add Hoje tab with workout card and warm-up checklist

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Install on iPhone + M1 exit check (M1-6)

**Files:** none (verification only).

- [ ] **Step 1: Kowa installs the app** (needs the phone unlocked and trusted; this step is done by Kowa in Xcode)
  - `open Rounds.xcodeproj`, pick his iPhone as the run destination, ⌘R.
  - First run on a new device may ask to enable Developer Mode or trust the developer in Ajustes › Geral › VPN e Gerenciamento de Dispositivo.

- [ ] **Step 2: Verify the M1 exit criterion**
  - Tests pass (Task 3, Step 4 output).
  - On the iPhone, Hoje shows today's real workout (on 01/12/2026: Esteira + core, Fase 1, Semana 1).
  - Previews for 01/12, 02/12, 21/12 match Task 3, Step 5.

- [ ] **Step 3: Push**

```bash
git push
```

---

## Tracker updates

Tracker: https://claude.ai/artifact/Kc2stJsYtZN9Yv2ygFujkH (collection `tasks`, doc id = task code).
After each task, `ArtifactData` `get` the row(s) to read their `version`, then `update` with `{"status": "done"}` and `if_version` set to that version:

| Plan task | Tracker rows |
|---|---|
| Task 1 | M1-1, M1-5 |
| Task 2 | M1-2, M1-3 |
| Task 3 | M1-4 |
| Task 4 | M1-6 |

Set a row to `"doing"` when its task starts if the session is long-running.
