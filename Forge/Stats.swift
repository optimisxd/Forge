import Foundation

struct PRRecord: Identifiable {
    let id = UUID()
    let exerciseID: UUID
    let name: String
    let muscle: MuscleGroup
    let tracking: Tracking
    let value: Double
    let weight: Double
    let reps: Int
    let date: Date
    let previous: Double

    var e1RM: Double { value }
}

struct ExercisePoint: Identifiable {
    let id = UUID()
    let date: Date
    let performance: Double
    let bestWeight: Double
    let volume: Double
}

struct ExerciseProgress: Identifiable {
    var id: UUID { exerciseID }
    let exerciseID: UUID
    let name: String
    let muscle: MuscleGroup
    let tracking: Tracking
    let points: [ExercisePoint]
    let start: Double
    let current: Double
    let best: Double

    var change: Double { current - start }
    var changePct: Double { start > 0 ? (current - start) / start * 100 : 0 }
    var lastDate: Date? { points.last?.date }
}

struct WeekVolume: Identifiable {
    let id = UUID()
    let weekStart: Date
    let volume: Double
    let sessions: Int
    let sets: Int
}

struct MuscleCount: Identifiable {
    let id = UUID()
    let muscle: MuscleGroup
    let sets: Int
}

struct PatternCount: Identifiable {
    let id = UUID()
    let pattern: MovementPattern
    let sets: Int
}

struct DayActivity: Identifiable {
    var id: Date { date }
    let date: Date
    let sessions: Int
    let sets: Int
}

struct WeekReport {
    let start: Date
    let end: Date
    let sessions: [WorkoutSession]
    let planned: Int
    let volume: Double
    let sets: Int
    let reps: Int
    let duration: TimeInterval
    let muscleSets: [MuscleCount]
    let prs: [PRRecord]
    let weightStart: Double?
    let weightEnd: Double?

    var weightDelta: Double? {
        guard let a = weightStart, let b = weightEnd else { return nil }
        return b - a
    }
}

