import Foundation
import SwiftUI

// MARK: - Analyse morphologique (basée sur la taille)

struct BodyAnalysis {
    let heightCm: Double
    let weight: Double?
    let measuredBodyFat: Double?
    let waist: Double?
    let neck: Double?
    let hips: Double?
    let shoulders: Double?
    let wrist: Double?
    let ankle: Double?
    let male: Bool
    let age: Int?

    init(heightCm: Double, entries: [BodyEntry], male: Bool, birthYear: Int) {
        // dernière valeur connue de chaque mesure
        let sorted = entries.sorted { $0.date > $1.date }
        func last(_ kp: KeyPath<BodyEntry, Double?>) -> Double? { sorted.lazy.compactMap { $0[keyPath: kp] }.first }
        self.heightCm = last(\.height) ?? heightCm
        self.weight = last(\.weight)
        self.measuredBodyFat = last(\.bodyFat)
        self.waist = last(\.waist)
        self.neck = last(\.neck)
        self.hips = last(\.hips)
        self.shoulders = last(\.shoulders)
        self.wrist = last(\.wrist)
        self.ankle = last(\.ankle)
        self.male = male
        let year = Calendar.current.component(.year, from: .now)
        self.age = birthYear > 1900 ? year - birthYear : nil
    }

    var h: Double { heightCm / 100 }
    var hasHeight: Bool { heightCm > 0 }

    var bmi: Double? {
        guard hasHeight, let w = weight else { return nil }
        return w / (h * h)
    }

    /// Poids pour un IMC "normal" (18,5–25) à ta taille
    var healthyRange: ClosedRange<Double> { (18.5 * h * h)...(24.9 * h * h) }

    /// Formule de Devine
    var devineWeight: Double { (male ? 50 : 45.5) + 2.3 * (heightCm / 2.54 - 60) }

    /// Masse grasse estimée (formule de la US Navy) à partir du tour de taille, du cou et de la taille
    var navyBodyFat: Double? {
        guard hasHeight, let w = waist, let n = neck, w > n else { return nil }
        let logH: Double = log10(heightCm)
        if male {
            let denom: Double = 1.0324 - 0.19077 * log10(w - n) + 0.15456 * logH
            return 495.0 / denom - 450.0
        }
        guard let hp = hips else { return nil }
        let denomF: Double = 1.29579 - 0.35004 * log10(w + hp - n) + 0.22100 * logH
        return 495.0 / denomF - 450.0
    }

    var bodyFat: Double? { measuredBodyFat ?? navyBodyFat }
    var bodyFatIsEstimate: Bool { measuredBodyFat == nil && navyBodyFat != nil }

    var leanMass: Double? {
        guard let w = weight, let bf = bodyFat else { return nil }
        return w * (1 - bf / 100)
    }

    var fatMass: Double? {
        guard let w = weight, let l = leanMass else { return nil }
        return w - l
    }

    /// FFMI normalisé à 1,80 m
    var ffmi: Double? {
        guard hasHeight, let l = leanMass else { return nil }
        return l / (h * h) + 6.1 * (1.8 - h)
    }

    var whtr: Double? {
        guard hasHeight, let w = waist else { return nil }
        return w / heightCm
    }

    /// Indice d'Adonis (épaules / taille), idéal ≈ 1,618
    var adonis: Double? {
        guard let s = shoulders, let w = waist, w > 0 else { return nil }
        return s / w
    }

    /// Masse maigre maximale naturelle estimée (Casey Butt) à ~10 % de masse grasse
    var maxLeanMass: Double? {
        guard hasHeight, let wr = wrist, let an = ankle, wr > 0, an > 0 else { return nil }
        let heightIn: Double = heightCm / 2.54
        let wristIn: Double = wr / 2.54
        let ankleIn: Double = an / 2.54
        let frameTerm: Double = sqrt(wristIn) / 22.6670 + sqrt(ankleIn) / 17.0104
        let fatTerm: Double = 10.0 / 224.0 + 1.0
        let lbm: Double = pow(heightIn, 1.5) * frameTerm * fatTerm
        return lbm * 0.4536
    }

    /// Masse maigre nécessaire pour atteindre un FFMI donné à ta taille
    func leanMass(forFFMI target: Double) -> Double {
        (target - 6.1 * (1.8 - h)) * h * h
    }

