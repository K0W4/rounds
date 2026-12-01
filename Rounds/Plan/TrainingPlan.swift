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

/// Raw values are persisted (SwiftData WorkoutLog): never rename cases.
/// A removed `test` case may still exist in stored logs; `WorkoutLog.kind` reads it as `.cindy`.
enum WorkoutKind: String, Codable, Sendable {
    case cindy, treadmillCore, optional, rest
}

struct IntervalSpec: Equatable, Sendable {
    let warmupWalkMinutes: Int
    let rounds: Int
    let fastSeconds: Int
    let walkSeconds: Int
}

struct PhaseContent: Equatable, Sendable {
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
    /// Every Cindy is 20 min in every phase, so all sessions compare with each other.
    static let cindyMinutes = 20
    /// The plan closes with a Cindy on its last Saturday (instead of the optional day).
    static let lastCindyDate = date(2027, 2, 6)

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
