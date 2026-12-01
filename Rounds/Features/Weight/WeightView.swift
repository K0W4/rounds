import Charts
import SwiftData
import SwiftUI

/// Peso tab: current weight + weekly delta, trend chart, weigh-in list, reminder.
struct WeightView: View {
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var entries: [BodyMeasurement]
    @Environment(\.modelContext) private var modelContext
    @State private var editing: MeasurementForm.Target?
    @State private var metric = Metric.weight
    @AppStorage("weighInEnabled") private var reminderOn = false
    @AppStorage("weighInWeekday") private var reminderWeekday = 7 // Saturday
    @AppStorage("weighInMinutes") private var reminderMinutes = 8 * 60

    enum Metric: String, CaseIterable { case weight = "Peso", waist = "Cintura" }

    var body: some View {
        NavigationStack {
            Group {
                if let latest = entries.first {
                    content(latest: latest)
                } else {
                    emptyState
                }
            }
            .navigationTitle("Peso")
            .toolbar {
                Button("Registrar pesagem", systemImage: "plus") { editing = .new(last: entries.first) }
            }
            .sheet(item: $editing) { MeasurementForm(target: $0) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Nenhuma pesagem ainda", systemImage: "scalemass")
        } description: {
            Text("Pese uma vez por semana, no mesmo dia e horário, pra comparar direito.")
        } actions: {
            Button("Registrar pesagem") { editing = .new(last: nil) }
                .buttonStyle(.borderedProminent)
            NavigationLink("Configurar lembrete") { reminderSettings }
        }
    }

    private func content(latest: BodyMeasurement) -> some View {
        List {
            Section { summary(latest) }
            if entries.count > 1 {
                Section { trendChart }
            }
            Section("Registros") {
                ForEach(entries.indices, id: \.self) { index in
                    Button { editing = .existing(entries[index]) } label: {
                        row(entries[index], previous: entries.indices.contains(index + 1) ? entries[index + 1] : nil)
                    }
                    .tint(.primary)
                }
                .onDelete { offsets in
                    for index in offsets { modelContext.delete(entries[index]) }
                }
            }
            Section {
                NavigationLink { reminderSettings } label: {
                    LabeledContent {
                        Text(reminderSummary)
                    } label: {
                        Label("Lembrete semanal", systemImage: "bell")
                    }
                }
            }
        }
    }

    // MARK: Summary

    private func summary(_ latest: BodyMeasurement) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 28) {
                stat(value: latest.weightKg, unit: "kg", label: "Peso", big: true)
                if let waist = latest.waistCm {
                    stat(value: waist, unit: "cm", label: "Cintura", big: false)
                }
            }
            Text(latest.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let delta = WeightTrend.weeklyDelta(entries.map { WeightPoint(date: $0.date, kg: $0.weightKg) }) {
                deltaBadge(delta)
            } else {
                Text("A variação semanal aparece a partir da próxima pesagem (5+ dias depois).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func stat(value: Double, unit: String, label: String, big: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.formatted(.number.precision(.fractionLength(1))))
                    .font(.system(size: big ? 52 : 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(unit).font(big ? .title2.bold() : .headline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func deltaBadge(_ delta: WeightDelta) -> some View {
        let color: Color = delta.isOnTarget ? .green : .orange
        return VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("\(kg(delta.kg, signed: true)) kg em \(delta.days) dias")
            } icon: {
                Image(systemName: delta.kg <= 0 ? "arrow.down.right" : "arrow.up.right")
            }
            .font(.headline)
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(color.opacity(0.15), in: .capsule)
            Label {
                Text(delta.isOnTarget ? "Dentro da meta de 0,3–0,7 kg por semana" : "Fora da meta: perder 0,3–0,7 kg por semana")
                    .foregroundStyle(.secondary)
            } icon: {
                Image(systemName: delta.isOnTarget ? "checkmark.circle.fill" : "info.circle.fill")
                    .foregroundStyle(color)
            }
            .font(.footnote)
        }
    }

    // MARK: Chart

    private var waistPoints: [(date: Date, value: Double)] {
        entries.compactMap { entry in entry.waistCm.map { (entry.date, $0) } }
    }

    private var trendChart: some View {
        let showsPicker = waistPoints.count > 1
        let selected = showsPicker ? metric : .weight
        let points = selected == .weight ? entries.map { ($0.date, $0.weightKg) } : waistPoints
        let values = points.map(\.1)
        let domain = (values.min()! - 1).rounded(.down)...(values.max()! + 1).rounded(.up)
        return VStack(alignment: .leading, spacing: 12) {
            if showsPicker {
                Picker("Métrica", selection: $metric) {
                    ForEach(Metric.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
            } else {
                Text("Tendência").font(.headline)
            }
            Chart(points, id: \.0) { point in
                AreaMark(x: .value("Data", point.0), yStart: .value("Base", domain.lowerBound),
                         yEnd: .value(selected.rawValue, point.1))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.linearGradient(colors: [.orange.opacity(0.18), .orange.opacity(0)],
                                                     startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Data", point.0), y: .value(selected.rawValue, point.1))
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    .foregroundStyle(.orange)
                PointMark(x: .value("Data", point.0), y: .value(selected.rawValue, point.1))
                    .symbolSize(40)
                    .foregroundStyle(.orange)
            }
            .chartYScale(domain: domain)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) {
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .frame(height: 200)
        }
        .padding(.vertical, 4)
    }

    // MARK: Rows

    private func row(_ entry: BodyMeasurement, previous: BodyMeasurement?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                if let waist = entry.waistCm {
                    Text("Cintura \(kg(waist)) cm").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(kg(entry.weightKg)) kg").font(.body.weight(.semibold)).monospacedDigit()
                if let previous {
                    let change = entry.weightKg - previous.weightKg
                    Text(kg(change, signed: true))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(change < 0 ? .green : change > 0 ? .orange : .secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func kg(_ value: Double, signed: Bool = false) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
        return value.formatted(signed ? format.sign(strategy: .always()) : format)
    }

    // MARK: Reminder

    private var reminderSummary: String {
        guard reminderOn else { return "Desligado" }
        return "\(weekdayName(reminderWeekday, short: true)), \(String(format: "%02d:%02d", reminderMinutes / 60, reminderMinutes % 60))"
    }

    private var reminderSettings: some View {
        Form {
            Section {
                Toggle("Lembrar de pesar", isOn: $reminderOn)
                if reminderOn {
                    Picker("Dia", selection: $reminderWeekday) {
                        ForEach(1...7, id: \.self) { Text(weekdayName($0, short: false).capitalized).tag($0) }
                    }
                    DatePicker("Hora", selection: reminderTime, displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("Uma notificação por semana. Pesar sempre no mesmo dia e horário deixa a comparação justa.")
            }
        }
        .navigationTitle("Lembrete semanal")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: [reminderOn ? 1 : 0, reminderWeekday, reminderMinutes]) {
            Task { await NotificationScheduler.scheduleWeighIn(enabled: reminderOn, weekday: reminderWeekday,
                                                               minutes: reminderMinutes) }
        }
    }

    /// Minutes after midnight as a Date for the DatePicker (only hour/minute matter).
    private var reminderTime: Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: { calendar.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now)! },
            set: { let c = calendar.dateComponents([.hour, .minute], from: $0); reminderMinutes = c.hour! * 60 + c.minute! })
    }

    /// Calendar numbering: 1 = domingo … 7 = sábado.
    private func weekdayName(_ weekday: Int, short: Bool) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "pt_BR")
        return (short ? calendar.shortWeekdaySymbols : calendar.weekdaySymbols)[weekday - 1]
    }
}

/// Add or edit one weigh-in.
struct MeasurementForm: View {
    enum Target: Identifiable {
        case new(last: BodyMeasurement?)
        case existing(BodyMeasurement)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let entry): "\(entry.persistentModelID)"
            }
        }
    }

    let target: Target
    @State private var date: Date
    @State private var weight: Double?
    @State private var waist: Double?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    init(target: Target) {
        self.target = target
        switch target {
        case .new(let last):
            _date = State(initialValue: .now)
            _weight = State(initialValue: last?.weightKg) // the scale rarely jumps: start from the last value
            _waist = State(initialValue: last?.waistCm)
        case .existing(let entry):
            _date = State(initialValue: entry.date)
            _weight = State(initialValue: entry.weightKg)
            _waist = State(initialValue: entry.waistCm)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Data", selection: $date, in: ...Date.now, displayedComponents: .date)
                LabeledContent("Peso (kg)") {
                    TextField("0,0", value: $weight, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Cintura (cm)") {
                    TextField("Opcional", value: $waist, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
            }
            .navigationTitle("Pesagem")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar", action: save).disabled((weight ?? 0) <= 0)
                }
            }
        }
    }

    private func save() {
        guard let weight, weight > 0 else { return }
        let waist = (waist ?? 0) > 0 ? waist : nil
        switch target {
        case .new:
            modelContext.insert(BodyMeasurement(date: date, weightKg: weight, waistCm: waist))
        case .existing(let entry):
            entry.date = date
            entry.weightKg = weight
            entry.waistCm = waist
        }
        try? modelContext.save()
        dismiss()
    }
}

#Preview("Com dados") {
    let container = try! ModelContainer(for: WorkoutLog.self, BodyMeasurement.self,
                                        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    // Fictional sample values, not real measurements.
    for (day, kg, waist) in [(1, 80.0, 90.0), (8, 79.6, 89.5), (15, 79.1, 89.0), (22, 78.6, 88.5)] {
        container.mainContext.insert(BodyMeasurement(date: TrainingPlan.date(2026, 12, day), weightKg: kg, waistCm: waist))
    }
    return WeightView().modelContainer(container)
}

#Preview("Vazio") {
    WeightView().modelContainer(for: [WorkoutLog.self, BodyMeasurement.self], inMemory: true)
}