    /// Métabolisme de base (Mifflin-St Jeor)
    var bmr: Double? {
        guard hasHeight, let w = weight, let a = age else { return nil }
        return 10 * w + 6.25 * heightCm - 5 * Double(a) + (male ? 5 : -161)
    }

    /// Différence de distance parcourue par rep par rapport à un gabarit de 1,75 m
    var romBonusPct: Double { hasHeight ? (heightCm / 175 - 1) * 100 : 0 }

    static func ffmiLabel(_ v: Double) -> String {
        switch v {
        case ..<18: return "Sous la moyenne"
        case ..<20: return "Moyenne"
        case ..<22: return "Au-dessus de la moyenne"
        case ..<23.5: return "Excellent"
        case ..<25: return "Supérieur (proche du max naturel)"
        default: return "Exceptionnel"
        }
    }

    static func whtrLabel(_ v: Double) -> String {
        switch v {
        case ..<0.43: return "Très sec"
        case ..<0.5: return "Sain"
        case ..<0.55: return "À surveiller"
        default: return "Élevé"
        }
    }

    static func bmiLabel(_ v: Double) -> String {
        switch v {
        case ..<18.5: return "Maigreur"
        case ..<25: return "Normal"
        case ..<30: return "Surpoids (souvent faux chez les sportifs musclés)"
        default: return "Obésité"
        }
    }
}

// MARK: - Travail mécanique ajusté à la taille

enum Mechanics {
    /// Amplitude d'un mouvement, en fraction de la taille
    static func romFraction(_ name: String) -> Double {
        let n = name.lowercased()
        let rules: [(String, Double)] = [
            ("shrug", 0.06), ("mollets", 0.08), ("hip thrust", 0.15), ("glute", 0.15),
            ("développé couché", 0.22), ("incliné", 0.22), ("décliné", 0.22), ("développé machine", 0.22),
            ("pompes", 0.20), ("dips", 0.22),
            ("militaire", 0.30), ("développé haltères", 0.30), ("arnold", 0.30),
            ("squat", 0.33), ("presse", 0.30), ("fente", 0.30), ("step-up", 0.25),
            ("roumain", 0.25), ("good morning", 0.25), ("soulevé", 0.27),
            ("traction", 0.33), ("tirage vertical", 0.33), ("pull-over", 0.30),
            ("rowing", 0.25), ("tirage horizontal", 0.25), ("face pull", 0.22),
            ("curl poignet", 0.05), ("poignets", 0.05), ("curl", 0.20),
            ("extension", 0.18), ("barre au front", 0.18), ("kickback", 0.18),
            ("élévation", 0.30), ("oiseau", 0.28), ("écarté", 0.28), ("pec deck", 0.25),
            ("leg extension", 0.25), ("leg curl", 0.25), ("relevé", 0.30), ("crunch", 0.12),
        ]
        for (k, v) in rules where n.contains(k) { return v }
        return 0.22
    }

    /// Part du poids de corps déplacée sur les exercices au poids du corps
    static func bodyweightFactor(_ name: String) -> Double {
        let n = name.lowercased()
        if n.contains("traction") { return 0.95 }
        if n.contains("dips") { return 0.9 }
        if n.contains("déclinées") { return 0.72 }
        if n.contains("pompes") { return 0.65 }
        if n.contains("relevé") { return 0.3 }
        if n.contains("crunch") { return 0.25 }
        if n.contains("nordic") { return 0.5 }
        if n.contains("burpee") { return 0.6 }
        return 0.4
    }

    /// Travail en joules pour un exercice d'une séance
    static func work(_ e: SessionExercise, heightCm: Double, bodyweight: Double) -> Double {
        guard heightCm > 0 else { return 0 }
        let rom = romFraction(e.exerciseName) * heightCm / 100
        switch e.tracking {
        case .weight:
            return e.working.reduce(0) { $0 + $1.weight * Double($1.reps) } * 9.81 * rom
        case .bodyweight:
            let base = bodyweight * bodyweightFactor(e.exerciseName)
            return e.working.reduce(0) { $0 + (base + $1.weight) * Double($1.reps) } * 9.81 * rom
        default:
            return 0
        }
    }

    static func work(_ s: WorkoutSession, heightCm: Double, bodyweight: Double) -> Double {
        s.exercises.reduce(0) { $0 + work($1, heightCm: heightCm, bodyweight: bodyweight) }
    }

    /// Estimation grossière de l'énergie dépensée par le travail musculaire (rendement ~20 %), en kcal
    static func kcal(fromJoules j: Double) -> Double { j / 0.2 / 4184 }