enum Stats {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        c.locale = Locale(identifier: "fr_CH")
        return c
    }

    /// Lundi → dimanche, en numéros Calendar (1 = dimanche)
    static let weekOrder: [Int] = [2, 3, 4, 5, 6, 7, 1]

    static func dayName(_ weekday: Int, short: Bool = false) -> String {
        let names = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"]
        let n = names[max(0, min(6, weekday - 1))]
        return short ? String(n.prefix(3)) : n
    }

    static func startOfWeek(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func e1RM(weight: Double, reps: Int) -> Double {
        guard reps > 0, weight > 0 else { return 0 }
        if reps == 1 { return weight }
        return weight * (1 + Double(reps) / 30.0)
    }

    static func bmi(weight: Double, heightCm: Double) -> Double? {
        guard heightCm > 0 else { return nil }
        let h = heightCm / 100
        return weight / (h * h)
    }

    static func ffmi(weight: Double, bodyFat: Double, heightCm: Double) -> Double? {
        guard heightCm > 0 else { return nil }
        let h = heightCm / 100
        let lean = weight * (1 - bodyFat / 100)
        return lean / (h * h) + 6.1 * (1.8 - h)
    }

    static func perfText(_ v: Double, _ t: Tracking) -> String {
        switch t {
        case .weight: return Fmt.kg(v)
        case .bodyweight: return "\(Int(v)) reps"
        case .time: return "\(Int(v)) s"
        case .cardio: return "\(Fmt.num(v)) km"
        case .activity: return "\(Int(v)) min"
        }
    }

    static func perfLabel(_ t: Tracking) -> String {
        switch t {
        case .weight: return "1RM estimé"
        case .bodyweight: return "Reps max"
        case .time: return "Durée max"
        case .cardio: return "Distance"
        case .activity: return "Durée"
        }
    }

    static func setText(_ s: SetEntry, _ t: Tracking) -> String {
        switch t {
        case .weight: return "\(Fmt.num(s.weight))×\(s.reps)"
        case .bodyweight: return s.weight > 0 ? "\(s.reps) (+\(Fmt.num(s.weight)))" : "\(s.reps)"
        case .time: return "\(s.reps)s"
        case .cardio: return s.weight > 0 ? "\(Fmt.num(s.weight))km·\(s.reps)′" : "\(s.reps)′"
        case .activity: return "\(s.reps) min"
        }
    }

    // MARK: Week report

    static func report(weekStart: Date, sessions all: [WorkoutSession], body: [BodyEntry], planned: Int) -> WeekReport {
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let finished = all.filter { !$0.isActive }
        let week = finished.filter { $0.startDate >= weekStart && $0.startDate < end }.sorted { $0.startDate < $1.startDate }

        var muscle: [MuscleGroup: Int] = [:]
        for s in week {
            for e in s.exercises where e.tracking != .activity && e.tracking != .cardio {
                let n = e.working.count
                if n > 0 { muscle[e.muscle, default: 0] += n }
            }
        }
        let muscleSets = muscle.map { MuscleCount(muscle: $0.key, sets: $0.value) }.sorted { $0.sets > $1.sets }

        var bestBefore: [UUID: Double] = [:]
        for s in finished where s.startDate < weekStart {
            for e in s.exercises {
                bestBefore[e.exerciseID] = max(bestBefore[e.exerciseID] ?? 0, e.performance)
            }
        }
        var bestWeek: [UUID: PRRecord] = [:]
        for s in week {
            for e in s.exercises where e.tracking != .activity {
                let v = e.performance
                let prev = bestBefore[e.exerciseID] ?? 0
                guard prev > 0, v > prev, v > (bestWeek[e.exerciseID]?.value ?? 0) else { continue }
                let top = topSet(e)
                bestWeek[e.exerciseID] = PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, muscle: e.muscle, tracking: e.tracking, value: v, weight: top?.weight ?? 0, reps: top?.reps ?? 0, date: s.startDate, previous: prev)
            }
        }

        let weights = body.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        let before = weights.last { $0.date < weekStart }?.weight
        let inWeek = weights.filter { $0.date >= weekStart && $0.date < end }

        return WeekReport(
            start: weekStart,
            end: end,
            sessions: week,
            planned: planned,
            volume: week.reduce(0) { $0 + $1.volume },
            sets: week.reduce(0) { $0 + $1.setCount },
            reps: week.reduce(0) { $0 + $1.repCount },
            duration: week.reduce(0) { $0 + $1.duration },
            muscleSets: muscleSets,
            prs: bestWeek.values.sorted { $0.date < $1.date },
            weightStart: before ?? inWeek.first?.weight,
            weightEnd: inWeek.last?.weight
        )
    }

    static func topSet(_ e: SessionExercise) -> SetEntry? {
        switch e.tracking {
        case .weight: return e.working.max { e1RM(weight: $0.weight, reps: $0.reps) < e1RM(weight: $1.weight, reps: $1.reps) }
        default: return e.working.max { $0.reps < $1.reps }
        }
    }

    static func weeklyVolumes(sessions: [WorkoutSession], weeks: Int) -> [WeekVolume] {
        let current = startOfWeek(.now)
        let finished = sessions.filter { !$0.isActive }
        return (0..<weeks).reversed().compactMap { i -> WeekVolume? in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -i, to: current),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let w = finished.filter { $0.startDate >= start && $0.startDate < end }
            return WeekVolume(weekStart: start, volume: w.reduce(0) { $0 + $1.volume }, sessions: w.count, sets: w.reduce(0) { $0 + $1.setCount })
        }
    }

    static func weekStreak(sessions: [WorkoutSession]) -> Int {
        let finished = sessions.filter { !$0.isActive }
        let weeks = Set(finished.map { startOfWeek($0.startDate) })
        var cursor = startOfWeek(.now)
        if !weeks.contains(cursor) {
            cursor = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) ?? cursor
        }
        var streak = 0
        while weeks.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    static func history(for exerciseID: UUID, sessions: [WorkoutSession]) -> [ExercisePoint] {
        sessions.filter { !$0.isActive }
            .sorted { $0.startDate < $1.startDate }
            .compactMap { s -> ExercisePoint? in
                let entries = s.exercises.filter { $0.exerciseID == exerciseID }
                guard !entries.isEmpty else { return nil }
                let perf = entries.map(\.performance).max() ?? 0
                guard perf > 0 else { return nil }
                return ExercisePoint(date: s.startDate, performance: perf, bestWeight: entries.map(\.bestWeight).max() ?? 0, volume: entries.reduce(0) { $0 + $1.volume })
            }
    }

    /// Progression par exercice sur une fenêtre (jours). nil = depuis le début
    static func progress(sessions: [WorkoutSession], days: Int?) -> [ExerciseProgress] {
        let since = days.flatMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) } ?? .distantPast
        var meta: [UUID: (String, MuscleGroup, Tracking)] = [:]
        for s in sessions where !s.isActive {
            for e in s.exercises where e.tracking != .activity && meta[e.exerciseID] == nil {
                meta[e.exerciseID] = (e.exerciseName, e.muscle, e.tracking)
            }
        }
        return meta.compactMap { id, m -> ExerciseProgress? in
            let all = history(for: id, sessions: sessions)
            guard let lastPoint = all.last else { return nil }
            let window = all.filter { $0.date >= since }
            guard !window.isEmpty else { return nil }
            // point de départ : dernière perf avant la fenêtre, sinon première de la fenêtre
            let startPoint = all.last { $0.date < since } ?? window.first!
            return ExerciseProgress(exerciseID: id, name: m.0, muscle: m.1, tracking: m.2, points: all,
                                    start: startPoint.performance, current: lastPoint.performance,
                                    best: all.map(\.performance).max() ?? 0)
        }
        .sorted { $0.changePct > $1.changePct }
    }

    /// Activité par jour sur les N dernières semaines (pour la heatmap)
    static func activity(sessions: [WorkoutSession], weeks: Int) -> [[DayActivity]] {
        let cal = calendar
        let thisWeek = startOfWeek(.now)
        let finished = sessions.filter { !$0.isActive }
        var byDay: [Date: (Int, Int)] = [:]
        for s in finished {
            let d = cal.startOfDay(for: s.startDate)
            let cur = byDay[d] ?? (0, 0)
            byDay[d] = (cur.0 + 1, cur.1 + s.setCount)
        }
        return (0..<weeks).reversed().map { w in
            let start = cal.date(byAdding: .weekOfYear, value: -w, to: thisWeek) ?? thisWeek
            return (0..<7).map { d in
                let day = cal.date(byAdding: .day, value: d, to: start) ?? start
                let v = byDay[cal.startOfDay(for: day)] ?? (0, 0)
                return DayActivity(date: day, sessions: v.0, sets: v.1)
            }
        }
    }

    static func patternBalance(sessions: [WorkoutSession], days: Int) -> [PatternCount] {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .distantPast
        var counts: [MovementPattern: Int] = [:]
        for s in sessions where !s.isActive && s.startDate >= since {
            for e in s.exercises where e.tracking != .activity && e.tracking != .cardio {
                counts[e.muscle.pattern, default: 0] += e.working.count
            }
        }
        return MovementPattern.allCases.filter { $0 != .other }.map { PatternCount(pattern: $0, sets: counts[$0] ?? 0) }
    }

    static func muscleSets(sessions: [WorkoutSession], days: Int) -> [MuscleCount] {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .distantPast
        var counts: [MuscleGroup: Int] = [:]
        for s in sessions where !s.isActive && s.startDate >= since {
            for e in s.exercises where e.tracking != .activity && e.tracking != .cardio {
                counts[e.muscle, default: 0] += e.working.count
            }
        }
        return counts.map { MuscleCount(muscle: $0.key, sets: $0.value) }.sorted { $0.sets > $1.sets }
    }

    /// Tous les records battus, dans l'ordre chronologique
    static func prTimeline(sessions: [WorkoutSession]) -> [PRRecord] {
        var best: [UUID: Double] = [:]
        var out: [PRRecord] = []
        for s in sessions.filter({ !$0.isActive }).sorted(by: { $0.startDate < $1.startDate }) {
            for e in s.exercises where e.tracking != .activity {
                let v = e.performance
                let prev = best[e.exerciseID] ?? 0
                if v > prev {
                    if prev > 0 {
                        let top = topSet(e)
                        out.append(PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, muscle: e.muscle, tracking: e.tracking, value: v, weight: top?.weight ?? 0, reps: top?.reps ?? 0, date: s.startDate, previous: prev))
                    }
                    best[e.exerciseID] = v
                }
            }
        }
        return out
    }

    static func allTimeRecords(sessions: [WorkoutSession]) -> [PRRecord] {
        var best: [UUID: PRRecord] = [:]
        for s in sessions where !s.isActive {
            for e in s.exercises where e.tracking == .weight {
                let v = e.bestE1RM
                if v > (best[e.exerciseID]?.value ?? 0), let top = topSet(e) {
                    best[e.exerciseID] = PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, muscle: e.muscle, tracking: e.tracking, value: v, weight: top.weight, reps: top.reps, date: s.startDate, previous: 0)
                }
            }
        }
        return best.values.sorted { $0.value > $1.value }
    }

    static func plannedPerWeek(templates: [WorkoutTemplate]) -> Int {
        Set(templates.flatMap { $0.weekdays }).count
    }

    static func templates(for weekday: Int, in templates: [WorkoutTemplate]) -> [WorkoutTemplate] {
        templates.filter { $0.weekdays.contains(weekday) }.sorted { $0.colorIndex < $1.colorIndex }
    }

    static func lastEntry(for exerciseID: UUID, in history: [WorkoutSession]) -> SessionExercise? {
        for s in history.sorted(by: { $0.startDate > $1.startDate }) where !s.isActive {
            if let e = s.exercises.first(where: { $0.exerciseID == exerciseID && !$0.working.isEmpty }) {
                return e
            }
        }
        return nil
    }

    static func lastSets(for exerciseID: UUID, in history: [WorkoutSession]) -> [SetEntry] {
        lastEntry(for: exerciseID, in: history)?.sortedSets.filter { $0.isDone } ?? []
    }
}

