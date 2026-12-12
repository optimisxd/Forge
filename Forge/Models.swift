import Foundation
import SwiftData

// MARK: - Enums

enum MuscleGroup: String, CaseIterable, Codable, Identifiable {
    case chest = "Pectoraux"
    case back = "Dos"
    case shoulders = "Épaules"
    case biceps = "Biceps"
    case triceps = "Triceps"
    case forearms = "Avant-bras"
    case quads = "Quadriceps"
    case hamstrings = "Ischios"
    case glutes = "Fessiers"
    case calves = "Mollets"
    case abs = "Abdos"
    case cardio = "Cardio"
    case fullBody = "Full body"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .chest, .back, .shoulders: return "figure.strengthtraining.traditional"
        case .biceps, .triceps, .forearms: return "dumbbell.fill"
        case .quads, .hamstrings, .glutes, .calves: return "figure.step.training"
        case .abs: return "figure.core.training"
        case .cardio: return "heart.fill"
        case .fullBody: return "figure.cross.training"
        }
    }
}

enum Equipment: String, CaseIterable, Codable, Identifiable {
    case barbell = "Barre"
    case dumbbell = "Haltères"
    case machine = "Machine"
    case cable = "Poulie"
    case bodyweight = "Poids du corps"
    case kettlebell = "Kettlebell"
    case band = "Élastique"
    case smith = "Smith"
    case other = "Autre"

    var id: String { rawValue }
}

// MARK: - Exercise

@Model
final class Exercise {
    var uuid: UUID
    var name: String
    var muscleRaw: String
    var equipmentRaw: String
    var instructions: String
    var isCustom: Bool
    var isFavorite: Bool

    init(name: String, muscle: MuscleGroup, equipment: Equipment, instructions: String = "", isCustom: Bool = false) {
        self.uuid = UUID()
        self.name = name
        self.muscleRaw = muscle.rawValue
        self.equipmentRaw = equipment.rawValue
        self.instructions = instructions
        self.isCustom = isCustom
        self.isFavorite = false
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
    var equipment: Equipment { Equipment(rawValue: equipmentRaw) ?? .other }
    var isCardio: Bool { muscle == .cardio }
}

// MARK: - Body measurements

@Model
final class BodyEntry {
    var date: Date
    var weight: Double?
    var bodyFat: Double?
    var waist: Double?
    var chest: Double?
    var arms: Double?
    var thighs: Double?
    var hips: Double?
    var neck: Double?
    var calves: Double?
    var shoulders: Double?
    var notes: String

    init(date: Date = .now) {
        self.date = date
        self.notes = ""
    }
}

// MARK: - Templates (routines)

@Model
final class WorkoutTemplate {
    var uuid: UUID
    var name: String
    var notes: String
    var weekdaysRaw: String
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \TemplateItem.template)
    var items: [TemplateItem] = []

    init(name: String, notes: String = "", weekdays: Set<Int> = []) {
        self.uuid = UUID()
        self.name = name
        self.notes = notes
        self.weekdaysRaw = weekdays.sorted().map(String.init).joined(separator: ",")
        self.createdAt = .now
    }

    /// Calendar weekdays (1 = dimanche ... 7 = samedi)
    var weekdays: Set<Int> {
        get { Set(weekdaysRaw.split(separator: ",").compactMap { Int($0) }) }
        set { weekdaysRaw = newValue.sorted().map(String.init).joined(separator: ",") }
    }

    var sortedItems: [TemplateItem] { items.sorted { $0.order < $1.order } }

    func toggle(_ weekday: Int) {
        var w = weekdays
        if w.contains(weekday) {
            w.remove(weekday)
        } else {
            w.insert(weekday)
        }
        weekdays = w
    }
}

@Model
final class TemplateItem {
    var order: Int
    var exerciseID: UUID
    var exerciseName: String
    var muscleRaw: String
    var targetSets: Int
    var targetReps: Int
    var restSeconds: Int
    var template: WorkoutTemplate?

    init(order: Int, exercise: Exercise, sets: Int = 3, reps: Int = 10, rest: Int = 90) {
        self.order = order
        self.exerciseID = exercise.uuid
        self.exerciseName = exercise.name
        self.muscleRaw = exercise.muscleRaw
        self.targetSets = sets
        self.targetReps = reps
        self.restSeconds = rest
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
}

// MARK: - Sessions

@Model
final class WorkoutSession {
    var uuid: UUID
    var name: String
    var startDate: Date
    var endDate: Date?
    var isActive: Bool
    var notes: String
    var templateID: UUID?
    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise] = []

    init(name: String, templateID: UUID? = nil) {
        self.uuid = UUID()
        self.name = name
        self.startDate = .now
        self.isActive = true
        self.notes = ""
        self.templateID = templateID
    }

    var sortedExercises: [SessionExercise] { exercises.sorted { $0.order < $1.order } }

    var duration: TimeInterval { (endDate ?? .now).timeIntervalSince(startDate) }

    var workingSets: [SetEntry] {
        exercises.filter { !$0.isCardio }.flatMap { $0.sets }.filter { $0.isDone && !$0.isWarmup }
    }

    var volume: Double { workingSets.reduce(0) { $0 + $1.weight * Double($1.reps) } }
    var setCount: Int { workingSets.count }
    var repCount: Int { workingSets.reduce(0) { $0 + $1.reps } }
}

@Model
final class SessionExercise {
    var order: Int
    var exerciseID: UUID
    var exerciseName: String
    var muscleRaw: String
    var restSeconds: Int
    var notes: String
    var session: WorkoutSession?
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.parent)
    var sets: [SetEntry] = []

    init(order: Int, exerciseID: UUID, name: String, muscleRaw: String, rest: Int) {
        self.order = order
        self.exerciseID = exerciseID
        self.exerciseName = name
        self.muscleRaw = muscleRaw
        self.restSeconds = rest
        self.notes = ""
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
    var isCardio: Bool { muscle == .cardio }
    var sortedSets: [SetEntry] { sets.sorted { $0.order < $1.order } }

    var bestE1RM: Double {
        guard !isCardio else { return 0 }
        return sets.filter { $0.isDone && !$0.isWarmup }.map { Stats.e1RM(weight: $0.weight, reps: $0.reps) }.max() ?? 0
    }

    var bestWeight: Double {
        sets.filter { $0.isDone && !$0.isWarmup }.map(\.weight).max() ?? 0
    }

    var volume: Double {
        guard !isCardio else { return 0 }
        return sets.filter { $0.isDone && !$0.isWarmup }.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
}

@Model
final class SetEntry {
    var order: Int
    var weight: Double
    var reps: Int
    var rpe: Double?
    var isDone: Bool
    var isWarmup: Bool
    var parent: SessionExercise?

    init(order: Int, weight: Double = 0, reps: Int = 10, isWarmup: Bool = false) {
        self.order = order
        self.weight = weight
        self.reps = reps
        self.isDone = false
        self.isWarmup = isWarmup
    }
}