    /// Volume "équivalent" pour les exercices au poids du corps (kg × reps)
    static func bodyweightVolume(_ e: SessionExercise, bodyweight: Double) -> Double {
        guard e.tracking == .bodyweight else { return 0 }
        let base = bodyweight * bodyweightFactor(e.exerciseName)
        return e.working.reduce(0) { $0 + (base + $1.weight) * Double($1.reps) }
    }
}

// MARK: - Séries en pourcentage

struct PctPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
    let series: String
}

struct MonthVolume: Identifiable {
    let id = UUID()
    let month: Date
    let volume: Double
    let sessions: Int
    let changePct: Double?
}

enum Trends {
    /// Courbe en % par rapport à la première séance (record glissant pour lisser)
    static func pctSeries(_ p: ExerciseProgress) -> [PctPoint] {
        guard let base = p.points.first?.performance, base > 0 else { return [] }
        var best = 0.0
        return p.points.map { pt in
            best = max(best, pt.performance)
            return PctPoint(date: pt.date, value: (best - base) / base * 100, series: p.name)
        }
    }

    /// Indice de force : moyenne des records glissants / première perf de chaque exercice, en %
    static func strengthIndex(sessions: [WorkoutSession], weeks: Int) -> [PctPoint] {
        let finished = sessions.filter { !$0.isActive }.sorted { $0.startDate < $1.startDate }
        guard !finished.isEmpty else { return [] }
        let cal = Stats.calendar
        let thisWeek = Stats.startOfWeek(.now)
        var base: [UUID: Double] = [:]
        var best: [UUID: Double] = [:]
        var idx = 0
        var out: [PctPoint] = []
        let firstWeek = Stats.startOfWeek(finished[0].startDate)
        for w in (0..<weeks).reversed() {
            guard let start = cal.date(byAdding: .weekOfYear, value: -w, to: thisWeek),
                  let end = cal.date(byAdding: .day, value: 7, to: start) else { continue }
            while idx < finished.count && finished[idx].startDate < end {
                for e in finished[idx].exercises where e.tracking != .activity && e.tracking != .cardio {
                    let v = e.performance
                    guard v > 0 else { continue }
                    if base[e.exerciseID] == nil { base[e.exerciseID] = v }
                    best[e.exerciseID] = max(best[e.exerciseID] ?? 0, v)
                }
                idx += 1
            }
            guard start >= firstWeek, !base.isEmpty else { continue }
            let ratios = base.compactMap { id, b -> Double? in
                guard b > 0, let cur = best[id] else { return nil }
                return cur / b
            }
            let avg = ratios.reduce(0, +) / Double(max(1, ratios.count))
            out.append(PctPoint(date: start, value: (avg - 1) * 100, series: "Indice"))
        }
        return out
    }

