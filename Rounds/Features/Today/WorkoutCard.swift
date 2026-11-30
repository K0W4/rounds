import SwiftUI

struct WorkoutCard: View {
    let workout: DayWorkout

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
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
                    .accessibilityAddTraits(.isHeader)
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

    private var amrap: Int { workout.amrapMinutes ?? 0 }

    private var title: String {
        switch workout.kind {
        case .cindy: "Cindy · AMRAP \(amrap) min"
        case .test: "\(workout.testTitle ?? "Teste") · Cindy \(TrainingPlan.testAMRAPMinutes) min"
        case .treadmillCore: "Esteira + core"
        case .optional: "Opcional"
        case .rest: "Descanso"
        }
    }

    private var subtitle: String? {
        switch workout.kind {
        case .test: "Anote rounds completos + reps extras. Adapte só o que ainda não sair inteiro."
        case .optional: "Cindy livre (AMRAP \(amrap) min) ou caminhada de 30–40 min."
        case .rest: "Caminhada leve se quiser."
        case .cindy, .treadmillCore: nil
        }
    }

    private var lines: [String] {
        switch workout.kind {
        case .cindy, .optional:
            return workout.content.cindyMovements
        case .test:
            return TrainingPlan.content(for: Phase.cindy).cindyMovements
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
                .font(.caption2)
                .imageScale(.small)
                .accessibilityHidden(true)
                .foregroundStyle(.orange)
            configuration.title
        }
    }
}
