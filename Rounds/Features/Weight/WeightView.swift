import Charts
import SwiftData
import SwiftUI

/// Peso tab: weekly delta, weight and waist charts, entries, weigh-in reminder.
struct WeightView: View {
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var entries: [BodyMeasurement]
    @Environment(\.modelContext) private var modelContext
    @State private var editing: MeasurementForm.Target?

    @AppStorage("weighInEnabled") private var reminderOn = false
    @AppStorage("weighInWeekday") private var reminderWeekday = 7 // Saturday
    @AppStorage("weighInMinutes") private var reminderMinutes = 8 * 60

    var body: some View {
        NavigationStack {
            List {
                if let delta = WeightTrend.weeklyDelta(entries.map { WeightPoint(date: $0.date, kg: $0.weightKg) }) {
                    Section { deltaCard(delta) }
                }
                if entries.count > 1 {
                    Section("Peso") { chart(entries.map { ($0.date, $0.weightKg) }, unit: "kg") }
                    let waist = entries.compactMap { entry in entry.waistCm.map { (entry.date, $0) } }
                    if waist.count > 1 {
                        Section("Cintura") { chart(waist, unit: "cm") }
                    }
                }
                Section("Registros") {
                    ForEach(entries) { entry in
                        Button { editing = .existing(entry) } label: { row(entry) }
                            .tint(.primary)
                    }
                    .onDelete { offsets in
                        for index in offsets { modelContext.delete(entries[index]) }
                    }
                }
                reminderSection
            }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView("Nenhuma pesagem ainda", systemImage: "scalemass",
                                           description: Text("Toque em + para registrar."))
                }
            }
            .navigationTitle("Peso")
            .toolbar {
                Button("Registrar", systemImage: "plus") { editing = .new(last: entries.first) }
            }
            .sheet(item: $editing) { MeasurementForm(target: $0) }
        }
    }

    private func deltaCard(_ delta: WeightDelta) -> some View {
        let color: Color = delta.isOnTarget ? .green : .orange
        return VStack(alignment: .leading, spacing: 4) {
            Text(delta.kg.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always())) + " kg")
                .font(.largeTitle.bold())
                .foregroundStyle(color)
            Text("em \(delta.days) dias · meta: perder 0,3–0,7 kg/semana")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func chart(_ points: [(date: Date, value: Double)], unit: String) -> some View {
        let values = points.map(\.value)
        return Chart(points, id: \.date) { point in
            LineMark(x: .value("Data", point.date), y: .value(unit, point.value))
            PointMark(x: .value("Data", point.date), y: .value(unit, point.value))
        }
        .chartYScale(domain: (values.min()! - 1)...(values.max()! + 1))
        .foregroundStyle(.orange)
        .frame(height: 180)
    }

    private func row(_ entry: BodyMeasurement) -> some View {
        HStack {
            Text(entry.date.formatted(date: .abbreviated, time: .omitted))
            Spacer()
            Text("\(entry.weightKg.formatted(.number.precision(.fractionLength(1)))) kg")
                .monospacedDigit()
            if let waist = entry.waistCm {
                Text("· \(waist.formatted(.number.precision(.fractionLength(1)))) cm")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var reminderSection: some View {
        Section("Lembrete semanal") {
            Toggle("Lembrar de pesar", isOn: $reminderOn)
            if reminderOn {
                Picker("Dia", selection: $reminderWeekday) {
                    ForEach(1...7, id: \.self) { Text(Calendar(identifier: .gregorian).weekdaySymbols(pt: $0)).tag($0) }
                }
                DatePicker("Hora", selection: reminderTime, displayedComponents: .hourAndMinute)
            }
        }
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
}

private extension Calendar {
    /// "sábado" for 7, etc.
    func weekdaySymbols(pt weekday: Int) -> String {
        var calendar = self
        calendar.locale = Locale(identifier: "pt_BR")
        return calendar.weekdaySymbols[weekday - 1]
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

#Preview {
    WeightView().modelContainer(for: [WorkoutLog.self, BodyMeasurement.self], inMemory: true)
}