    static func monthlyVolumes(sessions: [WorkoutSession], months: Int) -> [MonthVolume] {
        let cal = Calendar.current
        let finished = sessions.filter { !$0.isActive }
        guard let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: .now)) else { return [] }
        var out: [MonthVolume] = []
        var prev: Double?
        for m in (0..<months).reversed() {
            guard let start = cal.date(byAdding: .month, value: -m, to: thisMonth),
                  let end = cal.date(byAdding: .month, value: 1, to: start) else { continue }
            let list = finished.filter { $0.startDate >= start && $0.startDate < end }
            let vol = list.reduce(0) { $0 + $1.volume }
            let change: Double? = (prev ?? 0) > 0 ? (vol - prev!) / prev! * 100 : nil
            out.append(MonthVolume(month: start, volume: vol, sessions: list.count, changePct: change))
            prev = vol
        }
        return out
    }

    static func bodyweight(at date: Date, entries: [BodyEntry]) -> Double? {
        let w = entries.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        return (w.last { $0.date <= date } ?? w.first)?.weight
    }

    /// Force relative (1RM estimé / poids de corps) au fil du temps pour un exercice
    static func relativeStrength(_ p: ExerciseProgress, entries: [BodyEntry]) -> [PctPoint] {
        guard p.tracking == .weight else { return [] }
        return p.points.compactMap { pt in
            guard let bw = bodyweight(at: pt.date, entries: entries), bw > 0 else { return nil }
            return PctPoint(date: pt.date, value: pt.performance / bw, series: p.name)
        }
    }

    /// Travail mécanique hebdo (kJ) ajusté à la taille
    static func weeklyWork(sessions: [WorkoutSession], entries: [BodyEntry], heightCm: Double, weeks: Int) -> [PctPoint] {
        let cal = Stats.calendar
        let thisWeek = Stats.startOfWeek(.now)
        let finished = sessions.filter { !$0.isActive }
        return (0..<weeks).reversed().compactMap { w -> PctPoint? in
            guard let start = cal.date(byAdding: .weekOfYear, value: -w, to: thisWeek),
                  let end = cal.date(byAdding: .day, value: 7, to: start) else { return nil }
            let kj = finished.filter { $0.startDate >= start && $0.startDate < end }.reduce(0.0) { acc, s in
                acc + Mechanics.work(s, heightCm: heightCm, bodyweight: bodyweight(at: s.startDate, entries: entries) ?? 75) / 1000
            }
            return PctPoint(date: start, value: kj, series: "Travail")
        }
    }

    static func longestStreak(sessions: [WorkoutSession]) -> Int {
        let weeks = Set(sessions.filter { !$0.isActive }.map { Stats.startOfWeek($0.startDate) }).sorted()
        var best = 0, cur = 0
        var prev: Date?
        for w in weeks {
            if let p = prev, let next = Stats.calendar.date(byAdding: .weekOfYear, value: 1, to: p), next == w {
                cur += 1
            } else {
                cur = 1
            }
            best = max(best, cur)
            prev = w
        }
        return best
    }

    /// Conseil de décharge : 6+ semaines d'affilée et progression à l'arrêt
    static func deloadAdvice(sessions: [WorkoutSession]) -> String? {
        let streak = Stats.weekStreak(sessions: sessions)
        guard streak >= 6 else { return nil }
        let index = strengthIndex(sessions: sessions, weeks: 4)
        guard index.count >= 3, let first = index.first?.value, let last = index.last?.value else { return nil }
        if last - first <= 0.5 {
            return "\(streak) semaines d'affilée et ta force stagne : fais une semaine de décharge (mêmes exos, −40 % de séries, charges −10 %). Tu repartiras plus fort."
        }
        if streak >= 10 {
            return "\(streak) semaines sans pause. Même si ça progresse, une décharge toutes les 8–12 semaines aide à récupérer (articulations, système nerveux)."
        }
        return nil
    }
}

// MARK: - Succès & niveaux

struct Achievement: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let tier: Int        // 0 bronze, 1 argent, 2 or, 3 platine
    let current: Double
    let target: Double

    var unlocked: Bool { current >= target }
    var progress: Double { min(1, target > 0 ? current / target : 0) }

    var tierColor: Color {
        switch tier {
        case 0: return Color(red: 0.8, green: 0.5, blue: 0.25)
        case 1: return Color(white: 0.78)
        case 2: return Color(red: 1.0, green: 0.8, blue: 0.2)
        default: return Color(red: 0.6, green: 0.85, blue: 1.0)
        }
    }
}

struct LevelInfo {
    let xp: Int
    let level: Int
    let title: String
    let current: Int
    let next: Int

    var progress: Double { next > current ? Double(xp - current) / Double(next - current) : 1 }
}

enum Gamification {
    static func xpForLevel(_ l: Int) -> Int { Int(250 * pow(Double(max(0, l - 1)), 1.6)) }

    static let titles = ["Recrue", "Apprenti", "Initié", "Athlète", "Guerrier", "Gladiateur", "Spartiate", "Champion", "Titan", "Colosse", "Légende", "Olympien"]

    static func level(sessions: [WorkoutSession], achievements: [Achievement]) -> LevelInfo {
        let finished = sessions.filter { !$0.isActive }
        let sets = finished.reduce(0) { $0 + $1.setCount }
        let prs = Stats.prTimeline(sessions: sessions).count
        let unlocked = achievements.filter(\.unlocked).count
        let xp = finished.count * 100 + sets * 10 + prs * 50 + unlocked * 150
        var lvl = 1
        while xpForLevel(lvl + 1) <= xp && lvl < 99 { lvl += 1 }
        let title = titles[min(titles.count - 1, (lvl - 1) / 3)]
        return LevelInfo(xp: xp, level: lvl, title: title, current: xpForLevel(lvl), next: xpForLevel(lvl + 1))
    }

