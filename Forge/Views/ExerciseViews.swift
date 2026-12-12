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
            }
            ForEach(groups) { m in
                Section("\(m.rawValue) (\(filtered.filter { $0.muscle == m }.count))") {
                    ForEach(filtered.filter { $0.muscle == m }) { e in
                        NavigationLink {
                            ExerciseDetailView(exercise: e)
                        } label: {
                            HStack {
                                Image(systemName: m.icon).foregroundStyle(Theme.accent).frame(width: 26)
                                VStack(alignment: .leading) {
                                    Text(e.name)
                                    Text(e.equipmentRaw + (e.isCustom ? " · perso" : "")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if e.isFavorite { Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption) }
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button { e.isFavorite.toggle() } label: { Label("Favori", systemImage: "star") }.tint(.yellow)
                        }
                        .swipeActions(edge: .trailing) {
                            if e.isCustom {
                                Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Supprimer", systemImage: "trash") }
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Rechercher parmi \(exercises.count) exercices")
    }
}

struct ExerciseDetailView: View {
    @Bindable var exercise: Exercise
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == false }, sort: \WorkoutSession.startDate, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var metric = 0
    @State private var showEdit = false

    private var points: [ExercisePoint] { Stats.history(for: exercise.uuid, sessions: sessions) }

    var body: some View {
        let pts = points
        let bestE1 = pts.map(\.e1RM).max() ?? 0
        let bestW = pts.map(\.bestWeight).max() ?? 0
        let maxReps = sessions.flatMap { $0.exercises.filter { $0.exerciseID == exercise.uuid } }.flatMap(\.sets).filter { $0.isDone && !$0.isWarmup }.map(\.reps).max() ?? 0
        List {
            Section {
                HStack {
                    Label(exercise.muscleRaw, systemImage: exercise.muscle.icon)
                    Spacer()
                    Text(exercise.equipmentRaw).foregroundStyle(.secondary)
                }
                if !exercise.instructions.isEmpty {
                    Text(exercise.instructions).font(.subheadline)
                }
            }
            Section("Records") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    if exercise.isCardio {
                        StatCard(title: "Plus longue distance", value: "\(Fmt.num(bestW)) km", icon: "map")
                        StatCard(title: "Séances", value: "\(pts.count)", icon: "calendar")
                    } else {
                        StatCard(title: "1RM estimé", value: Fmt.kg(bestE1), icon: "trophy.fill", tint: .yellow)
                        StatCard(title: "Charge max", value: Fmt.kg(bestW), icon: "scalemass")
                        StatCard(title: "Reps max", value: "\(maxReps)", icon: "repeat")
                        StatCard(title: "Séances", value: "\(pts.count)", icon: "calendar")
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            if pts.count >= 2 && !exercise.isCardio {
                Section("Progression") {
                    Picker("Mesure", selection: $metric) {
                        Text("1RM est.").tag(0)
                        Text("Charge").tag(1)
                        Text("Volume").tag(2)
                    }
                    .pickerStyle(.segmented)
                    Chart(pts) { p in
                        let v = metric == 0 ? p.e1RM : (metric == 1 ? p.bestWeight : p.volume)
                        LineMark(x: .value("Date", p.date), y: .value("Valeur", v))
                            .foregroundStyle(Theme.accent)
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("Date", p.date), y: .value("Valeur", v))
                            .foregroundStyle(Theme.accent2)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 200)
                }
            }
            Section("Historique") {
                let entries = sessions.compactMap { s in s.exercises.first(where: { $0.exerciseID == exercise.uuid }) }
                if entries.isEmpty {
                    Text("Pas encore fait.").foregroundStyle(.secondary)
                }
                ForEach(Array(entries.prefix(20))) { e in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.session.map { Fmt.date($0.startDate) } ?? "").font(.caption).foregroundStyle(.secondary)
                        Text(e.sortedSets.filter(\.isDone).map { "\(Fmt.num($0.weight))×\($0.reps)" }.joined(separator: "  "))
                            .font(.subheadline).monospacedDigit()
                    }
                }
            }
        }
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

struct ExerciseEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise?
    @State private var name = ""
    @State private var muscle: MuscleGroup = .chest
    @State private var equipment: Equipment = .barbell
    @State private var instructions = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom de l'exercice", text: $name)
                Picker("Muscle principal", selection: $muscle) {
                    ForEach(MuscleGroup.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("Matériel", selection: $equipment) {
                    ForEach(Equipment.allCases) { Text($0.rawValue).tag($0) }
                }
                Section("Consignes") {
                    TextField("Placement, tempo, conseils…", text: $instructions, axis: .vertical)
                        .lineLimit(3...8)
                }
                if muscle == .cardio {
                    Text("Pour le cardio : le champ « poids » sert à la distance (km) et « reps » à la durée (min).")
                        .font(.caption).foregroundStyle(.secondary)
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
            .onAppear {
                if let e = exercise {
                    name = e.name
                    muscle = e.muscle
                    equipment = e.equipment
                    instructions = e.instructions
                }
            }
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        if let e = exercise {
            e.name = n
            e.muscleRaw = muscle.rawValue
            e.equipmentRaw = equipment.rawValue
            e.instructions = instructions
        } else {
            context.insert(Exercise(name: n, muscle: muscle, equipment: equipment, instructions: instructions, isCustom: true))
        }
        try? context.save()
        dismiss()
    }
}
