import SwiftUI
import SwiftData
import Charts

struct ExerciseLibraryList: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var search = ""
    @State private var muscle: MuscleGroup?
    @State private var favoritesOnly = false

    private var filtered: [Exercise] {
        exercises.filter { e in
            (muscle == nil || e.muscle == muscle) &&
            (!favoritesOnly || e.isFavorite) &&
            (search.isEmpty || e.name.localizedStandardContains(search))
        }
    }

    private var groups: [MuscleGroup] {
        MuscleGroup.allCases.filter { m in filtered.contains { $0.muscle == m } }
    }

    var body: some View {
        List {
            Section {
                MuscleFilterBar(selection: $muscle)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                Toggle(isOn: $favoritesOnly) { Label("Favoris uniquement", systemImage: "star.fill") }
                    .listRowBackground(Theme.card)
            }
            ForEach(groups) { m in
                Section {
                    ForEach(filtered.filter { $0.muscle == m }) { e in
                        NavigationLink {
                            ExerciseDetailView(exercise: e)
                        } label: {
                            HStack(spacing: 12) {
                                ExerciseIcon(name: e.name, muscle: e.muscle, size: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.name)
                                    Text(e.equipmentRaw + (e.isCustom ? " · perso" : "")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if e.isFavorite { Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption) }
                            }
                        }
                        .listRowBackground(Theme.card)
                        .swipeActions(edge: .leading) {
                            Button { e.isFavorite.toggle() } label: { Label("Favori", systemImage: "star") }.tint(.yellow)
                        }
                        .swipeActions(edge: .trailing) {
                            if e.isCustom {
                                Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Supprimer", systemImage: "trash") }
                            }
                        }
                    }
                } header: {
                    HStack(spacing: 6) {
                        Circle().fill(Theme.muscle(m)).frame(width: 8, height: 8)
                        Text("\(m.rawValue) · \(filtered.filter { $0.muscle == m }.count)")
                    }
                }
            }
        }
        .screenBackground()
        .searchable(text: $search, prompt: "Rechercher parmi \(exercises.count) exercices")
    }
}

