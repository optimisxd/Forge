import SwiftUI
import SwiftData

// MARK: - Calculateur 1RM

struct OneRMView: View {
    @State private var weight = 80.0
    @State private var reps = 5

    var body: some View {
        let r = Calculators.oneRM(weight: weight, reps: reps)
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    SectionTitle(title: "Ta série", icon: "dumbbell.fill")
                    HStack {
                        Text("Charge").foregroundStyle(.secondary)
                        Spacer()
                        Button { weight = max(0, weight - 2.5) } label: { Image(systemName: "minus.circle.fill").font(.title2) }
                        TextField("kg", value: $weight, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.center)
                            .font(.title2.bold().monospacedDigit()).frame(width: 90)
                        Button { weight += 2.5 } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                    }
                    Stepper(value: $reps, in: 1...20) {
                        HStack { Text("Reps").foregroundStyle(.secondary); Spacer(); Text("\(reps)").font(.title2.bold()).monospacedDigit() }
                    }
                }
                VStack(spacing: 4) {
                    Text("1RM ESTIMÉ").font(.caption.bold()).foregroundStyle(.secondary).tracking(1)
                    Text(Fmt.kg(r.average)).font(.system(size: 54, weight: .heavy, design: .rounded)).foregroundStyle(Theme.gradient)
                    Text("Epley \(Fmt.num(r.epley)) · Brzycki \(Fmt.num(r.brzycki)) · Lombardi \(Fmt.num(r.lombardi))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
                Card {
                    SectionTitle(title: "Table des pourcentages", icon: "percent")
                    ForEach([100, 95, 90, 85, 80, 75, 70, 65, 60, 50], id: \.self) { pct in
                        HStack {
                            Text("\(pct) %").font(.subheadline.bold()).frame(width: 56, alignment: .leading)
                            Text(Fmt.kg((r.average * Double(pct) / 100 / 2.5).rounded() * 2.5)).monospacedDigit()
                            Spacer()
                            Text("≈ \(Calculators.reps(atPct: Double(pct))) rep\(Calculators.reps(atPct: Double(pct)) > 1 ? "s" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(zone(pct)).font(.caption2.bold()).frame(width: 80, alignment: .trailing).foregroundStyle(Theme.accent2)
                        }
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle("Calculateur 1RM")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func zone(_ pct: Int) -> String {
        switch pct {
        case 90...: return "Force max"
        case 80..<90: return "Force"
        case 65..<80: return "Hypertrophie"
        default: return "Endurance"
        }
    }
}

// MARK: - Disques

struct PlateCalculatorView: View {
    @State private var target = 80.0
    @State private var bar = 20.0
    @State private var available: Set<Double> = [25, 20, 15, 10, 5, 2.5, 1.25]
    static let allPlates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25, 0.5]

    private func toggle(_ p: Double) {
        if available.contains(p) {
            available.remove(p)
        } else {
            available.insert(p)
        }
    }

    var body: some View {
        let result = Calculators.plates(target: target, bar: bar, available: Array(available))
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    HStack {
                        Text("Charge visée").foregroundStyle(.secondary)
                        Spacer()
                        Button { target = max(bar, target - 2.5) } label: { Image(systemName: "minus.circle.fill").font(.title2) }
                        TextField("kg", value: $target, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.center)
                            .font(.title2.bold().monospacedDigit()).frame(width: 90)
                        Button { target += 2.5 } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                    }
                    Picker("Barre", selection: $bar) {
                        Text("Barre 20 kg").tag(20.0)
                        Text("15 kg").tag(15.0)
                        Text("EZ 10 kg").tag(10.0)
                        Text("Sans").tag(0.0)
                    }
                    .pickerStyle(.segmented)
                }
                Card {
                    SectionTitle(title: "Par côté", icon: "circle.circle")
                    BarbellDrawing(plates: result.perSide)
                        .frame(height: 120)
                    if result.perSide.isEmpty {
                        Text("Barre seule").font(.headline).frame(maxWidth: .infinity)
                    } else {
                        Text(result.perSide.map { Fmt.num($0, digits: 2) }.joined(separator: " + ") + " kg")
                            .font(.title3.bold()).frame(maxWidth: .infinity)
                    }
                    if result.remainder > 0.01 {
                        Label("Impossible pile avec tes disques : il manque \(Fmt.num(result.remainder, digits: 2)) kg", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
                Card {
                    SectionTitle(title: "Disques disponibles", icon: "checklist")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                        ForEach(Self.allPlates, id: \.self) { p in
                            let on = available.contains(p)
                            Button {
                                toggle(p)
                            } label: {
                                Text(Fmt.num(p, digits: 2)).font(.subheadline.bold())
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .background(on ? Theme.accent : Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                                    .foregroundStyle(on ? Color.black : Color.primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle("Calcul des disques")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BarbellDrawing: View {
    let plates: [Double]

    static func color(_ p: Double) -> Color {
        switch p {
        case 25: return .red
        case 20: return .blue
        case 15: return .yellow
        case 10: return .green
        case 5: return .white
        case 2.5: return Color(white: 0.35)
        default: return Color(white: 0.6)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            HStack(spacing: 2) {
                Rectangle().fill(Color(white: 0.7)).frame(width: 40, height: 10)
                Rectangle().fill(Color(white: 0.8)).frame(width: 8, height: 26)
                ForEach(Array(plates.enumerated()), id: \.offset) { _, p in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Self.color(p))
                        .frame(width: p >= 10 ? 16 : 10, height: h * CGFloat(0.35 + 0.65 * min(1, p / 25)))
                }
                Rectangle().fill(Color(white: 0.7)).frame(width: 30, height: 10)
                Spacer()
            }
            .frame(maxHeight: .infinity)
        }
    }
}

// MARK: - Échauffement

struct WarmupView: View {
    @State private var work = 80.0
    @State private var bar = 20.0

    var body: some View {
        let sets = Calculators.warmup(workWeight: work, bar: bar)
        ScrollView {
            VStack(spacing: 14) {
                Card {
                    HStack {
                        Text("Charge de travail").foregroundStyle(.secondary)
                        Spacer()
                        Button { work = max(0, work - 2.5) } label: { Image(systemName: "minus.circle.fill").font(.title2) }
                        TextField("kg", value: $work, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.center)
                            .font(.title2.bold().monospacedDigit()).frame(width: 90)
                        Button { work += 2.5 } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                    }
                    Picker("Barre", selection: $bar) {
                        Text("Barre 20").tag(20.0)
                        Text("Haltères").tag(0.0)
                    }
                    .pickerStyle(.segmented)
                }
                Card {
                    SectionTitle(title: "Montée en charge", icon: "flame.fill")
                    ForEach(Array(sets.enumerated()), id: \.offset) { i, s in
                        HStack {
                            Text("\(i + 1)").font(.subheadline.bold()).frame(width: 28, height: 28).background(Color.yellow.opacity(0.18), in: Circle()).foregroundStyle(.yellow)
                            Text(Fmt.kg(s.0)).font(.headline).monospacedDigit()
                            Text("× \(s.1)").foregroundStyle(.secondary)
                            Spacer()
                            Text(work > 0 ? "\(Fmt.num(s.0 / work * 100, digits: 0)) %" : "").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("✓").font(.subheadline.bold()).frame(width: 28, height: 28).background(Theme.accent.opacity(0.2), in: Circle()).foregroundStyle(Theme.accent)
                        Text(Fmt.kg(work)).font(.headline)
                        Text("séries de travail").foregroundStyle(.secondary)
                    }
                    Text("Repos court (45–60 s) entre les séries d'échauffement. L'objectif : chauffer sans fatiguer.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle("Échauffement")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Nutrition (Mifflin-St Jeor, basé sur la taille)

struct NutritionView: View {
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @AppStorage(Prefs.birthYear) private var birthYear = 0
    @AppStorage(Prefs.sex) private var sex = "H"
    @AppStorage("nutrition.activity") private var activity = 1.55
    @AppStorage("nutrition.goal") private var goalRaw = Calculators.Goal.leanBulk.rawValue

    var body: some View {
        let a = BodyAnalysis(heightCm: heightCm, entries: entries, male: sex != "F", birthYear: birthYear)
        let goal = Calculators.Goal(rawValue: goalRaw) ?? .leanBulk
        ScrollView {
            VStack(spacing: 14) {
                if let bmr = a.bmr, let w = a.weight {
                    let n = Calculators.nutrition(bmr: bmr, activity: activity, goal: goal, weight: w)
                    Card {
                        SectionTitle(title: "Tes données", icon: "person.fill")
                        HStack {
                            Pill(text: "\(Fmt.num(heightCm / 100, digits: 2)) m", icon: "ruler")
                            Pill(text: Fmt.kg(w), icon: "scalemass")
                            if let age = a.age { Pill(text: "\(age) ans", icon: "calendar") }
                        }
                        HStack {
                            Text("Métabolisme de base").font(.subheadline)
                            Spacer()
                            Text("\(Fmt.num(bmr, digits: 0)) kcal").font(.subheadline.bold())
                        }
                        Text("Formule Mifflin-St Jeor : elle intègre ta taille, ton poids et ton âge.").font(.caption2).foregroundStyle(.secondary)
                    }
                    Card {
                        SectionTitle(title: "Activité", icon: "figure.run")
                        Picker("Activité", selection: $activity) {
                            Text("Peu active (1,375)").tag(1.375)
                            Text("3–4 séances / sem. (1,55)").tag(1.55)
                            Text("5–6 séances / sem. (1,725)").tag(1.725)
                            Text("Très intense (1,9)").tag(1.9)
                        }
                        Picker("Objectif", selection: $goalRaw) {
                            ForEach(Calculators.Goal.allCases) { Text($0.rawValue).tag($0.rawValue) }
                        }
                        .pickerStyle(.segmented)
                    }
                    VStack(spacing: 4) {
                        Text("OBJECTIF CALORIQUE").font(.caption.bold()).foregroundStyle(.secondary).tracking(1)
                        Text("\(Fmt.num(n.kcal, digits: 0)) kcal").font(.system(size: 50, weight: .heavy, design: .rounded)).foregroundStyle(Theme.gradient)
                        Text("Maintien ≈ \(Fmt.num(bmr * activity, digits: 0)) kcal").font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        macro("Protéines", n.protein, 4, n.kcal, .red)
                        macro("Glucides", n.carbs, 4, n.kcal, .yellow)
                        macro("Lipides", n.fat, 9, n.kcal, .cyan)
                    }
                    Text("Ajuste de ±150 kcal toutes les 2 semaines selon ton poids : en prise de masse propre, vise +1 à 2 kg par mois ; en sèche, −0,5 à −1 % de ton poids par semaine.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ContentUnavailableView("Il manque des infos", systemImage: "person.crop.circle.badge.questionmark",
                                           description: Text("Renseigne ta taille et ton année de naissance dans Réglages, et ajoute une pesée dans Corps."))
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Nutrition")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func macro(_ name: String, _ grams: Double, _ kcalPerG: Double, _ total: Double, _ color: Color) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Theme.card2, lineWidth: 6)
                Circle().trim(from: 0, to: total > 0 ? min(1, grams * kcalPerG / total) : 0)
                    .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(Fmt.num(grams, digits: 0)) g").font(.subheadline.bold())
            }
            .frame(width: 74, height: 74)
            Text(name).font(.caption.bold())
            Text("\(Fmt.num(total > 0 ? grams * kcalPerG / total * 100 : 0, digits: 0)) %").font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Succès

struct AchievementsView: View {
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @Query private var photos: [ProgressPhoto]
    @Query private var templates: [WorkoutTemplate]

    var body: some View {
        let list = Gamification.achievements(sessions: sessions, body: entries, photos: photos.count, templates: templates)
        let level = Gamification.level(sessions: sessions, achievements: list)
        let unlocked = list.filter(\.unlocked)
        let locked = list.filter { !$0.unlocked }.sorted { $0.progress > $1.progress }

        ScrollView {
            VStack(spacing: 14) {
                LevelCard(level: level, unlockedCount: unlocked.count, total: list.count)
                if !unlocked.isEmpty {
                    SectionTitle(title: "Débloqués", icon: "lock.open.fill", trailing: "\(unlocked.count)")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(unlocked) { a in AchievementTile(a: a) }
                    }
                }
                SectionTitle(title: "À débloquer", icon: "lock.fill", trailing: "\(locked.count)")
                VStack(spacing: 8) {
                    ForEach(locked) { a in
                        HStack(spacing: 12) {
                            Image(systemName: a.icon).font(.headline).foregroundStyle(a.tierColor.opacity(0.6))
                                .frame(width: 40, height: 40).background(Theme.card2, in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(a.title).font(.subheadline.bold())
                                Text(a.detail).font(.caption).foregroundStyle(.secondary)
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Theme.card2)
                                        Capsule().fill(a.tierColor).frame(width: max(3, g.size.width * a.progress))
                                    }
                                }
                                .frame(height: 5)
                            }
                            Text("\(Int(a.progress * 100)) %").font(.caption.bold()).monospacedDigit().foregroundStyle(.secondary).frame(width: 40)
                        }
                        .padding(12)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Succès")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AchievementTile: View {
    let a: Achievement
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: a.icon)
                .font(.title3.bold())
                .foregroundStyle(.black)
                .frame(width: 50, height: 50)
                .background(LinearGradient(colors: [a.tierColor, a.tierColor.opacity(0.6)], startPoint: .top, endPoint: .bottom), in: Circle())
                .shadow(color: a.tierColor.opacity(0.5), radius: 8)
            Text(a.title).font(.caption.bold()).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 100)
        .padding(8)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct LevelCard: View {
    let level: LevelInfo
    var unlockedCount: Int? = nil
    var total: Int? = nil

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Theme.card2, lineWidth: 7)
                Circle().trim(from: 0, to: level.progress)
                    .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: -2) {
                    Text("NIV.").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                    Text("\(level.level)").font(.title.bold())
                }
            }
            .frame(width: 70, height: 70)
            VStack(alignment: .leading, spacing: 4) {
                Text(level.title).font(.title3.bold())
                Text("\(level.xp) XP · encore \(max(0, level.next - level.xp)) XP").font(.caption).foregroundStyle(.secondary)
                if let u = unlockedCount, let t = total {
                    Text("\(u) / \(t) succès débloqués").font(.caption.bold()).foregroundStyle(Theme.accent2)
                }
            }
            Spacer()
        }
        .padding(16)
        .background {
            ZStack {
                Theme.card
                LinearGradient(colors: [Theme.accent.opacity(0.18), .clear], startPoint: .leading, endPoint: .trailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
    }
}

// MARK: - Grille d'outils

struct ToolsGrid: View {
    struct Tool: Identifiable {
        let id: String
        let title: String
        let icon: String
        let color: Color
    }

    static let tools: [Tool] = [
        Tool(id: "1rm", title: "1RM", icon: "function", color: Theme.accent),
        Tool(id: "plates", title: "Disques", icon: "circle.circle.fill", color: .blue),
        Tool(id: "warmup", title: "Échauff.", icon: "flame.fill", color: .yellow),
        Tool(id: "nutrition", title: "Nutrition", icon: "fork.knife", color: .green),
        Tool(id: "photos", title: "Photos", icon: "camera.fill", color: .pink),
        Tool(id: "achievements", title: "Succès", icon: "trophy.fill", color: Color(red: 1, green: 0.8, blue: 0.2)),
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(Self.tools) { t in
                NavigationLink {
                    destination(t.id)
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: t.icon).font(.title3.bold()).foregroundStyle(t.color)
                            .frame(width: 44, height: 44).background(t.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                        Text(t.title).font(.caption.bold()).foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.stroke))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func destination(_ id: String) -> some View {
        switch id {
        case "1rm": OneRMView()
        case "plates": PlateCalculatorView()
        case "warmup": WarmupView()
        case "nutrition": NutritionView()
        case "photos": PhotosView()
        default: AchievementsView()
        }
    }
}
