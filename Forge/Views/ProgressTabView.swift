import SwiftUI
import SwiftData
import Charts

struct ProgressTabView: View {
    enum Period: String, CaseIterable, Identifiable {
        case w4 = "4 sem.", w12 = "12 sem.", m6 = "6 mois", all = "Tout"
        var id: String { rawValue }
        var days: Int? {
            switch self {
            case .w4: return 28
            case .w12: return 84
            case .m6: return 182
            case .all: return nil
            }
        }
    }

    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \BodyEntry.date) private var bodyEntries: [BodyEntry]
    @State private var period: Period = .w12
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @State private var pattern: MovementPattern?

    private var since: Date {
        period.days.flatMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) } ?? .distantPast
    }

    var body: some View {
        let progress = Stats.progress(sessions: sessions, days: period.days)
        let finished = sessions.filter { !$0.isActive }

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Période", selection: $period) {
                        ForEach(Period.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if finished.isEmpty {
                        ContentUnavailableView("Pas encore de données", systemImage: "chart.line.uptrend.xyaxis",
                                               description: Text("Termine quelques séances : ta progression apparaîtra ici, exercice par exercice."))
                            .padding(.top, 40)
                    } else {
                        scoreCard(progress)
                        StrengthIndexCard(sessions: sessions)
                        keyLifts(progress)
                        KeyLiftsPctCard(progress: Stats.progress(sessions: sessions, days: nil))
                        RankingCard(progress: progress, periodLabel: period.rawValue)
                        exerciseList(progress)
                        consistencyCard
                        MonthlyVolumeCard(sessions: sessions)
                        WorkCard(sessions: sessions, entries: bodyEntries, heightCm: heightCm)
                        balanceCard
                        RelativeStrengthCard(progress: Stats.progress(sessions: sessions, days: nil), entries: bodyEntries)
                        bodyCard
                        prTimelineCard
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle("Progression")
        }
    }

    // MARK: Score

    private func scoreCard(_ progress: [ExerciseProgress]) -> some View {
        let measured = progress.filter { $0.points.filter { $0.date >= since }.count >= 1 && $0.start > 0 }
        let up = measured.filter { $0.changePct > 1 }.count
        let flat = measured.filter { abs($0.changePct) <= 1 }.count
        let down = measured.filter { $0.changePct < -1 }.count
        let avg = measured.isEmpty ? 0 : measured.map(\.changePct).reduce(0, +) / Double(measured.count)
        let prs = Stats.prTimeline(sessions: sessions).filter { $0.date >= since }.count
        let sessionsInPeriod = sessions.filter { !$0.isActive && $0.startDate >= since }.count
        let (title, color) = verdict(avg: avg, up: up, down: down)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PROGRESSION MOYENNE").font(.caption.bold()).foregroundStyle(.secondary).tracking(1)
                    Text(Fmt.signed(avg, unit: "%")).font(.system(size: 46, weight: .heavy, design: .rounded)).foregroundStyle(color)
                    Text(title).font(.subheadline.bold())
                }
                Spacer()
                ZStack {
                    Circle().stroke(Theme.card2, lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: measured.isEmpty ? 0 : Double(up) / Double(measured.count))
                        .stroke(Theme.good, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(up)").font(.title2.bold())
                        Text("en hausse").font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 84, height: 84)
            }
            HStack(spacing: 8) {
                Pill(text: "\(up) ↑", color: Theme.good.opacity(0.15), textColor: Theme.good)
                Pill(text: "\(flat) =", color: Theme.card2, textColor: .secondary)
                Pill(text: "\(down) ↓", color: Theme.bad.opacity(0.15), textColor: Theme.bad)
                Spacer()
                Pill(text: "\(prs) PR", color: Color.yellow.opacity(0.15), textColor: .yellow, icon: "trophy.fill")
                Pill(text: "\(sessionsInPeriod) séances", icon: "calendar")
            }
            Text("Moyenne de l'évolution de ta meilleure perf sur chaque exercice (1RM estimé, reps max ou durée) sur la période.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(18)
        .background {
            ZStack {
                Theme.card
                LinearGradient(colors: [color.opacity(0.18), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.stroke))
    }

    private func verdict(avg: Double, up: Int, down: Int) -> (String, Color) {
        if avg >= 5 { return ("Grosse progression 🔥", Theme.good) }
        if avg >= 1 { return ("Tu progresses 📈", Theme.good) }
        if avg > -1 { return ("Stable — pense à surcharger", Theme.accent2) }
        return ("En baisse — fatigue ou déficit ?", Theme.bad)
    }

    // MARK: Key lifts

    @ViewBuilder
    private func keyLifts(_ progress: [ExerciseProgress]) -> some View {
        let keys = ["Développé couché", "Tractions pronation", "Rowing barre", "Développé militaire haltères", "Squat barre", "Soulevé de terre"]
        let found = keys.compactMap { k in progress.first { $0.name == k } }
        let list = found.isEmpty ? Array(progress.filter { $0.tracking == .weight }.sorted { $0.best > $1.best }.prefix(4)) : found
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "Mouvements clés", icon: "star.fill")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(list) { p in
                        NavigationLink {
                            ExerciseDetailByID(id: p.exerciseID)
                        } label: {
                            KeyLiftTile(progress: p, since: since)
                        }
                        .buttonStyle(.plain)
                    }
                }
                ratioRow
            }
        }
    }

    @ViewBuilder
    private var ratioRow: some View {
        let bw = bodyEntries.last { $0.weight != nil }?.weight
        let bench = Stats.allTimeRecords(sessions: sessions).first { $0.name == "Développé couché" }
        if let bw, let bench, bw > 0 {
            let ratio = bench.value / bw
            Card(padding: 14) {
                HStack {
                    Image(systemName: "scalemass.fill").foregroundStyle(.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Développé couché / poids de corps").font(.subheadline.bold())
                        Text(ratioLevel(ratio)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("× \(Fmt.num(ratio, digits: 2))").font(.title3.bold()).monospacedDigit()
                }
            }
        }
    }

    private func ratioLevel(_ r: Double) -> String {
        switch r {
        case ..<0.75: return "Débutant (< 0,75×)"
        case ..<1.0: return "Novice (0,75–1×)"
        case ..<1.25: return "Intermédiaire (1–1,25×)"
        case ..<1.5: return "Avancé (1,25–1,5×)"
        default: return "Élite (> 1,5×)"
        }
    }

    // MARK: Exercise list

    private func exerciseList(_ progress: [ExerciseProgress]) -> some View {
        let filtered = progress.filter { pattern == nil || $0.muscle.pattern == pattern }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Par exercice", icon: "list.bullet", trailing: "\(filtered.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    patternChip(nil, "Tous")
                    ForEach([MovementPattern.push, .pull, .legs, .core], id: \.self) { p in
                        patternChip(p, p.rawValue)
                    }
                }
            }
            VStack(spacing: 0) {
                ForEach(filtered) { p in
                    NavigationLink {
                        ExerciseDetailByID(id: p.exerciseID)
                    } label: {
                        ProgressRow(progress: p)
                    }
                    .buttonStyle(.plain)
                    if p.id != filtered.last?.id { Divider().overlay(Theme.stroke).padding(.leading, 58) }
                }
                if filtered.isEmpty {
                    Text("Aucun exercice sur cette période.").font(.subheadline).foregroundStyle(.secondary).padding()
                }
            }
            .padding(.vertical, 6)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
        }
    }

    private func patternChip(_ p: MovementPattern?, _ title: String) -> some View {
        Button { pattern = p } label: {
            Text(title).font(.subheadline.bold())
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(pattern == p ? Theme.accent : Theme.card2, in: Capsule())
                .foregroundStyle(pattern == p ? Color.black : Color.primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: Consistency

    private var consistencyCard: some View {
        let weeks = Stats.activity(sessions: sessions, weeks: 16)
        let total = weeks.flatMap { $0 }.filter { $0.sessions > 0 }.count
        return Card {
            SectionTitle(title: "Régularité", icon: "square.grid.3x3.fill", trailing: "\(total) jours actifs / 16 sem.")
            HStack(alignment: .top, spacing: 4) {
                VStack(spacing: 4) {
                    ForEach(Stats.weekOrder, id: \.self) { wd in
                        Text(String(Stats.dayName(wd).prefix(1))).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                            .frame(height: 15)
                    }
                }
                ForEach(weeks.indices, id: \.self) { w in
                    VStack(spacing: 4) {
                        ForEach(weeks[w]) { day in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(heat(day))
                                .frame(height: 15)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3)
                                        .stroke(Calendar.current.isDateInToday(day.date) ? Color.white : .clear, lineWidth: 1)
                                )
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 4) {
                Text("Moins").font(.caption2).foregroundStyle(.secondary)
                ForEach([0, 8, 16, 24], id: \.self) { n in
                    RoundedRectangle(cornerRadius: 2).fill(heat(DayActivity(date: .distantPast, sessions: n == 0 ? 0 : 1, sets: n))).frame(width: 12, height: 12)
                }
                Text("Plus").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Text("Série : \(Stats.weekStreak(sessions: sessions)) sem.").font(.caption.bold()).foregroundStyle(.orange)
            }
        }
    }

    private func heat(_ d: DayActivity) -> Color {
        if d.date > .now { return Theme.card2.opacity(0.4) }
        guard d.sessions > 0 else { return Theme.card2 }
        let t = min(1, Double(max(d.sets, 4)) / 24)
        return Theme.accent.opacity(0.3 + 0.7 * t)
    }

    // MARK: Balance

    private var balanceCard: some View {
        let days = period.days ?? 365
        let balance = Stats.patternBalance(sessions: sessions, days: days)
        let push = balance.first { $0.pattern == .push }?.sets ?? 0
        let pull = balance.first { $0.pattern == .pull }?.sets ?? 0
        let muscles = Stats.muscleSets(sessions: sessions, days: days)
        let weeksCount = max(1.0, Double(days) / 7)
        return Card {
            SectionTitle(title: "Équilibre musculaire", icon: "scalemass")
            Chart(balance) { b in
                BarMark(x: .value("Séries", b.sets), y: .value("Type", b.pattern.rawValue))
                    .foregroundStyle(color(for: b.pattern))
                    .cornerRadius(5)
                    .annotation(position: .trailing) { Text("\(b.sets)").font(.caption2).foregroundStyle(.secondary) }
            }
            .chartXAxis(.hidden)
            .frame(height: 130)
            if push + pull > 0 {
                let ratio = pull > 0 ? Double(push) / Double(pull) : 9
                HStack {
                    Image(systemName: abs(ratio - 1) <= 0.25 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(abs(ratio - 1) <= 0.25 ? Theme.good : .orange)
                    Text("Ratio poussée / tirage : \(Fmt.num(ratio, digits: 2))").font(.subheadline.bold())
                    Spacer()
                }
                Text(abs(ratio - 1) <= 0.25 ? "Bon équilibre, tes épaules te remercient." :
                        (ratio > 1 ? "Tu pousses plus que tu ne tires : ajoute du dos (rowing, face pull) pour protéger tes épaules." :
                            "Tu tires plus que tu ne pousses : c'est plutôt sain pour la posture."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !muscles.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Séries par muscle et par semaine (moyenne)").font(.caption.bold()).foregroundStyle(.secondary)
                ForEach(muscles) { m in
                    let perWeek = Double(m.sets) / weeksCount
                    HStack(spacing: 8) {
                        Circle().fill(Theme.muscle(m.muscle)).frame(width: 8, height: 8)
                        Text(m.muscle.rawValue).font(.caption).frame(width: 82, alignment: .leading)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.card2)
                                Capsule().fill(Theme.muscle(m.muscle)).frame(width: max(4, g.size.width * min(1, perWeek / 20)))
                            }
                        }
                        .frame(height: 8)
                        Text(Fmt.num(perWeek)).font(.caption.monospacedDigit()).frame(width: 34, alignment: .trailing)
                    }
                }
                Text("Repère hypertrophie : 10 à 20 séries par muscle et par semaine.").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func color(for p: MovementPattern) -> Color {
        switch p {
        case .push: return Theme.muscle(.chest)
        case .pull: return Theme.muscle(.back)
        case .legs: return Theme.muscle(.quads)
        case .core: return Theme.muscle(.abs)
        case .other: return .gray
        }
    }

    // MARK: Body

    @ViewBuilder
    private var bodyCard: some View {
        let weights = bodyEntries.filter { $0.weight != nil && $0.date >= since }
        if weights.count >= 2, let first = weights.first?.weight, let last = weights.last?.weight {
            Card {
                SectionTitle(title: "Poids de corps", icon: "figure.arms.open", trailing: period.rawValue)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Fmt.kg(last)).font(.title.bold())
                        DeltaLabel(value: last - first, unit: "kg")
                    }
                    Spacer()
                    Sparkline(values: weights.compactMap(\.weight), color: .cyan)
                        .frame(width: 150, height: 50)
                }
            }
        }
    }

    // MARK: PR timeline

    @ViewBuilder
    private var prTimelineCard: some View {
        let prs = Array(Stats.prTimeline(sessions: sessions).filter { $0.date >= since }.reversed().prefix(10))
        if !prs.isEmpty {
            Card {
                SectionTitle(title: "Records battus", icon: "trophy.fill", trailing: "\(prs.count) récents")
                ForEach(prs) { pr in
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Circle().fill(Color.yellow).frame(width: 8, height: 8)
                            Rectangle().fill(Theme.card2).frame(width: 2)
                        }
                        .frame(width: 8)
                        ExerciseIcon(name: pr.name, muscle: pr.muscle, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pr.name).font(.subheadline.bold()).lineLimit(1)
                            Text("\(Fmt.shortDate(pr.date)) · \(Stats.perfText(pr.previous, pr.tracking)) → \(Stats.perfText(pr.value, pr.tracking))")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(Fmt.signed((pr.value - pr.previous) / max(pr.previous, 0.01) * 100, unit: "%", digits: 0))
                            .font(.caption.bold()).foregroundStyle(Theme.good)
                    }
                    .frame(minHeight: 40)
                }
            }
        }
    }
}

struct KeyLiftTile: View {
    let progress: ExerciseProgress
    let since: Date

    var body: some View {
        let recent = progress.points.filter { $0.date >= since }
        let values = (recent.count >= 2 ? recent : Array(progress.points.suffix(8))).map(\.performance)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ExerciseIcon(name: progress.name, muscle: progress.muscle, size: 28)
                Text(progress.name).font(.caption.bold()).lineLimit(2).foregroundStyle(.primary)
            }
            Text(Stats.perfText(progress.current, progress.tracking)).font(.title3.bold()).monospacedDigit()
            if values.count >= 2 {
                Sparkline(values: values, color: Theme.muscle(progress.muscle)).frame(height: 30)
            } else {
                Spacer().frame(height: 30)
            }
            DeltaLabel(value: progress.changePct, unit: "%")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.stroke))
    }
}

struct ProgressRow: View {
    let progress: ExerciseProgress

    var body: some View {
        HStack(spacing: 12) {
            ExerciseIcon(name: progress.name, muscle: progress.muscle, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(progress.name).font(.subheadline.bold()).lineLimit(1)
                Text("\(Stats.perfLabel(progress.tracking)) : \(Stats.perfText(progress.current, progress.tracking))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if progress.points.count >= 2 {
                Sparkline(values: progress.points.suffix(10).map(\.performance), color: progress.changePct >= 0 ? Theme.good : Theme.bad)
                    .frame(width: 54, height: 22)
            }
            DeltaLabel(value: progress.changePct, unit: "%")
                .frame(width: 74, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }
}

/// Ouvre la fiche d'un exercice à partir de son identifiant
struct ExerciseDetailByID: View {
    let id: UUID
    @Query private var exercises: [Exercise]

    init(id: UUID) {
        self.id = id
        _exercises = Query(filter: #Predicate<Exercise> { $0.uuid == id })
    }

    var body: some View {
        if let e = exercises.first {
            ExerciseDetailView(exercise: e)
        } else {
            ContentUnavailableView("Exercice supprimé", systemImage: "questionmark.circle")
        }
    }
}
