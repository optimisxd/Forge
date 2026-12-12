import Foundation

struct PRRecord: Identifiable {
    let id = UUID()
    let exerciseID: UUID
    let name: String
    let e1RM: Double
    let weight: Double
    let reps: Int
    let date: Date
    let previous: Double
}

struct ExercisePoint: Identifiable {
    let id = UUID()
    let date: Date
    let e1RM: Double
    let bestWeight: Double
    let volume: Double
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

    // MARK: Week report

    static func report(weekStart: Date, sessions all: [WorkoutSession], body: [BodyEntry], planned: Int) -> WeekReport {
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let finished = all.filter { !$0.isActive }
        let week = finished.filter { $0.startDate >= weekStart && $0.startDate < end }.sorted { $0.startDate < $1.startDate }

        var muscle: [MuscleGroup: Int] = [:]
        for s in week {
            for e in s.exercises {
                let n = e.sets.filter { $0.isDone && !$0.isWarmup }.count
                if n > 0 { muscle[e.muscle, default: 0] += n }
            }
        }
        let muscleSets = muscle.map { MuscleCount(muscle: $0.key, sets: $0.value) }.sorted { $0.sets > $1.sets }

        // PRs : meilleur e1RM de la semaine > meilleur e1RM avant la semaine
        var bestBefore: [UUID: Double] = [:]
        for s in finished where s.startDate < weekStart {
            for e in s.exercises where !e.isCardio {
                bestBefore[e.exerciseID] = max(bestBefore[e.exerciseID] ?? 0, e.bestE1RM)
            }
        }
        var bestWeek: [UUID: PRRecord] = [:]
        for s in week {
            for e in s.exercises where !e.isCardio {
                for set in e.sets where set.isDone && !set.isWarmup {
                    let v = e1RM(weight: set.weight, reps: set.reps)
                    let prev = bestBefore[e.exerciseID] ?? 0
                    guard prev > 0, v > prev else { continue }
                    if v > (bestWeek[e.exerciseID]?.e1RM ?? 0) {
                        bestWeek[e.exerciseID] = PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, e1RM: v, weight: set.weight, reps: set.reps, date: s.startDate, previous: prev)
                    }
                }
            }
        }

        let weights = body.filter { $0.weight != nil }.sorted { $0.date < $1.date }
        let before = weights.last { $0.date < weekStart }?.weight
        let inWeek = weights.filter { $0.date >= weekStart && $0.date < end }
        let wStart = before ?? inWeek.first?.weight
        let wEnd = inWeek.last?.weight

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
            prs: bestWeek.values.sorted { $0.e1RM > $1.e1RM },
            weightStart: wStart,
            weightEnd: wEnd
        )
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
                let best = entries.map(\.bestE1RM).max() ?? 0
                let bw = entries.map(\.bestWeight).max() ?? 0
                let vol = entries.reduce(0) { $0 + $1.volume }
                guard best > 0 || bw > 0 || vol > 0 else { return nil }
                return ExercisePoint(date: s.startDate, e1RM: best, bestWeight: bw, volume: vol)
            }
    }

    static func allTimeRecords(sessions: [WorkoutSession]) -> [PRRecord] {
        var best: [UUID: PRRecord] = [:]
        for s in sessions where !s.isActive {
            for e in s.exercises where !e.isCardio {
                for set in e.sets where set.isDone && !set.isWarmup {
                    let v = e1RM(weight: set.weight, reps: set.reps)
                    if v > (best[e.exerciseID]?.e1RM ?? 0) {
                        best[e.exerciseID] = PRRecord(exerciseID: e.exerciseID, name: e.exerciseName, e1RM: v, weight: set.weight, reps: set.reps, date: s.startDate, previous: 0)
                    }
                }
            }
        }
        return best.values.sorted { $0.e1RM > $1.e1RM }
    }

    static func plannedPerWeek(templates: [WorkoutTemplate]) -> Int {
        Set(templates.flatMap { $0.weekdays }).count
    }

    static func templates(for weekday: Int, in templates: [WorkoutTemplate]) -> [WorkoutTemplate] {
        templates.filter { $0.weekdays.contains(weekday) }.sorted { $0.name < $1.name }
    }

    static func lastSets(for exerciseID: UUID, in history: [WorkoutSession]) -> [SetEntry] {
        for s in history where !s.isActive {
            if let e = s.exercises.first(where: { $0.exerciseID == exerciseID }) {
                return e.sortedSets.filter { $0.isDone }
            }
        }
        return []
    }
}
