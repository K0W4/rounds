import Foundation

struct WeightPoint: Equatable, Sendable {
    let date: Date
    let kg: Double
}

struct WeightDelta: Equatable, Sendable {
    /// Latest minus previous (negative = lost weight).
    let kg: Double
    let days: Int

    /// Loss scaled to 7 days, inside the plan's 0.3–0.7 kg/week target.
    var isOnTarget: Bool { WeightTrend.targetLossPerWeek.contains(-kg * 7 / Double(days)) }
}

/// Pure: entries in, insight out. No clock, no storage.
enum WeightTrend {
    static let targetLossPerWeek = 0.3...0.7
    /// "About a week": the newest earlier entry at least this many days before the latest.
    static let minimumGapDays = 5

    static func weeklyDelta(_ points: [WeightPoint]) -> WeightDelta? {
        let sorted = points.sorted { $0.date < $1.date }
        guard let latest = sorted.last else { return nil }
        let calendar = TrainingPlan.calendar
        for previous in sorted.dropLast().reversed() {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: previous.date),
                                               to: calendar.startOfDay(for: latest.date)).day!
            if days >= minimumGapDays { return WeightDelta(kg: latest.kg - previous.kg, days: days) }
        }
        return nil
    }
}
