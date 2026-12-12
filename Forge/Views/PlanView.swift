import SwiftUI
import SwiftData

struct PlanView: View {
    enum Mode: String, CaseIterable { case week = "Semaine", routines = "Routines", exercises = "Exercices" }

    @Environment(\.modelContext) private var context
    @State private var mode: Mode = .week
    @State private var showNewExercise = false
    @State private var newTemplate: WorkoutTemplate?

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
                case .week: WeekScheduleView()
                case .routines: RoutinesList()
                case .exercises: ExerciseLibraryList()
                }
            }
            .background(Theme.bg.ignoresSafeArea())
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
            .navigationDestination(item: $newTemplate) { t in TemplateEditView(template: t) }
        }
    }

    private func addTemplate() {
        let count = (try? context.fetchCount(FetchDescriptor<WorkoutTemplate>())) ?? 0
        let t = WorkoutTemplate(name: "Nouvelle routine", colorIndex: count, symbol: "dumbbell.fill")
        context.insert(t)
        try? context.save()
        newTemplate = t
    }
}

// MARK: - Weekly schedule

struct WeekScheduleView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]
    @AppStorage(Prefs.planName) private var planName = ""
    @AppStorage(Prefs.planGoal) private var planGoal = ""
    @State private var editingDay: Int?
    @State private var editingPlan = false

    private var today: Int { Calendar.current.component(.weekday, from: .now) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Button { editingPlan = true } label: {
                    Card {
                        HStack {
                            Image(systemName: "doc.text.fill").foregroundStyle(Theme.accent)
                            Text(planName.isEmpty ? "Mon programme" : planName).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "pencil").foregroundStyle(.secondary)
                        }
                        if !planGoal.isEmpty {
                            Text(planGoal).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        HStack(spacing: 8) {
                            Pill(text: "\(Stats.plannedPerWeek(templates: templates)) jours actifs", icon: "calendar")
                            Pill(text: "\(plannedSets) séries / sem.", icon: "square.stack.3d.up")
                        }
                    }
                }
                .buttonStyle(.plain)

                ForEach(Stats.weekOrder, id: \.self) { wd in
                    DayCard(weekday: wd, isToday: wd == today, templates: Stats.templates(for: wd, in: templates))
                        .onTapGesture { editingDay = wd }
                }

                Text("Touche un jour pour changer les routines ou la note. Les rappels de séance suivent ce planning.")
                    .font(.caption).foregroundStyle(.secondary).padding(.top, 4)
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .sheet(item: Binding(get: { editingDay.map { DayID(weekday: $0) } }, set: { editingDay = $0?.weekday })) { d in
            DayEditSheet(weekday: d.weekday)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $editingPlan) {
            PlanEditSheet().presentationDetents([.medium])
        }
    }

    private var plannedSets: Int {
        templates.reduce(0) { $0 + $1.weekdays.count * $1.items.reduce(0) { $0 + $1.targetSets } }
    }
}

struct DayID: Identifiable { let weekday: Int; var id: Int { weekday } }

struct DayCard: View {
    let weekday: Int
    let isToday: Bool
    let templates: [WorkoutTemplate]

    var body: some View {
        let note = UserDefaults.standard.string(forKey: Prefs.dayNote(weekday)) ?? ""
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 2) {
                Text(Stats.dayName(weekday, short: true).uppercased()).font(.caption.bold())
                    .foregroundStyle(isToday ? Theme.accent : .secondary)
                if isToday { Circle().fill(Theme.accent).frame(width: 5, height: 5) }
            }
            .frame(width: 38)
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 10) {
                if templates.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "moon.zzz.fill").foregroundStyle(.indigo)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Repos").font(.headline)
                            if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                } else {
                    ForEach(templates) { t in
                        HStack(spacing: 12) {
                            RoutineBadge(symbol: t.displaySymbol, colorIndex: t.colorIndex, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.name).font(.headline)
                                Text(t.sortedItems.map(\.exerciseName).joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                        }
                    }
                    if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(isToday ? Theme.accent.opacity(0.5) : Theme.stroke))
        .contentShape(Rectangle())
    }
}

