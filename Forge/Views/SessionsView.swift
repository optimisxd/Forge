import SwiftUI
import SwiftData

/// Historique de toutes les séances, regroupées par semaine
struct HistoryList: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]

    private var grouped: [WeekGroup] {
        let finished = sessions.filter { !$0.isActive }
        let dict = Dictionary(grouping: finished) { Stats.startOfWeek($0.startDate) }
        return dict.keys.sorted(by: >).map { WeekGroup(week: $0, list: dict[$0] ?? []) }
    }

    var body: some View {
        VStack(spacing: 14) {
            if grouped.isEmpty {
                ContentUnavailableView("Aucune séance", systemImage: "dumbbell", description: Text("Tes séances terminées apparaîtront ici."))
                    .padding(.top, 40)
            }
            ForEach(grouped) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(Fmt.weekRange(group.week)).font(.subheadline.bold())
                        Spacer()
                        Text("\(group.list.count) séance\(group.list.count > 1 ? "s" : "") · \(Fmt.volume(group.list.reduce(0) { $0 + $1.volume }))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                    VStack(spacing: 0) {
                        ForEach(group.list) { s in
                            NavigationLink {
                                SessionDetailView(session: s)
                            } label: {
                                SessionRow(session: s)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    context.delete(s)
                                    try? context.save()
                                } label: { Label("Supprimer", systemImage: "trash") }
                            }
                            if s.id != group.list.last?.id { Divider().overlay(Theme.stroke).padding(.leading, 64) }
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
                }
            }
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
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]

    var body: some View {
        let t = templates.first { $0.uuid == session.templateID }
        HStack(spacing: 12) {
            RoutineBadge(symbol: t?.displaySymbol ?? "dumbbell.fill", colorIndex: t?.colorIndex ?? 0, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(session.name).font(.headline)
                    Spacer()
                    Text(Fmt.date(session.startDate, .dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    Label(Fmt.duration(session.duration), systemImage: "clock")
                    if session.volume > 0 { Label(Fmt.volume(session.volume), systemImage: "scalemass") }
                    Label("\(session.setCount)", systemImage: "square.stack.3d.up")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .contentShape(Rectangle())
    }
}

struct SessionDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == true }) private var active: [WorkoutSession]
    @Bindable var session: WorkoutSession
    @State private var confirmDelete = false
    @State private var editInfo = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(title: "Durée", value: Fmt.duration(session.duration), icon: "clock")
                    StatCard(title: "Volume", value: Fmt.volume(session.volume), icon: "scalemass")
                    StatCard(title: "Séries", value: "\(session.setCount)", icon: "square.stack.3d.up")
                    StatCard(title: "Reps", value: "\(session.repCount)", icon: "repeat")
                }
                if !session.notes.isEmpty {
                    Card {
                        SectionTitle(title: "Notes", icon: "note.text")
                        Text(session.notes).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                ForEach(session.sortedExercises) { e in
                    Card {
                        HStack(spacing: 12) {
                            ExerciseIcon(name: e.exerciseName, muscle: e.muscle, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.exerciseName).font(.headline)
                                if e.performance > 0 {
                                    Text("\(Stats.perfLabel(e.tracking)) : \(Stats.perfText(e.performance, e.tracking))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        FlowSets(sets: e.sortedSets, tracking: e.tracking)
                    }
                }
                Button {
                    if active.isEmpty { _ = WorkoutFactory.repeatSession(session, context: context) }
                } label: {
                    Label("Refaire cette séance", systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!active.isEmpty)
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Supprimer la séance", systemImage: "trash").foregroundStyle(Theme.bad)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("Modifier") { editInfo = true } }
        }
        .sheet(isPresented: $editInfo) {
            NavigationStack {
                Form {
                    TextField("Nom", text: $session.name)
                    DatePicker("Date", selection: $session.startDate)
                    TextField("Notes", text: $session.notes, axis: .vertical)
                }
                .navigationTitle("Séance")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { editInfo = false } } }
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("Supprimer cette séance ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                let s = session
                let ctx = context
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    ctx.delete(s)
                    try? ctx.save()
                }
            }
        }
    }
}

struct WorkoutSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @Query(sort: \BodyEntry.date, order: .reverse) private var bodyEntries: [BodyEntry]
    let session: WorkoutSession
    let history: [WorkoutSession]

    private var prs: [PRRecord] {
        let before = history.filter { !$0.isActive && $0.startDate < session.startDate && $0.uuid != session.uuid }
        var best: [UUID: Double] = [:]
        for s in before { for e in s.exercises { best[e.exerciseID] = max(best[e.exerciseID] ?? 0, e.performance) } }
        return session.sortedExercises.compactMap { e in
            let prev = best[e.exerciseID] ?? 0
            guard e.tracking != .activity, prev > 0, e.performance > prev else { return nil }
            let top = Stats.topSet(e)
            return PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, muscle: e.muscle, tracking: e.tracking, value: e.performance,
                            weight: top?.weight ?? 0, reps: top?.reps ?? 0, date: session.startDate, previous: prev)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 68)).foregroundStyle(Theme.gradient)
                        .padding(.top, 10)
                    Text("Séance terminée !").font(.largeTitle.bold())
                    Text(session.name).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        StatCard(title: "Durée", value: Fmt.duration(session.duration), icon: "clock")
                        StatCard(title: "Volume", value: Fmt.volume(session.volume), icon: "scalemass")
                        StatCard(title: "Séries", value: "\(session.setCount)", icon: "square.stack.3d.up")
                        StatCard(title: "Reps", value: "\(session.repCount)", icon: "repeat")
                        if heightCm > 0 {
                            let bw = bodyEntries.first { $0.weight != nil }?.weight ?? 75
                            let j = Mechanics.work(session, heightCm: heightCm, bodyweight: bw)
                            StatCard(title: "Travail", value: "\(Fmt.num(j / 1000, digits: 1)) kJ", subtitle: "ajusté à ta taille", icon: "ruler.fill", tint: .purple)
                            StatCard(title: "Énergie", value: "≈ \(Fmt.num(Mechanics.kcal(fromJoules: j), digits: 0)) kcal", subtitle: "travail musculaire", icon: "flame.fill", tint: .orange)
                        }
                    }
                    if !prs.isEmpty {
                        Card {
                            SectionTitle(title: "Nouveaux records 🔥", icon: "trophy.fill")
                            ForEach(prs) { pr in
                                HStack(spacing: 12) {
                                    ExerciseIcon(name: pr.name, muscle: pr.muscle, size: 34)
                                    Text(pr.name).font(.subheadline.bold())
                                    Spacer()
                                    Text(Stats.perfText(pr.value, pr.tracking)).bold().monospacedDigit()
                                    DeltaLabel(value: pr.value - pr.previous, unit: pr.tracking == .weight ? "kg" : "")
                                }
                            }
                        }
                    }
                    Button("Fermer") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                }
                .padding()
            }
            .screenBackground()
        }
        .onAppear { haptic() }
    }
}
