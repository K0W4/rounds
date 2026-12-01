import SwiftData
import SwiftUI

/// Summary sheet at the end of a timer, and manual entry from Hoje.
struct WorkoutLogForm: View {
    let title: String
    /// Timer summaries ask before throwing a finished workout away; manual entry just cancels.
    let confirmsDiscard: Bool
    /// Set when editing a saved session from Histórico: Save updates it instead of inserting.
    let editing: WorkoutLog?
    let onFinish: (_ saved: Bool) -> Void

    @State private var draft: WorkoutDraft
    @State private var askingDiscard = false
    @State private var saveFailed = false
    @State private var isSaving = false
    @Environment(\.modelContext) private var modelContext

    init(title: String, draft: WorkoutDraft, confirmsDiscard: Bool = false, editing: WorkoutLog? = nil, onFinish: @escaping (_ saved: Bool) -> Void) {
        self.title = title
        self.confirmsDiscard = confirmsDiscard
        self.editing = editing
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
                        if confirmsDiscard { askingDiscard = true } else { onFinish(false) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        isSaving = true
                        if let editing {
                            editing.apply(draft)
                            try? modelContext.save()
                            onFinish(true)
                            return
                        }
                        let log = WorkoutLog(draft)
                        modelContext.insert(log)
                        do {
                            try modelContext.save()
                            onFinish(true)
                        } catch {
                            modelContext.delete(log) // so a retry doesn't insert a duplicate
                            saveFailed = true
                            isSaving = false
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .alert("Não foi possível salvar", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Tente de novo.")
            }
            .confirmationDialog("Descartar este treino?", isPresented: $askingDiscard, titleVisibility: .visible) {
                Button("Descartar", role: .destructive) { onFinish(false) }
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
                   draft: WorkoutDraft(date: .now, kind: .cindy, durationSeconds: 720, rounds: 7),
                   confirmsDiscard: true) { _ in }
        .modelContainer(for: WorkoutLog.self, inMemory: true)
}