struct ExerciseDetailView: View {
    @Bindable var exercise: Exercise
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == false }, sort: \WorkoutSession.startDate, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var metric = 0
    @State private var showEdit = false

    var body: some View {
        let tracking = exercise.tracking
        let pts = Stats.history(for: exercise.uuid, sessions: sessions)
        let entries = sessions.compactMap { s in s.exercises.first(where: { $0.exerciseID == exercise.uuid && !$0.working.isEmpty }) }
        let best = pts.map(\.performance).max() ?? 0
        let bestW = pts.map(\.bestWeight).max() ?? 0
        let maxReps = entries.map(\.bestReps).max() ?? 0
        let first = pts.first?.performance ?? 0
        let last = pts.last?.performance ?? 0

        ScrollView {
            VStack(spacing: 14) {
                Card {
                    HStack(spacing: 14) {
                        ExerciseIcon(name: exercise.name, muscle: exercise.muscle, size: 60)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(exercise.name).font(.title2.bold())
                            HStack(spacing: 6) {
                                Pill(text: exercise.muscleRaw, color: Theme.muscle(exercise.muscle).opacity(0.2), textColor: Theme.muscle(exercise.muscle))
                                Pill(text: exercise.equipmentRaw)
                            }
                        }
                    }
                    if !exercise.instructions.isEmpty {
                        Text(exercise.instructions).font(.subheadline).foregroundStyle(.secondary)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(title: "Record · \(Stats.perfLabel(tracking))", value: best > 0 ? Stats.perfText(best, tracking) : "—", icon: "trophy.fill", tint: .yellow)
                    StatCard(title: "Progression totale", value: pts.count >= 2 && first > 0 ? Fmt.signed((last - first) / first * 100, unit: "%", digits: 0) : "—",
                             subtitle: pts.count >= 2 ? "depuis \(Fmt.shortDate(pts[0].date))" : nil, icon: "chart.line.uptrend.xyaxis", tint: Theme.good)
                    if tracking == .weight {
                        StatCard(title: "Charge max", value: Fmt.kg(bestW), icon: "scalemass")
                    }
                    if tracking == .weight || tracking == .bodyweight {
                        StatCard(title: "Reps max", value: "\(maxReps)", icon: "repeat")
                    }
                    StatCard(title: "Séances", value: "\(pts.count)", subtitle: pts.last.map { "dernière " + Fmt.relative($0.date) }, icon: "calendar")
                }

                if pts.count >= 2 {
                    Card {
                        SectionTitle(title: "Courbe", icon: "chart.xyaxis.line")
                        if tracking == .weight {
                            Picker("Mesure", selection: $metric) {
                                Text("1RM est.").tag(0)
                                Text("Charge").tag(1)
                                Text("Volume").tag(2)
                            }
                            .pickerStyle(.segmented)
                        }
                        Chart(pts) { p in
                            let v = tracking != .weight ? p.performance : (metric == 0 ? p.performance : (metric == 1 ? p.bestWeight : p.volume))
                            AreaMark(x: .value("Date", p.date), y: .value("Valeur", v))
                                .foregroundStyle(LinearGradient(colors: [Theme.muscle(exercise.muscle).opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                                .interpolationMethod(.catmullRom)
                            LineMark(x: .value("Date", p.date), y: .value("Valeur", v))
                                .foregroundStyle(Theme.muscle(exercise.muscle))
                                .interpolationMethod(.catmullRom)
                                .lineStyle(StrokeStyle(lineWidth: 2.5))
                            PointMark(x: .value("Date", p.date), y: .value("Valeur", v))
                                .foregroundStyle(Theme.muscle(exercise.muscle))
                                .symbolSize(30)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 210)
                    }
                }

                Card {
                    SectionTitle(title: "Historique", icon: "clock.arrow.circlepath")
                    if entries.isEmpty {
                        Text("Pas encore fait.").foregroundStyle(.secondary)
                    }
                    ForEach(Array(entries.prefix(15))) { e in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(e.session.map { Fmt.date($0.startDate) } ?? "").font(.caption.bold()).foregroundStyle(.secondary)
                                Spacer()
                                if e.performance > 0 {
                                    Text(Stats.perfText(e.performance, tracking)).font(.caption.bold()).foregroundStyle(Theme.accent)
                                }
                            }
                            FlowSets(sets: e.sortedSets.filter(\.isDone), tracking: tracking)
                        }
                        if e.id != entries.prefix(15).last?.id { Divider().overlay(Theme.stroke) }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { exercise.isFavorite.toggle() } label: {
                    Image(systemName: exercise.isFavorite ? "star.fill" : "star")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifier") { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) { ExerciseEditView(exercise: exercise) }
    }
}

/// Séries affichées en petites pastilles
struct FlowSets: View {
    let sets: [SetEntry]
    let tracking: Tracking
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(sets) { s in
                    Text(Stats.setText(s, tracking))
                        .font(.caption.monospacedDigit().bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(s.isWarmup ? Color.yellow.opacity(0.15) : Theme.card2, in: Capsule())
                        .foregroundStyle(s.isWarmup ? .yellow : .primary)
                }
            }
        }
    }
}

struct ExerciseEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise?
    @State private var name = ""
    @State private var muscle: MuscleGroup = .chest
    @State private var equipment: Equipment = .barbell
    @State private var tracking: Tracking = .weight
    @State private var autoTracking = true
    @State private var instructions = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        ExerciseIcon(name: name, muscle: muscle, size: 48)
                        TextField("Nom de l'exercice", text: $name).font(.headline)
                    }
                }
                Section {
                    Picker("Muscle principal", selection: $muscle) {
                        ForEach(MuscleGroup.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Matériel", selection: $equipment) {
                        ForEach(Equipment.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Mesure", selection: Binding(get: { tracking }, set: { tracking = $0; autoTracking = false })) {
                        ForEach(Tracking.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section("Consignes") {
                    TextField("Placement, tempo, conseils…", text: $instructions, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle(exercise == nil ? "Nouvel exercice" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: name) { updateAuto() }
            .onChange(of: muscle) { updateAuto() }
            .onChange(of: equipment) { updateAuto() }
            .onAppear {
                if let e = exercise {
                    name = e.name
                    muscle = e.muscle
                    equipment = e.equipment
                    tracking = e.tracking
                    autoTracking = e.trackingRaw.isEmpty
                    instructions = e.instructions
                }
            }
        }
    }

    private func updateAuto() {
        guard autoTracking else { return }
        tracking = Tracking.infer(name: name, muscleRaw: muscle.rawValue, equipmentRaw: equipment.rawValue)
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if let e = exercise {
            e.name = n
            e.muscleRaw = muscle.rawValue
            e.equipmentRaw = equipment.rawValue
            e.instructions = instructions
            e.trackingRaw = autoTracking ? "" : tracking.rawValue
        } else {
            context.insert(Exercise(name: n, muscle: muscle, equipment: equipment, instructions: instructions, isCustom: true, tracking: autoTracking ? nil : tracking))
        }
        try? context.save()
        dismiss()
    }
}
