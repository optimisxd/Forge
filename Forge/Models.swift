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
        case .chest: return "figure.strengthtraining.traditional"
        case .back: return "figure.rower"
        case .shoulders: return "figure.arms.open"
        case .biceps, .triceps, .forearms: return "dumbbell.fill"
        case .quads, .hamstrings, .glutes, .calves: return "figure.step.training"
        case .abs: return "figure.core.training"
        case .cardio: return "heart.fill"
        case .fullBody: return "figure.cross.training"
        }
    }

    /// Catégorie pour l'équilibre poussée / tirage / jambes
    var pattern: MovementPattern {
        switch self {
        case .chest, .shoulders, .triceps: return .push
        case .back, .biceps, .forearms: return .pull
        case .quads, .hamstrings, .glutes, .calves: return .legs
        case .abs: return .core
        case .cardio, .fullBody: return .other
        }
    }
}

enum MovementPattern: String, CaseIterable {
    case push = "Poussée"
    case pull = "Tirage"
    case legs = "Jambes"
    case core = "Gainage"
    case other = "Autre"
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

/// Comment un exercice se mesure
enum Tracking: String, CaseIterable, Codable, Identifiable {
    case weight = "Charge × reps"
    case bodyweight = "Reps (poids du corps)"
    case time = "Durée (secondes)"
    case cardio = "Distance + durée"
    case activity = "Durée (minutes)"

    var id: String { rawValue }

    var valueLabel: String {
        switch self {
        case .weight: return "kg"
        case .bodyweight: return "+kg"
        case .time: return "+kg"
        case .cardio: return "km"
        case .activity: return ""
        }
    }

    var countLabel: String {
        switch self {
        case .weight, .bodyweight: return "reps"
        case .time: return "sec"
        case .cardio, .activity: return "min"
        }
    }

    var showsValue: Bool { self == .weight || self == .bodyweight || self == .cardio }
    var countsVolume: Bool { self == .weight }

    static func infer(name: String, muscleRaw: String, equipmentRaw: String? = nil) -> Tracking {
        let n = name.lowercased()
        if n.contains("basket") || n.contains("boxe") || n.contains("corde à sauter") { return .activity }
        if muscleRaw == MuscleGroup.cardio.rawValue { return .cardio }
        if n.contains("gainage") || n.contains("planche") { return .time }
        if equipmentRaw == Equipment.bodyweight.rawValue { return .bodyweight }
        let bw = ["pompes", "tractions", "dips", "burpees", "relevé", "crunch", "mountain", "nordic", "hyperextension", "russian twist", "glute bridge"]
        if equipmentRaw == nil, bw.contains(where: { n.contains($0) }) { return .bodyweight }
        return .weight
    }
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
    var trackingRaw: String = ""

    init(name: String, muscle: MuscleGroup, equipment: Equipment, instructions: String = "", isCustom: Bool = false, tracking: Tracking? = nil) {
        self.uuid = UUID()
        self.name = name
        self.muscleRaw = muscle.rawValue
        self.equipmentRaw = equipment.rawValue
        self.instructions = instructions
        self.isCustom = isCustom
        self.isFavorite = false
        self.trackingRaw = tracking?.rawValue ?? ""
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
    var equipment: Equipment { Equipment(rawValue: equipmentRaw) ?? .other }
    var tracking: Tracking {
        Tracking(rawValue: trackingRaw) ?? Tracking.infer(name: name, muscleRaw: muscleRaw, equipmentRaw: equipmentRaw)
    }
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
    var height: Double?
    var wrist: Double?
    var ankle: Double?
    var forearms: Double?
    var notes: String

    init(date: Date = .now) {
        self.date = date
        self.notes = ""
    }
}

// MARK: - Progress photos

@Model
final class ProgressPhoto {
    var date: Date
    @Attribute(.externalStorage) var imageData: Data?
    var pose: String
    var note: String
    var weight: Double?

