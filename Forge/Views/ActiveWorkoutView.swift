import SwiftUI
import SwiftData

struct ActiveWorkoutView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Bindable var session: WorkoutSession
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == false }, sort: \WorkoutSession.startDate, order: .reverse)
    private var history: [WorkoutSession]
    @AppStorage(Prefs.defaultRest) private var defaultRest = 90

    @State private var now = Date()
    @State private var restEnd: Date?
    @State private var restTotal = 90
    @State private var restExercise = ""
    @State private var showPicker = false
    @State private var confirmFinish = false
    @State private var confirmDiscard = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var doneSets: Int { session.exercises.flatMap(\.sets).filter(\.isDone).count }
    private var totalSets: Int { session.exercises.flatMap(\.sets).count }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        miniStat("Durée", Fmt.clock(now.timeIntervalSince(session.startDate)))
                        miniStat("Volume", Fmt.volume(session.volume))
                        miniStat("Séries", "\(doneSets)/\(totalSets)")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                ForEach(session.sortedExercises) { entry in
                    ExerciseSection(
                        entry: entry,
                        previous: Stats.lastSets(for: entry.exerciseID, in: history),
                        onSetDone: { startRest(for: entry) },
                        onRemove: { remove(entry) },
                        onMove: { delta in move(entry, by: delta) }
                    )
                }

                Section {
                    Button { showPicker = true } label: {
                        Label("Ajouter un exercice", systemImage: "plus.circle.fill").font(.headline)
                    }
                    TextField("Notes de séance", text: $session.notes, axis: .vertical)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { restBar }
            .navigationTitle(session.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { router.showWorkout = false } label: { Label("Réduire", systemImage: "chevron.down") }
                        Button(role: .destructive) { confirmDiscard = true } label: { Label("Abandonner la séance", systemImage: "trash") }
                    } label: {
                        Image(systemName: "chevron.down.circle.fill").font(.title3)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Terminer") { confirmFinish = true }.bold()
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView { picked in
                    WorkoutFactory.addExercises(picked, to: session, history: history, defaultRest: defaultRest)
                    try? context.save()
                }
            }
            .confirmationDialog("Terminer la séance ?", isPresented: $confirmFinish, titleVisibility: .visible) {
                Button("Terminer et enregistrer") {
                    restEnd = nil
                    let s = session
                    let ctx = context
                    router.showWorkout = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        WorkoutFactory.finish(s, context: ctx)
                    }
                }
            } message: {
                Text("Les séries non validées (sans ✓) seront retirées.")
            }
            .confirmationDialog("Abandonner la séance ?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Abandonner", role: .destructive) {
                    NotificationManager.shared.cancelRest()
                    let s = session
                    let ctx = context
                    router.showWorkout = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        ctx.delete(s)
                        try? ctx.save()
                    }
                }
            } message: {
                Text("Rien ne sera enregistré.")
            }
            .onReceive(ticker) { t in
                now = t
                if let end = restEnd, t >= end {
                    restEnd = nil
                    haptic(.warning)
                }
            }
        }
    }

    // MARK: Rest timer

    @ViewBuilder
    private var restBar: some View {
        if let end = restEnd {
            let remaining = max(0, end.timeIntervalSince(now))
            VStack(spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Repos").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.clock(remaining)).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                    }
                    Spacer()
                    Button { adjustRest(-15) } label: { Text("-15").bold().frame(width: 52, height: 40).background(Theme.card2, in: Capsule()) }
                    Button { adjustRest(15) } label: { Text("+15").bold().frame(width: 52, height: 40).background(Theme.card2, in: Capsule()) }
                    Button {
                        restEnd = nil
                        NotificationManager.shared.cancelRest()
                    } label: {
                        Image(systemName: "forward.fill").frame(width: 44, height: 40).background(Theme.accent, in: Capsule()).foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
                ProgressView(value: restTotal > 0 ? 1 - remaining / Double(restTotal) : 1)
                    .tint(Theme.accent)
            }
            .padding()
            .background(.ultraThinMaterial)
        }
    }

    private func startRest(for entry: SessionExercise) {
        let secs = entry.restSeconds > 0 ? entry.restSeconds : defaultRest
        restTotal = secs
        restExercise = entry.exerciseName
        restEnd = Date.now.addingTimeInterval(TimeInterval(secs))
        NotificationManager.shared.scheduleRest(seconds: secs, exercise: entry.exerciseName)
        haptic(.success)
    }

    private func adjustRest(_ delta: Int) {
        guard let end = restEnd else { return }
        let newEnd = end.addingTimeInterval(TimeInterval(delta))
        restTotal = max(1, restTotal + delta)
        let remaining = Int(newEnd.timeIntervalSinceNow)
        if remaining <= 0 {
            restEnd = nil
            NotificationManager.shared.cancelRest()
        } else {
            restEnd = newEnd
            NotificationManager.shared.scheduleRest(seconds: remaining, exercise: restExercise)
        }
    }

    // MARK: Helpers

    private func miniStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }

    private func remove(_ entry: SessionExercise) {
        context.delete(entry)
        try? context.save()
    }

    private func move(_ entry: SessionExercise, by delta: Int) {
        var list = session.sortedExercises
        guard let i = list.firstIndex(where: { $0.id == entry.id }) else { return }
        let j = i + delta
        guard j >= 0, j < list.count else { return }
        list.swapAt(i, j)
        for (k, e) in list.enumerated() { e.order = k }
        try? context.save()
    }
}