    static func achievements(sessions: [WorkoutSession], body: [BodyEntry], photos: Int, templates: [WorkoutTemplate]) -> [Achievement] {
        let finished = sessions.filter { !$0.isActive }
        let n = Double(finished.count)
        let prs = Double(Stats.prTimeline(sessions: sessions).count)
        let longest = Double(Trends.longestStreak(sessions: sessions))
        let maxSessionVol = finished.map(\.volume).max() ?? 0
        let totalVol = finished.reduce(0) { $0 + $1.volume }
        let weighIns = Double(body.filter { $0.weight != nil }.count)
        func best(_ keyword: String, _ t: Tracking) -> Double {
            finished.flatMap(\.exercises).filter { $0.tracking == t && $0.exerciseName.lowercased().contains(keyword) }.map(\.performance).max() ?? 0
        }
        let bench = best("développé couché", .weight)
        let pullups = best("traction", .bodyweight)
        let pushups = best("pompes", .bodyweight)
        let plank = finished.flatMap(\.exercises).filter { $0.tracking == .time }.map(\.performance).max() ?? 0
        let bw = body.filter { $0.weight != nil }.sorted { $0.date > $1.date }.first?.weight ?? 0
        let early = Double(finished.filter { Calendar.current.component(.hour, from: $0.startDate) < 8 }.count)
        let late = Double(finished.filter { Calendar.current.component(.hour, from: $0.startDate) >= 21 }.count)
        let planned = Stats.plannedPerWeek(templates: templates)
        let weeks = Dictionary(grouping: finished) { Stats.startOfWeek($0.startDate) }
        let perfectWeeks = Double(planned > 0 ? weeks.values.filter { $0.count >= planned }.count : 0)

        var list: [Achievement] = []
        func add(_ id: String, _ title: String, _ detail: String, _ icon: String, _ tier: Int, _ cur: Double, _ target: Double) {
            list.append(Achievement(id: id, title: title, detail: detail, icon: icon, tier: tier, current: cur, target: target))
        }
        add("s1", "Premier pas", "Termine ta première séance", "figure.walk", 0, n, 1)
        add("s10", "Habitué", "10 séances terminées", "dumbbell.fill", 0, n, 10)
        add("s25", "Assidu", "25 séances terminées", "dumbbell.fill", 1, n, 25)
        add("s50", "Machine", "50 séances terminées", "gearshape.2.fill", 1, n, 50)
        add("s100", "Centurion", "100 séances terminées", "shield.fill", 2, n, 100)
        add("s250", "Inarrêtable", "250 séances terminées", "crown.fill", 3, n, 250)
        add("w4", "Un mois carré", "4 semaines d'affilée avec au moins 1 séance", "flame.fill", 0, longest, 4)
        add("w12", "Trimestre de fer", "12 semaines d'affilée", "flame.fill", 1, longest, 12)
        add("w26", "Demi-année", "26 semaines d'affilée", "flame.fill", 2, longest, 26)
        add("w52", "Une année entière", "52 semaines d'affilée", "flame.circle.fill", 3, longest, 52)
        add("pw1", "Semaine parfaite", "Toutes les séances prévues d'une semaine", "checkmark.seal.fill", 0, perfectWeeks, 1)
        add("pw10", "Discipline", "10 semaines parfaites", "checkmark.seal.fill", 2, perfectWeeks, 10)
        add("pr1", "Premier record", "Bats un record personnel", "trophy.fill", 0, prs, 1)
        add("pr10", "Collectionneur", "10 records battus", "trophy.fill", 1, prs, 10)
        add("pr50", "Briseur de records", "50 records battus", "trophy.fill", 2, prs, 50)
        add("pr100", "Insatiable", "100 records battus", "trophy.circle.fill", 3, prs, 100)
        add("v5", "Grosse séance", "5 tonnes soulevées en une séance", "scalemass.fill", 0, maxSessionVol, 5000)
        add("v10", "Déménageur", "10 tonnes en une séance", "scalemass.fill", 2, maxSessionVol, 10000)
        add("tv100", "100 tonnes", "100 t soulevées au total", "shippingbox.fill", 1, totalVol, 100_000)
        add("tv1000", "Mille tonnes", "1 000 t soulevées au total", "building.columns.fill", 3, totalVol, 1_000_000)
        add("b60", "Club des 60", "60 kg au développé couché (1RM estimé)", "figure.strengthtraining.traditional", 0, bench, 60)
        add("b80", "Club des 80", "80 kg au développé couché", "figure.strengthtraining.traditional", 1, bench, 80)
        add("b100", "Club des 100", "100 kg au développé couché", "figure.strengthtraining.traditional", 2, bench, 100)
        add("b120", "Club des 120", "120 kg au développé couché", "figure.strengthtraining.traditional", 3, bench, 120)
        if bw > 0 {
            add("bbw", "Ton propre poids", "Développé couché ≥ ton poids de corps", "person.fill.checkmark", 2, bench / bw, 1)
        }
        add("pu10", "Tracteur", "10 tractions d'affilée", "figure.climbing", 1, pullups, 10)
        add("pu20", "Homme-araignée", "20 tractions d'affilée", "figure.climbing", 3, pullups, 20)
        add("po30", "Pompes x30", "30 pompes d'affilée", "figure.strengthtraining.functional", 0, pushups, 30)
        add("po50", "Pompes x50", "50 pompes d'affilée", "figure.strengthtraining.functional", 2, pushups, 50)
        add("pl60", "Gainage d'acier", "Tiens 60 s de gainage", "figure.core.training", 0, plank, 60)
        add("pl180", "Statue", "Tiens 3 min de gainage", "figure.core.training", 2, plank, 180)
        add("bw4", "Suivi sérieux", "4 pesées enregistrées", "scalemass", 0, weighIns, 4)
        add("bw20", "Data addict", "20 pesées enregistrées", "chart.xyaxis.line", 1, weighIns, 20)
        add("ph1", "Avant / après", "Ajoute ta première photo de progression", "camera.fill", 0, Double(photos), 1)
        add("ph12", "Documentaire", "12 photos de progression", "photo.stack.fill", 1, Double(photos), 12)
        add("early", "Lève-tôt", "5 séances commencées avant 8 h", "sunrise.fill", 1, early, 5)
        add("late", "Oiseau de nuit", "5 séances commencées après 21 h", "moon.stars.fill", 1, late, 5)
        return list
    }
}

