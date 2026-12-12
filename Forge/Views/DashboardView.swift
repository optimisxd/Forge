import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @Query(sort: \BodyEntry.date, order: .reverse) private var body_: [BodyEntry]
    @AppStorage(Prefs.name) private var name = ""
    @AppStorage(Prefs.goalWeight) private var goalWeight = 0.0
    @State private var showSettings = false
    @State private var showBodyEntry = false

    private var today: Int { Calendar.current.component(.weekday, from: .now) }
    private var hasActive: Bool { sessions.contains { $0.isActive } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ActiveSessionBanner()
                    todayCard
                    weekCard
                    HStack(spacing: 12) {
                        weightCard
                        StatCard(title: "Série", value: "\(Stats.weekStreak(sessions: sessions)) sem.", subtitle: "semaines d'affilée", icon: "flame.fill", tint: .orange)
                    }
                    nextDaysCard
                    recentPRCard
                    quickActions
                }
                .padding()
            }
            .background(Color.black)
            .navigationTitle(name.isEmpty ? "Forge" : "Salut \(name)")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape.fill") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showBodyEntry) { BodyEntryEditView(entry: nil) }
        }
    }

    // MARK: Cards

    private var todayCard: some View {
        let todays = Stats.templates(for: today, in: templates)
        let doneToday = sessions.contains { !$0.isActive && Calendar.current.isDateInToday($0.startDate) }
        return Card {
            HStack {
                Text("Aujourd'hui · \(Stats.dayName(today))").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if doneToday {
                    Label("Fait", systemImage: "checkmark.seal.fill").font(.caption.bold()).foregroundStyle(Theme.good)
                }
            }
            if todays.isEmpty {
                Text("Jour de repos 😴").font(.title2.bold())
                Text("Récupère bien. Tu peux quand même lancer une séance libre.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(todays) { t in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.title2.bold())
                            Text("\(t.items.count) exercices · \(t.items.reduce(0) { $0 + $1.targetSets }) séries")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            if !hasActive {
                                _ = WorkoutFactory.start(template: t, context: context, history: sessions)
                            } else {
                                router.showWorkout = true
                            }
                        } label: {
                            Label("Go", systemImage: "play.fill").font(.headline).foregroundStyle(.black)
                                .padding(.horizontal, 18).padding(.vertical, 10)
                                .background(Theme.gradient, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var weekCard: some View {
        let report = Stats.report(weekStart: Stats.startOfWeek(.now), sessions: sessions, body: body_, planned: Stats.plannedPerWeek(templates: templates))
        let lastStart = Stats.calendar.date(byAdding: .weekOfYear, value: -1, to: report.start) ?? report.start
        let last = Stats.report(weekStart: lastStart, sessions: sessions, body: body_, planned: 0)
        let progress = report.planned > 0 ? min(1, Double(report.sessions.count) / Double(report.planned)) : 0
        return Card {
            Text("Cette semaine").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Theme.card2, lineWidth: 10)
                    Circle().trim(from: 0, to: progress)
                        .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(report.sessions.count)").font(.title.bold())
                        Text("/ \(report.planned)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Volume").foregroundStyle(.secondary)
                        Spacer()
                        Text(Fmt.volume(report.volume)).bold()
                    }
                    if last.volume > 0 {
                        HStack {
                            Text("vs sem. dernière").foregroundStyle(.secondary)
                            Spacer()
                            DeltaLabel(value: (report.volume - last.volume) / last.volume * 100, unit: "%")
                        }
                    }
                    HStack {
                        Text("Séries").foregroundStyle(.secondary)
                        Spacer()
                        Text("\(report.sets)").bold()
                    }
                    HStack {
                        Text("Temps").foregroundStyle(.secondary)
                        Spacer()
                        Text(Fmt.duration(report.duration)).bold()
                    }
                }
                .font(.subheadline)
            }
            Button { router.tab = .report } label: {
                Text("Voir le bilan complet →").font(.subheadline.bold())
            }
        }
    }

    private var weightCard: some View {
        let weights = body_.filter { $0.weight != nil }
        let last = weights.first?.weight
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        let old = weights.first { $0.date <= monthAgo }?.weight ?? weights.last?.weight
        var sub = "Aucune pesée"
        if let last, let old, weights.count > 1 { sub = "\(Fmt.signed(last - old, unit: "kg")) / 30 j" }
        if goalWeight > 0 { sub += " · obj. \(Fmt.num(goalWeight))" }
        return Button { showBodyEntry = true } label: {
            StatCard(title: "Poids", value: last.map { Fmt.kg($0) } ?? "—", subtitle: sub, icon: "scalemass.fill", tint: .cyan)
        }
        .buttonStyle(.plain)
    }

    private var nextDaysCard: some View {
        Card {
            Text("Les 7 prochains jours").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { offset in
                    let date = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
                    let wd = Calendar.current.component(.weekday, from: date)
                    let t = Stats.templates(for: wd, in: templates)
                    VStack(spacing: 6) {
                        Text(Stats.dayName(wd, short: true)).font(.caption2).foregroundStyle(.secondary)
                        Circle()
                            .fill(t.isEmpty ? AnyShapeStyle(Theme.card2) : AnyShapeStyle(Theme.gradient))
                            .frame(width: 30, height: 30)
                            .overlay(Text(t.first.map { String($0.name.prefix(1)) } ?? "–").font(.caption.bold()).foregroundStyle(t.isEmpty ? Color.secondary : Color.black))
                            .overlay(Circle().stroke(offset == 0 ? Color.white : Color.clear, lineWidth: 1.5))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private var recentPRCard: some View {
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        let prs = recentPRs(since: monthAgo)
        if !prs.isEmpty {
            Card {
                Label("Records des 30 derniers jours", systemImage: "trophy.fill").font(.caption).foregroundStyle(.yellow)
                ForEach(prs.prefix(5)) { pr in
                    HStack {
                        Text(pr.name).lineLimit(1)
                        Spacer()
                        Text("\(Fmt.num(pr.weight)) × \(pr.reps)").bold().monospacedDigit()
                        Text("(\(Fmt.num(pr.e1RM, digits: 0)))").font(.caption).foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            Button {
                if hasActive { router.showWorkout = true }
                else { _ = WorkoutFactory.start(template: nil, context: context, history: sessions) }
            } label: {
                Label("Séance libre", systemImage: "plus.circle.fill").frame(maxWidth: .infinity).padding().background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }
            Button { showBodyEntry = true } label: {
                Label("Pesée", systemImage: "scalemass").frame(maxWidth: .infinity).padding().background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .font(.subheadline.bold())
        .buttonStyle(.plain)
    }

    private func recentPRs(since: Date) -> [PRRecord] {
        var result: [PRRecord] = []
        var best: [UUID: Double] = [:]
        for s in sessions.filter({ !$0.isActive }).sorted(by: { $0.startDate < $1.startDate }) {
            for e in s.exercises where !e.isCardio {
                let v = e.bestE1RM
                let prev = best[e.exerciseID] ?? 0
                if v > prev {
                    if prev > 0 && s.startDate >= since, let set = e.sets.filter({ $0.isDone && !$0.isWarmup }).max(by: { Stats.e1RM(weight: $0.weight, reps: $0.reps) < Stats.e1RM(weight: $1.weight, reps: $1.reps) }) {
                        result.append(PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, e1RM: v, weight: set.weight, reps: set.reps, date: s.startDate, previous: prev))
                    }
                    best[e.exerciseID] = v
                }
            }
        }
        return result.sorted { $0.date > $1.date }
    }
}
