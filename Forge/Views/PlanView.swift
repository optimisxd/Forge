import SwiftUI
import SwiftData

struct PlanView: View {
    enum Mode: String, CaseIterable { case week = "Semaine", routines = "Routines", exercises = "Exercices" }

    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @State private var mode: Mode = .week
    @State private var showNewExercise = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Vue", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                switch mode {
                case .week: WeekScheduleList()
                case .routines: RoutinesList()
                case .exercises: ExerciseLibraryList()
                }
            }
            .navigationTitle("Programme")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    switch mode {
                    case .routines:
                        Button { addTemplate() } label: { Image(systemName: "plus") }
                    case .exercises:
                        Button { showNewExercise = true } label: { Image(systemName: "plus") }
                    case .week:
                        EmptyView()
                    }
                }
            }
            .sheet(isPresented: $showNewExercise) { ExerciseEditView(exercise: nil) }
        }
    }

    private func addTemplate() {
        let t = WorkoutTemplate(name: "Nouvelle routine")
        context.insert(t)
        try? context.save()
    }
}

// MARK: - Weekly schedule

struct WeekScheduleList: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]

    var body: some View {
        List {
            Section {
                ForEach(Stats.weekOrder, id: \.self) { wd in
                    let assigned = Stats.templates(for: wd, in: templates)
                    Menu {
                        ForEach(templates) { t in
                            Button {
                                t.toggle(wd)
                                save()
                            } label: {
                                if t.weekdays.contains(wd) { Label(t.name, systemImage: "checkmark") } else { Text(t.name) }
                            }
                        }
                        Divider()
                        Button(role: .destructive) {
                            for t in assigned { t.toggle(wd) }
                            save()
                        } label: { Label("Repos", systemImage: "moon.zzz") }
                    } label: {
                        HStack {
                            Text(Stats.dayName(wd)).font(.headline).foregroundStyle(.primary).frame(width: 100, alignment: .leading)
                            if assigned.isEmpty {
                                Text("Repos").foregroundStyle(.secondary)
                            } else {
                                ForEach(assigned) { t in
                                    Text(t.name).font(.subheadline.bold()).foregroundStyle(.black)
                                        .padding(.horizontal, 10).padding(.vertical, 4)
                                        .background(Theme.gradient, in: Capsule())
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } footer: {
                Text("Touche un jour pour y assigner une ou plusieurs routines. Les rappels de séance suivent ce planning.")
            }
            Section("Résumé") {
                HStack { Text("Séances prévues / semaine"); Spacer(); Text("\(Stats.plannedPerWeek(templates: templates))").bold() }
                HStack { Text("Séries prévues / semaine"); Spacer(); Text("\(plannedSets)").bold() }
            }
        }
    }

    private var plannedSets: Int {
        templates.reduce(0) { $0 + $1.weekdays.count * $1.items.reduce(0) { $0 + $1.targetSets } }
    }

    private func save() {
        try? context.save()
        NotificationManager.shared.rescheduleAll(context: context)
    }
}

// MARK: - Routines

struct RoutinesList: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]

    var body: some View {
        List {
            if templates.isEmpty {
                ContentUnavailableView("Aucune routine", systemImage: "list.bullet.rectangle", description: Text("Crée une routine avec le bouton +."))
            }
            ForEach(templates) { t in
                NavigationLink {
                    TemplateEditView(template: t)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(t.name).font(.headline)
                            Spacer()
                            Text(Stats.weekOrder.filter { t.weekdays.contains($0) }.map { Stats.dayName($0, short: true) }.joined(separator: " "))
                                .font(.caption).foregroundStyle(Theme.accent)
                        }
                        Text(t.sortedItems.map(\.exerciseName).joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .swipeActions(edge: .leading) {
                    Button {
                        if sessions.contains(where: { $0.isActive }) { router.showWorkout = true }
                        else { _ = WorkoutFactory.start(template: t, context: context, history: sessions) }
                    } label: { Label("Lancer", systemImage: "play.fill") }
                    .tint(Theme.accent)
                }
            }
            .onDelete { idx in
                for i in idx { context.delete(templates[i]) }
                try? context.save()
                NotificationManager.shared.rescheduleAll(context: context)
            }
        }
    }
}

struct TemplateEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @Bindable var template: WorkoutTemplate
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @AppStorage(Prefs.defaultRest) private var defaultRest = 90
    @State private var showPicker = false

    var body: some View {
        List {
            Section("Routine") {
                TextField("Nom", text: $template.name).font(.headline)
                TextField("Notes", text: $template.notes, axis: .vertical)
            }
            Section("Jours") {
                HStack(spacing: 6) {
                    ForEach(Stats.weekOrder, id: \.self) { wd in
                        let on = template.weekdays.contains(wd)
                        Button {
                            template.toggle(wd)
                        } label: {
                            Text(Stats.dayName(wd, short: true))
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(on ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.card2), in: RoundedRectangle(cornerRadius: 8))
                                .foregroundStyle(on ? Color.black : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Section {
                ForEach(template.sortedItems) { item in
                    TemplateItemRow(item: item)
                }
                .onDelete { idx in
                    let items = template.sortedItems
                    for i in idx { context.delete(items[i]) }
                    try? context.save()
                }
                .onMove { from, to in
                    var items = template.sortedItems
                    items.move(fromOffsets: from, toOffset: to)
                    for (i, it) in items.enumerated() { it.order = i }
                }
                Button { showPicker = true } label: { Label("Ajouter des exercices", systemImage: "plus.circle.fill") }
            } header: {
                Text("Exercices (\(template.items.count))")
            } footer: {
                Text("\(template.items.reduce(0) { $0 + $1.targetSets }) séries au total. Maintiens et glisse en mode édition pour réordonner.")
            }
            Section {
                Button {
                    try? context.save()
                    if sessions.contains(where: { $0.isActive }) { router.showWorkout = true }
                    else { _ = WorkoutFactory.start(template: template, context: context, history: sessions) }
                } label: {
                    Label("Lancer cette routine", systemImage: "play.fill").font(.headline)
                }
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView { picked in
                var order = (template.items.map(\.order).max() ?? -1) + 1
                for e in picked {
                    template.items.append(TemplateItem(order: order, exercise: e, sets: e.isCardio ? 1 : 3, reps: e.isCardio ? 30 : 10, rest: defaultRest))
                    order += 1
                }
                try? context.save()
            }
        }
        .onDisappear {
            try? context.save()
            NotificationManager.shared.rescheduleAll(context: context)
        }
    }
}

struct TemplateItemRow: View {
    @Bindable var item: TemplateItem
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.exerciseName).font(.headline)
                Spacer()
                Text(item.muscleRaw).font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                Stepper(value: $item.targetSets, in: 1...12) {
                    Text("\(item.targetSets) séries").font(.subheadline).monospacedDigit()
                }
            }
            Stepper(value: $item.targetReps, in: 1...100) {
                Text("\(item.targetReps) \(item.muscle == .cardio ? "min" : "reps")").font(.subheadline).monospacedDigit()
            }
            Stepper(value: $item.restSeconds, in: 0...600, step: 15) {
                Text("Repos \(Fmt.clock(TimeInterval(item.restSeconds)))").font(.subheadline).monospacedDigit()
            }
        }
        .padding(.vertical, 4)
    }
}