    init(date: Date = .now, imageData: Data?, pose: String, note: String = "", weight: Double? = nil) {
        self.date = date
        self.imageData = imageData
        self.pose = pose
        self.note = note
        self.weight = weight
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
    var colorIndex: Int = 0
    var symbol: String = ""
    @Relationship(deleteRule: .cascade, inverse: \TemplateItem.template)
    var items: [TemplateItem] = []

    init(name: String, notes: String = "", weekdays: Set<Int> = [], colorIndex: Int = 0, symbol: String = "") {
        self.uuid = UUID()
        self.name = name
        self.notes = notes
        self.weekdaysRaw = weekdays.sorted().map(String.init).joined(separator: ",")
        self.createdAt = .now
        self.colorIndex = colorIndex
        self.symbol = symbol
    }

    /// Calendar weekdays (1 = dimanche ... 7 = samedi)
    var weekdays: Set<Int> {
        get { Set(weekdaysRaw.split(separator: ",").compactMap { Int($0) }) }
        set { weekdaysRaw = newValue.sorted().map(String.init).joined(separator: ",") }
    }

    var sortedItems: [TemplateItem] { items.sorted { $0.order < $1.order } }

    var displaySymbol: String { symbol.isEmpty ? "dumbbell.fill" : symbol }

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
    /// Reps (ou secondes / minutes selon le suivi). 0 = max
    var targetReps: Int
    var restSeconds: Int
    var repsMax: Int = 0
    var targetWeight: Double = 0
    var supersetGroup: Int = 0
    var notes: String = ""
    var trackingRaw: String = ""
    var template: WorkoutTemplate?

    init(order: Int, exercise: Exercise, sets: Int = 3, reps: Int = 10, repsMax: Int = 0, rest: Int = 90, weight: Double = 0, superset: Int = 0, notes: String = "") {
        self.order = order
        self.exerciseID = exercise.uuid
        self.exerciseName = exercise.name
        self.muscleRaw = exercise.muscleRaw
        self.targetSets = sets
        self.targetReps = reps
        self.restSeconds = rest
        self.repsMax = repsMax
        self.targetWeight = weight
        self.supersetGroup = superset
        self.notes = notes
        self.trackingRaw = exercise.tracking.rawValue
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
    var tracking: Tracking { Tracking(rawValue: trackingRaw) ?? Tracking.infer(name: exerciseName, muscleRaw: muscleRaw) }

    var repsText: String { Targets.text(min: targetReps, max: repsMax, tracking: tracking) }
}

enum Targets {
    static func text(min: Int, max: Int, tracking: Tracking) -> String {
        let unit: String
        switch tracking {
        case .time: unit = "s"
        case .cardio, .activity: unit = "min"
        default: unit = ""
        }
        if min == 0 { return "max" }
        let core = max > min ? "\(min)–\(max)" : "\(min)"
        return unit.isEmpty ? core : "\(core) \(unit)"
    }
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

    /// Séries de travail validées (hors échauffement), tous types
    var doneWorkingSets: [SetEntry] {
        exercises.flatMap { $0.sets }.filter { $0.isDone && !$0.isWarmup }
    }

    var volume: Double { exercises.reduce(0) { $0 + $1.volume } }
    var setCount: Int { doneWorkingSets.count }
    var repCount: Int {
        exercises.filter { $0.tracking == .weight || $0.tracking == .bodyweight }
            .flatMap(\.sets).filter { $0.isDone && !$0.isWarmup }
            .reduce(0) { $0 + $1.reps }
    }
}

@Model
final class SessionExercise {
    var order: Int
    var exerciseID: UUID
    var exerciseName: String
    var muscleRaw: String
    var restSeconds: Int
    var notes: String
    var trackingRaw: String = ""
    var supersetGroup: Int = 0
    var targetReps: Int = 0
    var repsMax: Int = 0
    var session: WorkoutSession?
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.parent)
    var sets: [SetEntry] = []

    init(order: Int, exerciseID: UUID, name: String, muscleRaw: String, rest: Int, tracking: Tracking, superset: Int = 0, targetReps: Int = 0, repsMax: Int = 0) {
        self.order = order
        self.exerciseID = exerciseID
        self.exerciseName = name
        self.muscleRaw = muscleRaw
        self.restSeconds = rest
        self.notes = ""
        self.trackingRaw = tracking.rawValue
        self.supersetGroup = superset
        self.targetReps = targetReps
        self.repsMax = repsMax
    }

    var muscle: MuscleGroup { MuscleGroup(rawValue: muscleRaw) ?? .fullBody }
    var tracking: Tracking { Tracking(rawValue: trackingRaw) ?? Tracking.infer(name: exerciseName, muscleRaw: muscleRaw) }
    var isCardio: Bool { tracking == .cardio || tracking == .activity }
    var sortedSets: [SetEntry] { sets.sorted { $0.order < $1.order } }
    var working: [SetEntry] { sets.filter { $0.isDone && !$0.isWarmup } }

    var bestE1RM: Double {
        guard tracking == .weight else { return 0 }
        return working.map { Stats.e1RM(weight: $0.weight, reps: $0.reps) }.max() ?? 0
    }

    var bestWeight: Double { working.map(\.weight).max() ?? 0 }
    var bestReps: Int { working.map(\.reps).max() ?? 0 }
    var totalReps: Int { working.reduce(0) { $0 + $1.reps } }

    /// Performance de référence selon le type : 1RM estimé, reps max, secondes max, minutes
    var performance: Double {
        switch tracking {
        case .weight: return bestE1RM
        case .bodyweight: return Double(bestReps)
        case .time: return Double(bestReps)
        case .cardio: return bestWeight > 0 ? bestWeight : Double(bestReps)
        case .activity: return Double(totalReps)
        }
    }

    var volume: Double {
        guard tracking == .weight else { return 0 }
        return working.reduce(0) { $0 + $1.weight * Double($1.reps) }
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
