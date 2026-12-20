import Foundation
import ActivityKit

/// Activité en direct (Dynamic Island + écran verrouillé) pendant une séance.
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Exercice en cours (première série pas encore validée)
        var exercise: String
        /// « Série 2/4 · 60 kg × 8 »
        var detail: String
        var doneSets: Int
        var totalSets: Int
        /// Fin du repos en cours
        var restEnd: Date?
        /// Minuteur (planche, gainage…) : début du chrono et durée visée en secondes
        var holdStart: Date?
        var holdTarget: Int

        var progress: Double { totalSets > 0 ? Double(doneSets) / Double(totalSets) : 0 }
        var holdEnd: Date? {
            guard let s = holdStart, holdTarget > 0 else { return nil }
            return s.addingTimeInterval(TimeInterval(holdTarget))
        }
    }

    var sessionName: String
    var startDate: Date
}
