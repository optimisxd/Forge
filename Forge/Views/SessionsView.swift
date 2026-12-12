import SwiftUI
import SwiftData

struct SessionsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]

    private var finished: [WorkoutSession] { sessions.filter { !$0.isActive } }
    private var hasActive: Bool { sessions.contains { $0.isActive } }

    private var grouped: [WeekGroup] {
        let dict = Dictionary(grouping: finished) { Stats.startOfWeek($0.startDate) }
        return dict.keys.sorted(by: >).map { WeekGroup(week: $0, list: dict[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                if hasActive {
                    Section {
                        ActiveSessionBanner()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                Section("Démarrer") {
                    Button {
                        start(nil)
                    } label: {
                        Label("Séance libre", systemImage: "plus.circle.fill")
                    }
                    ForEach(templates) { t in
                        Button {
                            start(t)
                        } label: {
                            HStack {
                                Label(t.name, systemImage: "play.fill")
                                Spacer()
                                Text(t.weekdays.isEmpty ? "" : Stats.weekOrder.filter { t.weekdays.contains($0) }.map { Stats.dayName($0, short: true) }.joined(separator: " "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if finished.isEmpty {
                    Section {
                        ContentUnavailableView("Aucune séance", systemImage: "dumbbell", description: Text("Lance ta première séance pour commencer à suivre ta progression."))
                    }
                }
                ForEach(grouped) { group in
                    let list = group.list
                    Section {
                        ForEach(list) { s in
                            NavigationLink {
                                SessionDetailView(session: s)
                            } label: {
                                SessionRow(session: s)
                            }
                        }
                        .onDelete { idx in
                            for i in idx { context.delete(list[i]) }
                            try? context.save()
                        }
                    } header: {
                        HStack {
                            Text(Fmt.weekRange(group.week))
                            Spacer()
                            Text("\(list.count) séance\(list.count > 1 ? "s" : "") · \(Fmt.volume(list.reduce(0) { $0 + $1.volume }))")
                        }
                    }
                }
            }
            .navigationTitle("Séances")
        }
    }

    private func start(_ t: WorkoutTemplate?) {
        if hasActive {
            router.showWorkout = true
        } else {
            _ = WorkoutFactory.start(template: t, context: context, history: sessions)
        }
    }
}

struct WeekGroup: Identifiable {
    let week: Date
    let list: [WorkoutSession]
    var id: Date { week }
}

struct SessionRow: View {
    let session: WorkoutSession
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(session.name).font(.headline)
                Spacer()
                Text(Fmt.date(session.startDate, .dateTime.weekday(.abbreviated).day().month(.abbreviated))).font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Label(Fmt.duration(session.duration), systemImage: "clock")
                Label(Fmt.volume(session.volume), systemImage: "scalemass")
                Label("\(session.setCount) séries", systemImage: "square.stack.3d.up")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct SessionDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == true }) private var active: [WorkoutSession]
    @Bindable var session: WorkoutSession
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section {
                HStack {
                    StatCard(title: "Durée", value: Fmt.duration(session.duration), icon: "clock")
                    StatCard(title: "Volume", value: Fmt.volume(session.volume), icon: "scalemass")
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                HStack {
                    StatCard(title: "Séries", value: "\(session.setCount)", icon: "square.stack.3d.up")
                    StatCard(title: "Reps", value: "\(session.repCount)", icon: "repeat")
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section("Infos") {
                TextField("Nom", text: $session.name)
                DatePicker("Date", selection: $session.startDate)
                TextField("Notes", text: $session.notes, axis: .vertical)
            }
            ForEach(session.sortedExercises) { e in
                Section {
                    ForEach(Array(e.sortedSets.enumerated()), id: \.element.id) { i, set in
                        HStack {
                            Text(set.isWarmup ? "É" : "\(i + 1)").frame(width: 24).foregroundStyle(set.isWarmup ? .yellow : .secondary)
                            if e.isCardio {
                                Text("\(Fmt.num(set.weight)) km · \(set.reps) min")
                            } else {
                                Text("\(Fmt.num(set.weight)) kg × \(set.reps)")
                            }
                            Spacer()
                            if !e.isCardio && !set.isWarmup {
                                Text("1RM≈ \(Fmt.num(Stats.e1RM(weight: set.weight, reps: set.reps), digits: 0))").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .monospacedDigit()
                    }
                } header: {
                    HStack {
                        Text(e.exerciseName)
                        Spacer()
                        Text(e.muscleRaw)
                    }
                }
            }
            Section {
                Button {
                    if active.isEmpty {
                        _ = WorkoutFactory.repeatSession(session, context: context)
                    }
                } label: {
                    Label("Refaire cette séance", systemImage: "arrow.clockwise")
                }
                .disabled(!active.isEmpty)
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Supprimer la séance", systemImage: "trash")
                }
            }
        }
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Supprimer cette séance ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                context.delete(session)
                try? context.save()
                dismiss()
            }
        }
    }
}

struct WorkoutSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    let session: WorkoutSession
    let history: [WorkoutSession]

    private var prs: [PRRecord] {
        let before = history.filter { !$0.isActive && $0.startDate < session.startDate && $0.uuid != session.uuid }
        var best: [UUID: Double] = [:]
        for s in before { for e in s.exercises where !e.isCardio { best[e.exerciseID] = max(best[e.exerciseID] ?? 0, e.bestE1RM) } }
        return session.sortedExercises.compactMap { e in
            let prev = best[e.exerciseID] ?? 0
            guard !e.isCardio, prev > 0, e.bestE1RM > prev,
                  let set = e.sets.filter({ $0.isDone && !$0.isWarmup }).max(by: { Stats.e1RM(weight: $0.weight, reps: $0.reps) < Stats.e1RM(weight: $1.weight, reps: $1.reps) }) else { return nil }
            return PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, e1RM: e.bestE1RM, weight: set.weight, reps: set.reps, date: session.startDate, previous: prev)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 64)).foregroundStyle(Theme.gradient)
                    Text("Séance terminée !").font(.largeTitle.bold())
                    Text(session.name).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        StatCard(title: "Durée", value: Fmt.duration(session.duration), icon: "clock")
                        StatCard(title: "Volume", value: Fmt.volume(session.volume), icon: "scalemass")
                        StatCard(title: "Séries", value: "\(session.setCount)", icon: "square.stack.3d.up")
                        StatCard(title: "Reps", value: "\(session.repCount)", icon: "repeat")
                    }
                    if !prs.isEmpty {
                        Card {
                            Label("Nouveaux records 🔥", systemImage: "trophy.fill").foregroundStyle(.yellow).font(.headline)
                            ForEach(prs) { pr in
                                HStack {
                                    Text(pr.name)
                                    Spacer()
                                    Text("\(Fmt.num(pr.weight)) × \(pr.reps)").bold()
                                    DeltaLabel(value: pr.e1RM - pr.previous, unit: "kg")
                                }
                                .font(.subheadline)
                            }
                        }
                    }
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
            }
        }
        .onAppear { haptic() }
    }
}
