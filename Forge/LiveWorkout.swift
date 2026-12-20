import Foundation
import ActivityKit
import SwiftData

/// Démarre, met à jour et termine l'activité en direct de la séance.
final class LiveWorkout {
    static let shared = LiveWorkout()

    private var activity: Activity<WorkoutActivityAttributes>?
    private var lastState: WorkoutActivityAttributes.ContentState?

    static func state(for session: WorkoutSession, restEnd: Date?, holdStart: Date?, holdTarget: Int) -> WorkoutActivityAttributes.ContentState {
        let working = session.sortedExercises.flatMap { e in e.sortedSets.filter { !$0.isWarmup }.map { (e, $0) } }
        let done = working.filter { $0.1.isDone }.count
        var exercise = "Séance terminée ?"
        var detail = "Toutes les séries sont validées"
        if let e = session.sortedExercises.first(where: { $0.sortedSets.contains { !$0.isDone && !$0.isWarmup } }) {
            let sets = e.sortedSets.filter { !$0.isWarmup }
            let index = (sets.firstIndex { !$0.isDone } ?? 0) + 1
            exercise = e.exerciseName
            var d = "Série \(index)/\(sets.count)"
            if let next = sets.first(where: { !$0.isDone }) {
                switch e.tracking {
                case .weight: d += " · \(Fmt.num(next.weight)) kg × \(next.reps)"
                case .bodyweight: d += " · \(next.reps) reps"
                case .time: d += " · \(next.reps) s"
                case .cardio, .activity: d += " · \(next.reps) min"
                }
            }
            detail = d
        }
        return .init(exercise: exercise, detail: detail, doneSets: done, totalSets: working.count,
                     restEnd: restEnd.flatMap { $0 > .now ? $0 : nil },
                     holdStart: holdStart, holdTarget: holdTarget)
    }

    /// Crée l'activité si besoin, sinon la met à jour.
    func sync(session: WorkoutSession, restEnd: Date? = nil, holdStart: Date? = nil, holdTarget: Int = 0) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = Self.state(for: session, restEnd: restEnd, holdStart: holdStart, holdTarget: holdTarget)

        if activity == nil {
            // Réutilise une activité déjà lancée (app relancée pendant la séance)
            activity = Activity<WorkoutActivityAttributes>.activities.first {
                $0.attributes.startDate == session.startDate && $0.activityState == .active
            }
        }

        if let activity {
            guard state != lastState else { return }
            lastState = state
            let content = ActivityContent(state: state, staleDate: nil)
            Task { await activity.update(content) }
        } else {
            // Ferme d'éventuelles activités orphelines d'une ancienne séance
            for old in Activity<WorkoutActivityAttributes>.activities {
                Task { await old.end(nil, dismissalPolicy: .immediate) }
            }
            let attributes = WorkoutActivityAttributes(sessionName: session.name, startDate: session.startDate)
            do {
                activity = try Activity.request(attributes: attributes,
                                                content: ActivityContent(state: state, staleDate: nil),
                                                pushType: nil)
                lastState = state
            } catch {
                activity = nil
            }
        }
    }

    func end() {
        let all = Activity<WorkoutActivityAttributes>.activities
        activity = nil
        lastState = nil
        for a in all {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Au lancement : termine l'activité s'il n'y a plus de séance en cours, sinon la remet à jour.
    func cleanup(context: ModelContext) {
        let active = (try? context.fetch(FetchDescriptor<WorkoutSession>(predicate: #Predicate<WorkoutSession> { $0.isActive == true }))) ?? []
        if let session = active.first {
            sync(session: session)
        } else {
            end()
        }
    }
}