struct DayEditSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]
    let weekday: Int
    @State private var note = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Routines du \(Stats.dayName(weekday).lowercased())") {
                    ForEach(templates) { t in
                        Button {
                            t.toggle(weekday)
                            try? context.save()
                        } label: {
                            HStack(spacing: 12) {
                                RoutineBadge(symbol: t.displaySymbol, colorIndex: t.colorIndex, size: 34)
                                Text(t.name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: t.weekdays.contains(weekday) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(t.weekdays.contains(weekday) ? Theme.accent : .secondary)
                                    .font(.title3)
                            }
                        }
                    }
                }
                Section("Note du jour") {
                    TextField("Ex : Repos — focus devoirs", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(Stats.dayName(weekday))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") {
                        UserDefaults.standard.set(note, forKey: Prefs.dayNote(weekday))
                        NotificationManager.shared.rescheduleAll(context: context)
                        dismiss()
                    }
                }
            }
            .onAppear { note = UserDefaults.standard.string(forKey: Prefs.dayNote(weekday)) ?? "" }
        }
    }
}

struct PlanEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.planName) private var planName = ""
    @AppStorage(Prefs.planGoal) private var planGoal = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom du programme", text: $planName)
                Section("Objectif") {
                    TextField("Objectif", text: $planGoal, axis: .vertical).lineLimit(2...5)
                }
            }
            .navigationTitle("Programme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}

// MARK: - Routines

struct RoutinesList: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]

    var body: some View {
        List {
            if templates.isEmpty {
                ContentUnavailableView("Aucune routine", systemImage: "list.bullet.rectangle", description: Text("Crée une routine avec le bouton +."))
                    .listRowBackground(Color.clear)
            }
            ForEach(templates) { t in
                NavigationLink {
                    TemplateEditView(template: t)
                } label: {
                    HStack(spacing: 14) {
                        RoutineBadge(symbol: t.displaySymbol, colorIndex: t.colorIndex, size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(t.name).font(.headline)
                            HStack(spacing: 6) {
                                let days = Stats.weekOrder.filter { t.weekdays.contains($0) }
                                if days.isEmpty {
                                    Text("Non planifiée").font(.caption).foregroundStyle(.secondary)
                                } else {
                                    ForEach(days, id: \.self) { d in
                                        Text(Stats.dayName(d, short: true)).font(.caption2.bold())
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Theme.routine(t.colorIndex).opacity(0.2), in: Capsule())
                                            .foregroundStyle(Theme.routine(t.colorIndex))
                                    }
                                }
                                Text("· \(t.items.count) exos").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.card)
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
        .screenBackground()
    }
}

struct TemplateEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Bindable var template: WorkoutTemplate
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @AppStorage(Prefs.defaultRest) private var defaultRest = 90
    @State private var showPicker = false
    @State private var editingItem: TemplateItem?

    static let symbols = ["dumbbell.fill", "figure.strengthtraining.traditional", "figure.strengthtraining.functional", "figure.rower",
                          "figure.core.training", "figure.step.training", "figure.basketball", "figure.run", "figure.boxing",
                          "figure.cross.training", "figure.arms.open", "flame.fill", "bolt.fill", "heart.fill"]

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    RoutineBadge(symbol: template.displaySymbol, colorIndex: template.colorIndex, size: 56)
                    VStack(alignment: .leading) {
                        TextField("Nom", text: $template.name).font(.title3.bold())
                        TextField("Sous-titre (ex : Poids, 20 min…)", text: $template.notes).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Theme.routineColors.indices, id: \.self) { i in
                            Circle().fill(Theme.routineColors[i]).frame(width: 30, height: 30)
                                .overlay(Circle().stroke(.white, lineWidth: template.colorIndex == i ? 2.5 : 0))
                                .onTapGesture { template.colorIndex = i }
                        }
                    }
                    .padding(.vertical, 4)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Self.symbols, id: \.self) { s in
                            Image(systemName: s)
                                .font(.headline)
                                .frame(width: 40, height: 40)
                                .background(template.displaySymbol == s ? Theme.routine(template.colorIndex).opacity(0.3) : Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { template.symbol = s }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .listRowBackground(Theme.card)

            Section("Jours") {
                HStack(spacing: 6) {
                    ForEach(Stats.weekOrder, id: \.self) { wd in
                        let on = template.weekdays.contains(wd)
                        Button {
                            template.toggle(wd)
                        } label: {
                            Text(Stats.dayName(wd, short: true))
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity).padding(.vertical, 9)
                                .background(on ? Theme.routine(template.colorIndex) : Theme.card2, in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(on ? Color.black : Color.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(template.sortedItems) { item in
                    Button { editingItem = item } label: {
                        TemplateItemRow(item: item)
                    }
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
                Text("\(template.items.reduce(0) { $0 + $1.targetSets }) séries au total. Touche un exercice pour régler séries, reps, charge, repos et superset.")
            }
            .listRowBackground(Theme.card)

            Section {
                Button {
                    try? context.save()
                    if sessions.contains(where: { $0.isActive }) { router.showWorkout = true }
                    else { _ = WorkoutFactory.start(template: template, context: context, history: sessions) }
                } label: {
                    Label("Lancer cette routine", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .screenBackground()
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView { picked in
                var order = (template.items.map(\.order).max() ?? -1) + 1
                for e in picked {
                    let cardio = e.tracking == .activity || e.tracking == .cardio
                    template.items.append(TemplateItem(order: order, exercise: e, sets: cardio ? 1 : 3, reps: cardio ? 30 : 10, rest: cardio ? 0 : defaultRest))
                    order += 1
                }
                try? context.save()
            }
        }
        .sheet(item: $editingItem) { item in
            TemplateItemEditSheet(item: item).presentationDetents([.large])
        }
        .onDisappear {
            try? context.save()
            NotificationManager.shared.rescheduleAll(context: context)
        }
    }
}

struct TemplateItemRow: View {
    let item: TemplateItem
    var body: some View {
        HStack(spacing: 12) {
            ExerciseIcon(name: item.exerciseName, muscle: item.muscle, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.exerciseName).font(.headline).foregroundStyle(.primary)
                    if item.supersetGroup > 0 {
                        Image(systemName: "link").font(.caption.bold()).foregroundStyle(Theme.accent)
                    }
                }
                HStack(spacing: 6) {
                    Text("\(item.targetSets) × \(item.repsText)")
                    if item.targetWeight > 0 { Text("· \(Fmt.kg(item.targetWeight))") }
                    if item.restSeconds > 0 { Text("· \(Fmt.clock(TimeInterval(item.restSeconds)))") }
                }
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                if !item.notes.isEmpty {
                    Text(item.notes).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

struct TemplateItemEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: TemplateItem

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        ExerciseIcon(name: item.exerciseName, muscle: item.muscle, size: 48)
                        VStack(alignment: .leading) {
                            Text(item.exerciseName).font(.headline)
                            Text(item.tracking.rawValue).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Objectif") {
                    Stepper(value: $item.targetSets, in: 1...12) {
                        row("Séries", "\(item.targetSets)")
                    }
                    Toggle("Maximum de reps", isOn: Binding(
                        get: { item.targetReps == 0 },
                        set: { item.targetReps = $0 ? 0 : 10; if $0 { item.repsMax = 0 } }
                    ))
                    if item.targetReps > 0 {
                        Stepper(value: $item.targetReps, in: 1...600, step: item.tracking == .time ? 5 : 1) {
                            row(item.repsMax > 0 ? "Min" : countName, "\(item.targetReps)")
                        }
                        Toggle("Fourchette (min–max)", isOn: Binding(
                            get: { item.repsMax > 0 },
                            set: { item.repsMax = $0 ? item.targetReps + 2 : 0 }
                        ))
                        if item.repsMax > 0 {
                            Stepper(value: $item.repsMax, in: (item.targetReps + 1)...600) {
                                row("Max", "\(item.repsMax)")
                            }
                        }
                    }
                    if item.tracking == .weight || item.tracking == .bodyweight {
                        HStack {
                            Text(item.tracking == .weight ? "Charge de départ" : "Lest")
                            Spacer()
                            TextField("0", value: $item.targetWeight, format: .number)
                                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70)
                            Text("kg").foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    Stepper(value: $item.restSeconds, in: 0...600, step: 15) {
                        row("Repos", item.restSeconds == 0 ? "aucun" : Fmt.clock(TimeInterval(item.restSeconds)))
                    }
                    Picker("Superset", selection: $item.supersetGroup) {
                        Text("Aucun").tag(0)
                        Text("A").tag(1)
                        Text("B").tag(2)
                        Text("C").tag(3)
                    }
                } footer: {
                    Text("Deux exercices avec la même lettre s'enchaînent sans repos. Le minuteur démarre après le dernier.")
                }
                Section("Note") {
                    TextField("Ex : ou lat pulldown, 3 s à la descente…", text: $item.notes, axis: .vertical)
                }
            }
            .navigationTitle("Réglages de l'exercice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }

    private var countName: String {
        switch item.tracking {
        case .time: return "Secondes"
        case .cardio, .activity: return "Minutes"
        default: return "Reps"
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).monospacedDigit().foregroundStyle(.secondary) }
    }
}