// MARK: - Exercise section

struct ExerciseSection: View {
    @Environment(\.modelContext) private var context
    @Bindable var entry: SessionExercise
    let previous: [SetEntry]
    var onSetDone: () -> Void
    var onRemove: () -> Void
    var onMove: (Int) -> Void

    var body: some View {
        Section {
            HStack(spacing: 10) {
                Text("Série").frame(width: 34)
                Text("Précéd.").frame(width: 70)
                Text(entry.isCardio ? "km" : "kg").frame(maxWidth: .infinity)
                Text(entry.isCardio ? "min" : "reps").frame(maxWidth: .infinity)
                Image(systemName: "checkmark").frame(width: 36)
            }
            .font(.caption2.bold())
            .foregroundStyle(.secondary)

            let sets = entry.sortedSets
            let workingPrev = previous.filter { !$0.isWarmup }
            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                let workingIndex = sets.prefix(index).filter { !$0.isWarmup }.count
                SetRow(
                    set: set,
                    label: set.isWarmup ? "É" : "\(workingIndex + 1)",
                    previous: set.isWarmup ? nil : (workingIndex < workingPrev.count ? workingPrev[workingIndex] : nil),
                    isCardio: entry.isCardio,
                    onDone: onSetDone
                )
            }
            .onDelete { offsets in
                for i in offsets { context.delete(sets[i]) }
                try? context.save()
            }

            HStack {
                Button {
                    addSet(warmup: false)
                } label: {
                    Label("Série", systemImage: "plus")
                }
                Spacer()
                Button {
                    addSet(warmup: true)
                } label: {
                    Label("Échauffement", systemImage: "flame")
                }
                .tint(.yellow)
            }
            .buttonStyle(.borderless)
            .font(.subheadline.bold())
        } header: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.exerciseName).font(.headline).foregroundStyle(.primary).textCase(nil)
                    Text("\(entry.muscleRaw) · repos \(Fmt.clock(TimeInterval(entry.restSeconds)))").font(.caption).textCase(nil)
                }
                Spacer()
                Menu {
                    Menu("Temps de repos") {
                        ForEach([30, 45, 60, 90, 120, 150, 180, 240, 300], id: \.self) { s in
                            Button(Fmt.clock(TimeInterval(s))) { entry.restSeconds = s }
                        }
                    }
                    Button { onMove(-1) } label: { Label("Monter", systemImage: "arrow.up") }
                    Button { onMove(1) } label: { Label("Descendre", systemImage: "arrow.down") }
                    Button(role: .destructive) { onRemove() } label: { Label("Retirer l'exercice", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3)
                }
            }
        }
    }

    private func addSet(warmup: Bool) {
        let sorted = entry.sortedSets
        let last = sorted.last { $0.isWarmup == warmup } ?? sorted.last
        let order = (sorted.map(\.order).max() ?? -1) + 1
        let new = SetEntry(order: order, weight: last?.weight ?? 0, reps: last?.reps ?? 10, isWarmup: warmup)
        if warmup {
            // les échauffements vont en tête
            for s in sorted { s.order += 1 }
            new.order = 0
            new.weight = (sorted.first { !$0.isWarmup }?.weight ?? 0) * 0.5
        }
        entry.sets.append(new)
        try? context.save()
    }
}