// MARK: - Coach (double progression)

enum Coach {
    static func increment(for name: String) -> Double {
        let n = name.lowercased()
        if n.contains("haltère") || n.contains("élévation") || n.contains("curl") || n.contains("oiseau") || n.contains("écarté") { return 1 }
        if n.contains("poulie") || n.contains("machine") || n.contains("extension") || n.contains("face pull") { return 2.5 }
        return 2.5
    }

    /// Conseil pour la prochaine séance, basé sur la dernière fois
    static func advice(name: String, tracking: Tracking, targetReps: Int, repsMax: Int, last: [SetEntry]) -> String? {
        let work = last.filter { !$0.isWarmup }
        guard !work.isEmpty else { return nil }
        let top = repsMax > targetReps ? repsMax : targetReps
        switch tracking {
        case .weight:
            guard targetReps > 0 else { return nil }
            let w = work.map(\.weight).max() ?? 0
            if work.allSatisfy({ $0.reps >= top }) {
                return "⬆︎ Haut de fourchette atteint partout : passe à \(Fmt.num(w + increment(for: name))) kg"
            }
            if work.contains(where: { $0.reps < targetReps }) {
                return "Garde \(Fmt.num(w)) kg et vise \(targetReps) reps minimum sur chaque série"
            }
            return "Garde \(Fmt.num(w)) kg, ajoute 1 rep par série (objectif \(top))"
        case .bodyweight:
            let best = work.map(\.reps).max() ?? 0
            if targetReps == 0 { return "Record à battre : \(best) reps. Une de plus ?" }
            if work.allSatisfy({ $0.reps >= top }) { return "⬆︎ Fourchette maîtrisée : ralentis le tempo ou ajoute du lest" }
            return "Dernière fois : \(work.map { String($0.reps) }.joined(separator: " / ")) reps"
        case .time:
            let best = work.map(\.reps).max() ?? 0
            if targetReps > 0 && work.allSatisfy({ $0.reps >= targetReps }) { return "⬆︎ Tenu partout : vise \(targetReps + 10) s" }
            return "Record : \(best) s"
        case .cardio, .activity:
            return nil
        }
    }
}
