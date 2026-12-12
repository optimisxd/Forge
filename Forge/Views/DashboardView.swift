import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.colorIndex) private var templates: [WorkoutTemplate]
    @Query(sort: \BodyEntry.date, order: .reverse) private var bodyEntries: [BodyEntry]
    @Query private var photos: [ProgressPhoto]
    @AppStorage(Prefs.name) private var name = ""
    @AppStorage(Prefs.goalWeight) private var goalWeight = 0.0
    @AppStorage(Prefs.planName) private var planName = ""
    @State private var showSettings = false
    @State private var showBodyEntry = false

    private var today: Int { Calendar.current.component(.weekday, from: .now) }
    private var hasActive: Bool { sessions.contains { $0.isActive } }
    private var finished: [WorkoutSession] { sessions.filter { !$0.isActive } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header
                    ActiveSessionBanner()
                    todayCard
                    weekStrip
                    coachCard
                    levelLink
                    HStack(spacing: 12) {
                        weightCard
                        streakCard
                    }
                    lastSessionCard
                    recentPRCard
                    SectionTitle(title: "Outils Pro", icon: "wrench.and.screwdriver.fill")
                        .padding(.top, 4)
                    ToolsGrid()
                    HStack(spacing: 12) {
                        Button { startFree() } label: { Label("Séance libre", systemImage: "plus") }
                            .buttonStyle(SecondaryButtonStyle())
                        Button { showBodyEntry = true } label: { Label("Pesée", systemImage: "scalemass") }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showBodyEntry) { BodyEntryEditView(entry: nil) }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Fmt.date(.now, .dateTime.weekday(.wide).day().month(.wide)).capitalized)
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(name.isEmpty ? "Forge" : "Salut \(name)")
                    .font(.largeTitle.bold())
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 42, height: 42)
                    .background(Theme.card, in: Circle())
            }
        }
        .padding(.top, 8)
    }

    // MARK: Today

    private var todayCard: some View {
        let todays = Stats.templates(for: today, in: templates)
        let doneToday = finished.contains { Calendar.current.isDateInToday($0.startDate) }
        let note = UserDefaults.standard.string(forKey: Prefs.dayNote(today)) ?? ""
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("AUJOURD'HUI").font(.caption.bold()).foregroundStyle(.secondary).tracking(1)
                Spacer()
                if doneToday {
                    Pill(text: "Fait", color: Theme.good.opacity(0.18), textColor: Theme.good, icon: "checkmark")
                }
            }
            if todays.isEmpty {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.card2)
                        .frame(width: 56, height: 56)
                        .overlay(Image(systemName: "moon.zzz.fill").font(.title2).foregroundStyle(.indigo))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Repos").font(.title2.bold())
                        Text(note.isEmpty ? "Récupère bien. Les muscles grandissent pendant le repos." : note)
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } else {
                ForEach(todays) { t in
                    TodayRoutineRow(template: t) { start(t) }
                }
            }
        }
        .padding(18)
        .background {
            ZStack {
                Theme.card
                if let first = todays.first {
                    LinearGradient(colors: [Theme.routine(first.colorIndex).opacity(0.22), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.stroke))
    }

    // MARK: Week

    private var weekStrip: some View {
        let start = Stats.startOfWeek(.now)
        let cal = Stats.calendar
        let report = Stats.report(weekStart: start, sessions: sessions, body: bodyEntries, planned: Stats.plannedPerWeek(templates: templates))
        let doneDays = Set(report.sessions.map { cal.component(.weekday, from: $0.startDate) })
        return Card {
            HStack {
                Text(planName.isEmpty ? "Cette semaine" : planName).font(.headline).lineLimit(1)
                Spacer()
                Text("\(report.sessions.count)/\(report.planned)").font(.headline).monospacedDigit().foregroundStyle(Theme.accent)
            }
            HStack(spacing: 6) {
                ForEach(Stats.weekOrder, id: \.self) { wd in
                    let t = Stats.templates(for: wd, in: templates).first
                    let isToday = wd == today
                    let done = doneDays.contains(wd)
                    VStack(spacing: 6) {
                        Text(Stats.dayName(wd, short: true)).font(.caption2.bold()).foregroundStyle(isToday ? .primary : .secondary)
                        ZStack {
                            Circle()
                                .fill(done ? AnyShapeStyle(Theme.good) : (t != nil ? AnyShapeStyle(Theme.routine(t!.colorIndex).opacity(0.22)) : AnyShapeStyle(Theme.card2)))
                            if done {
                                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.black)
                            } else if let t {
                                Image(systemName: t.displaySymbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.routine(t.colorIndex))
                            } else {
                                Image(systemName: "moon.zzz").font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(isToday ? Color.white.opacity(0.8) : .clear, lineWidth: 1.5))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Divider().overlay(Theme.stroke)
            HStack {
                miniMetric("Volume", Fmt.volume(report.volume))
                miniMetric("Séries", "\(report.sets)")
                miniMetric("Temps", Fmt.duration(report.duration))
                miniMetric("Records", "\(report.prs.count)")
            }
        }
    }

    private func miniMetric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Coach & niveau

    @ViewBuilder
    private var coachCard: some View {
        if let advice = Trends.deloadAdvice(sessions: sessions) {
            Card {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "sparkles").font(.title3).foregroundStyle(Theme.accent2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Conseil du coach").font(.headline)
                        Text(advice).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var levelLink: some View {
        let ach = Gamification.achievements(sessions: sessions, body: bodyEntries, photos: photos.count, templates: templates)
        let level = Gamification.level(sessions: sessions, achievements: ach)
        return NavigationLink {
            AchievementsView()
        } label: {
            LevelCard(level: level, unlockedCount: ach.filter(\.unlocked).count, total: ach.count)
        }
        .buttonStyle(.plain)
    }

    // MARK: Small cards

    private var weightCard: some View {
        let weights = bodyEntries.filter { $0.weight != nil }
        let last = weights.first?.weight
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        let old = weights.first { $0.date <= monthAgo }?.weight ?? weights.last?.weight
        var sub = "Touche pour te peser"
        if let last, let old, weights.count > 1 { sub = "\(Fmt.signed(last - old, unit: "kg")) sur 30 j" }
        if goalWeight > 0 { sub += " · obj. \(Fmt.num(goalWeight))" }
        return Button { showBodyEntry = true } label: {
            StatCard(title: "Poids", value: last.map { Fmt.kg($0) } ?? "—", subtitle: sub, icon: "scalemass.fill", tint: .cyan)
        }
        .buttonStyle(.plain)
    }

    private var streakCard: some View {
        let streak = Stats.weekStreak(sessions: sessions)
        return Button { router.tab = .progress } label: {
            StatCard(title: "Régularité", value: "\(streak) sem.", subtitle: streak > 0 ? "d'affilée avec ≥ 1 séance" : "Lance ta série", icon: "flame.fill", tint: .orange)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var lastSessionCard: some View {
        if let last = finished.first {
            NavigationLink {
                SessionDetailView(session: last)
            } label: {
                Card {
                    SectionTitle(title: "Dernière séance", icon: "clock.arrow.circlepath", trailing: Fmt.relative(last.startDate))
                    HStack(spacing: 12) {
                        Text(last.name).font(.title3.bold()).foregroundStyle(.primary)
                        Spacer()
                        Pill(text: Fmt.duration(last.duration), icon: "clock")
                        Pill(text: "\(last.setCount) séries", icon: "square.stack.3d.up")
                    }
                    HStack(spacing: -8) {
                        ForEach(last.sortedExercises.prefix(6)) { e in
                            ExerciseIcon(name: e.exerciseName, muscle: e.muscle, size: 34)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 11))
                        }
                        if last.exercises.count > 6 {
                            Text("+\(last.exercises.count - 6)").font(.caption.bold()).padding(.leading, 14).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var recentPRCard: some View {
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        let prs = Stats.prTimeline(sessions: sessions).filter { $0.date >= monthAgo }.reversed()
        if !prs.isEmpty {
            Card {
                SectionTitle(title: "Records récents", icon: "trophy.fill", trailing: "30 jours")
                ForEach(Array(prs.prefix(4))) { pr in
                    HStack(spacing: 12) {
                        ExerciseIcon(name: pr.name, muscle: pr.muscle, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pr.name).font(.subheadline.bold()).lineLimit(1)
                            Text(Fmt.relative(pr.date)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Stats.perfText(pr.value, pr.tracking)).font(.subheadline.bold()).monospacedDigit()
                            DeltaLabel(value: pr.value - pr.previous, unit: pr.tracking == .weight ? "kg" : "")
                        }
                    }
                }
            }
        }
    }

    // MARK: Actions

    private func start(_ t: WorkoutTemplate) {
        if hasActive { router.showWorkout = true }
        else { _ = WorkoutFactory.start(template: t, context: context, history: sessions) }
    }

    private func startFree() {
        if hasActive { router.showWorkout = true }
        else { _ = WorkoutFactory.start(template: nil, context: context, history: sessions) }
    }
}

struct TodayRoutineRow: View {
    let template: WorkoutTemplate
    var onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                RoutineBadge(symbol: template.displaySymbol, colorIndex: template.colorIndex, size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(template.name).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.8)
                    Text("\(template.items.count) exercice\(template.items.count > 1 ? "s" : "") · \(template.items.reduce(0) { $0 + $1.targetSets }) séries\(template.notes.isEmpty ? "" : " · " + template.notes)")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(template.sortedItems.prefix(5)) { item in
                    HStack(spacing: 8) {
                        ExerciseIcon(name: item.exerciseName, muscle: item.muscle, size: 22)
                        Text(item.exerciseName).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text("\(item.targetSets) × \(item.repsText)").font(.caption.bold()).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
            Button(action: onStart) {
                Label("Démarrer", systemImage: "play.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }
}