struct SetRow: View {
    @Bindable var set: SetEntry
    let label: String
    let previous: SetEntry?
    let isCardio: Bool
    var onDone: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button { set.isWarmup.toggle() } label: {
                Text(label)
                    .font(.subheadline.bold())
                    .frame(width: 34, height: 30)
                    .background(set.isWarmup ? Color.yellow.opacity(0.25) : Theme.card2, in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(set.isWarmup ? .yellow : .primary)
            }
            Button {
                if let p = previous {
                    set.weight = p.weight
                    set.reps = p.reps
                }
            } label: {
                Text(previous.map { "\(Fmt.num($0.weight))×\($0.reps)" } ?? "—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 70)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            TextField(isCardio ? "km" : "kg", value: $set.weight, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .padding(.vertical, 6)
                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 8))
                .frame(maxWidth: .infinity)
            TextField(isCardio ? "min" : "reps", value: $set.reps, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .padding(.vertical, 6)
                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 8))
                .frame(maxWidth: .infinity)
            Button {
                set.isDone.toggle()
                if set.isDone {
                    hideKeyboard()
                    onDone()
                }
            } label: {
                Image(systemName: set.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isDone ? Theme.good : .secondary)
                    .frame(width: 36)
            }
        }
        .buttonStyle(.borderless)
        .monospacedDigit()
        .listRowBackground(set.isDone ? Theme.good.opacity(0.12) : Color(white: 0.09))
    }
}

// MARK: - Picker

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var search = ""
    @State private var muscle: MuscleGroup?
    @State private var selected: [UUID] = []
    @State private var showNew = false
    var onPick: ([Exercise]) -> Void

    private var filtered: [Exercise] {
        exercises.filter { e in
            (muscle == nil || e.muscle == muscle) &&
            (search.isEmpty || e.name.localizedStandardContains(search))
        }
        .sorted { ($0.isFavorite ? 0 : 1, $0.name) < ($1.isFavorite ? 0 : 1, $1.name) }
    }

    private func toggleSelection(_ id: UUID) {
        if let i = selected.firstIndex(of: id) {
            selected.remove(at: i)
        } else {
            selected.append(id)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    MuscleFilterBar(selection: $muscle)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                ForEach(filtered) { e in
                    Button {
                        toggleSelection(e.uuid)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                HStack(spacing: 4) {
                                    Text(e.name).foregroundStyle(.primary)
                                    if e.isFavorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.yellow) }
                                }
                                Text("\(e.muscleRaw) · \(e.equipmentRaw)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let i = selected.firstIndex(of: e.uuid) {
                                Text("\(i + 1)").font(.caption.bold()).foregroundStyle(.black)
                                    .frame(width: 24, height: 24).background(Theme.accent, in: Circle())
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Rechercher un exercice")
            .navigationTitle("Exercices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter (\(selected.count))") {
                        let picked = selected.compactMap { id in exercises.first { $0.uuid == id } }
                        onPick(picked)
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button { showNew = true } label: { Label("Créer un exercice", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showNew) { ExerciseEditView(exercise: nil) }
        }
    }
}

struct MuscleFilterBar: View {
    @Binding var selection: MuscleGroup?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Tous", selected: selection == nil) { selection = nil }
                ForEach(MuscleGroup.allCases) { m in
                    chip(m.rawValue, selected: selection == m) { selection = (selection == m ? nil : m) }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.bold())
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(selected ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.card2), in: Capsule())
                .foregroundStyle(selected ? Color.black : Color.primary)
        }
        .buttonStyle(.plain)
    }
}