// MARK: - Calculateurs

enum Calculators {
    static func oneRM(weight: Double, reps: Int) -> (epley: Double, brzycki: Double, lombardi: Double, average: Double) {
        guard weight > 0, reps > 0 else { return (0, 0, 0, 0) }
        let r = Double(reps)
        let e = reps == 1 ? weight : weight * (1 + r / 30)
        let b = reps >= 37 ? e : weight * 36 / (37 - r)
        let l = weight * pow(r, 0.10)
        return (e, b, l, (e + b + l) / 3)
    }

    /// Reps faisables à un pourcentage du 1RM (inverse d'Epley)
    static func reps(atPct pct: Double) -> Int {
        guard pct < 100 else { return 1 }
        return max(1, Int(((100 / pct) - 1) * 30))
    }

    static func plates(target: Double, bar: Double, available: [Double]) -> (perSide: [Double], remainder: Double) {
        var side = max(0, (target - bar) / 2)
        var out: [Double] = []
        for p in available.sorted(by: >) {
            while side + 0.0001 >= p {
                out.append(p)
                side -= p
            }
        }
        return (out, side * 2)
    }

    static func warmup(workWeight: Double, bar: Double = 20) -> [(Double, Int)] {
        guard workWeight > bar + 5 else { return [(max(bar, workWeight * 0.5), 10)] }
        func r(_ v: Double) -> Double { (v / 2.5).rounded() * 2.5 }
        var sets: [(Double, Int)] = [(bar, 10)]
        for (pct, reps) in [(0.5, 5), (0.7, 3), (0.85, 1)] {
            let w = r(workWeight * pct)
            if w > (sets.last?.0 ?? 0) { sets.append((w, reps)) }
        }
        return sets
    }

    enum Goal: String, CaseIterable, Identifiable {
        case cut = "Sèche", maintain = "Maintien", leanBulk = "Prise de masse propre", bulk = "Prise de masse"
        var id: String { rawValue }
        var delta: Double {
            switch self {
            case .cut: return -0.18
            case .maintain: return 0
            case .leanBulk: return 0.08
            case .bulk: return 0.15
            }
        }
    }

    static func nutrition(bmr: Double, activity: Double, goal: Goal, weight: Double) -> (kcal: Double, protein: Double, fat: Double, carbs: Double) {
        let tdee = bmr * activity
        let kcal = tdee * (1 + goal.delta)
        let protein = weight * (goal == .cut ? 2.3 : 2.0)
        let fat = weight * 0.9
        let carbs = max(0, (kcal - protein * 4 - fat * 9) / 4)
        return (kcal, protein, fat, carbs)
    }
}
