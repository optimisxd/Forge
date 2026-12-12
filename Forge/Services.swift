import Foundation
import SwiftData
import SwiftUI
import UserNotifications

// MARK: - Navigation

enum AppTab: Hashable {
    case home, plan, progress, body, report
}

@Observable
final class AppRouter {
    static let shared = AppRouter()
    var tab: AppTab = .home
    var showWorkout = false
    var finishedSessionID: UUID?
}

// MARK: - Workouts

enum WorkoutFactory {
    static func start(template: WorkoutTemplate?, context: ModelContext, history: [WorkoutSession]) -> WorkoutSession {
        let session = WorkoutSession(name: template?.name ?? "Séance libre", templateID: template?.uuid)
        context.insert(session)
        if let template {
            for item in template.sortedItems {
                let entry = SessionExercise(order: item.order, exerciseID: item.exerciseID, name: item.exerciseName, muscleRaw: item.muscleRaw,
                                            rest: item.restSeconds, tracking: item.tracking, superset: item.supersetGroup,
                                            targetReps: item.targetReps, repsMax: item.repsMax)
                entry.notes = item.notes
                session.exercises.append(entry)
                let prev = Stats.lastSets(for: item.exerciseID, in: history).filter { !$0.isWarmup }
                for i in 0..<max(1, item.targetSets) {
                    let p = i < prev.count ? prev[i] : prev.last
                    let weight = p?.weight ?? item.targetWeight
                    let reps = p?.reps ?? (item.targetReps > 0 ? item.targetReps : 10)
                    entry.sets.append(SetEntry(order: i, weight: weight, reps: reps))
                }
            }
        }
        try? context.save()
        AppRouter.shared.showWorkout = true
        return session
    }

    static func repeatSession(_ old: WorkoutSession, context: ModelContext) -> WorkoutSession {
        let session = WorkoutSession(name: old.name, templateID: old.templateID)
        context.insert(session)
        for e in old.sortedExercises {
            let entry = SessionExercise(order: e.order, exerciseID: e.exerciseID, name: e.exerciseName, muscleRaw: e.muscleRaw,
                                        rest: e.restSeconds, tracking: e.tracking, superset: e.supersetGroup,
                                        targetReps: e.targetReps, repsMax: e.repsMax)
            entry.notes = e.notes
            session.exercises.append(entry)
            for s in e.sortedSets {
                entry.sets.append(SetEntry(order: s.order, weight: s.weight, reps: s.reps, isWarmup: s.isWarmup))
            }
        }
        try? context.save()
        AppRouter.shared.showWorkout = true
        return session
    }

    static func addExercises(_ exercises: [Exercise], to session: WorkoutSession, history: [WorkoutSession], defaultRest: Int) {
        var order = (session.exercises.map(\.order).max() ?? -1) + 1
        for ex in exercises {
            let t = ex.tracking
            let entry = SessionExercise(order: order, exerciseID: ex.uuid, name: ex.name, muscleRaw: ex.muscleRaw,
                                        rest: (t == .activity || t == .cardio) ? 0 : defaultRest, tracking: t)
            session.exercises.append(entry)
            let prev = Stats.lastSets(for: ex.uuid, in: history).filter { !$0.isWarmup }
            let n = max(prev.count, (t == .activity || t == .cardio) ? 1 : 3)
            for i in 0..<n {
                let p = i < prev.count ? prev[i] : prev.last
                let defaultCount: Int
                switch t {
                case .time: defaultCount = 30
                case .cardio, .activity: defaultCount = 30
                default: defaultCount = 10
                }
                entry.sets.append(SetEntry(order: i, weight: p?.weight ?? 0, reps: p?.reps ?? defaultCount))
            }
            order += 1
        }
    }

    /// Termine la séance : supprime les séries non validées et les exercices vides
    static func finish(_ session: WorkoutSession, context: ModelContext) {
        for e in session.exercises {
            for s in e.sets where !s.isDone {
                context.delete(s)
            }
        }
        for e in session.exercises where e.sets.allSatisfy({ !$0.isDone }) {
            context.delete(e)
        }
        session.endDate = .now
        session.isActive = false
        try? context.save()
        NotificationManager.shared.cancelRest()
        NotificationManager.shared.scheduleInactivity(after: .now)
        AppRouter.shared.showWorkout = false
        AppRouter.shared.finishedSessionID = session.uuid
        WidgetSync.update(context: context)
    }
}

// MARK: - Notifications

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()
    private var defaults: UserDefaults { .standard }

    func requestAuthorization(completion: (@MainActor (Bool) -> Void)? = nil) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor in completion?(granted) }
        }
    }

    // Affiche les notifs même quand l'app est ouverte
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    // Tap sur une notif → onglet correspondant
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let tab = response.notification.request.content.userInfo["tab"] as? String
        DispatchQueue.main.async {
            switch tab {
            case "report": AppRouter.shared.tab = .report
            case "body": AppRouter.shared.tab = .body
            case "workout": AppRouter.shared.showWorkout = true
            default: AppRouter.shared.tab = .home
            }
        }
        completionHandler()
    }

    private func content(_ title: String, _ body: String, tab: String) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        c.userInfo = ["tab": tab]
        return c
    }

    private func weekly(id: String, weekday: Int, minutes: Int, content: UNMutableNotificationContent) {
        var dc = DateComponents()
        dc.weekday = weekday
        dc.hour = minutes / 60
        dc.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func rescheduleAll(context: ModelContext) {
        let ids = (1...7).map { "train-\($0)" } + ["weekly-report", "weigh-in"]
        center.removePendingNotificationRequests(withIdentifiers: ids)

        let templates = (try? context.fetch(FetchDescriptor<WorkoutTemplate>())) ?? []

        if defaults.bool(forKey: Prefs.notifTraining) {
            let time = defaults.integer(forKey: Prefs.notifTrainingTime)
            for wd in 1...7 {
                let names = Stats.templates(for: wd, in: templates).map(\.name)
                guard !names.isEmpty else { continue }
                let list = names.joined(separator: " + ")
                weekly(id: "train-\(wd)", weekday: wd, minutes: time,
                       content: content("C'est l'heure : \(list) 💪", "Ta séance du jour t'attend. Ouvre Forge pour la lancer.", tab: "home"))
            }
        }

        if defaults.bool(forKey: Prefs.notifReport) {
            weekly(id: "weekly-report", weekday: defaults.integer(forKey: Prefs.notifReportDay),
                   minutes: defaults.integer(forKey: Prefs.notifReportTime),
                   content: content("Ton bilan de la semaine est prêt 📊", "Volume, records, poids, régularité : viens voir comment s'est passée ta semaine.", tab: "report"))
        }

        if defaults.bool(forKey: Prefs.notifWeigh) {
            weekly(id: "weigh-in", weekday: defaults.integer(forKey: Prefs.notifWeighDay),
                   minutes: defaults.integer(forKey: Prefs.notifWeighTime),
                   content: content("Pesée hebdo ⚖️", "Monte sur la balance à jeun et note ton poids et tes mensurations.", tab: "body"))
        }

        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate, order: .reverse)]))) ?? []
        if let last = sessions.first(where: { !$0.isActive }) {
            scheduleInactivity(after: last.startDate)
        }
    }

    func scheduleInactivity(after date: Date) {
        center.removePendingNotificationRequests(withIdentifiers: ["inactivity"])
        guard defaults.bool(forKey: Prefs.notifInactivity) else { return }
        let days = max(1, defaults.integer(forKey: Prefs.notifInactivityDays))
        guard var fire = Calendar.current.date(byAdding: .day, value: days, to: date) else { return }
        fire = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: fire) ?? fire
        guard fire > .now else { return }
        let dc = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
        center.add(UNNotificationRequest(identifier: "inactivity",
                                         content: content("\(days) jours sans séance 👀", "La régularité fait les résultats. On s'y remet aujourd'hui ?", tab: "home"),
                                         trigger: trigger))
    }

    func scheduleRest(seconds: Int, exercise: String) {
        cancelRest()
        guard defaults.bool(forKey: Prefs.notifRest), seconds > 0 else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        center.add(UNNotificationRequest(identifier: "rest",
                                         content: content("Repos terminé ⏱️", "Série suivante : \(exercise)", tab: "workout"),
                                         trigger: trigger))
    }

    func cancelRest() {
        center.removePendingNotificationRequests(withIdentifiers: ["rest"])
        center.removeDeliveredNotifications(withIdentifiers: ["rest"])
    }
}

// MARK: - Export CSV

enum Exporter {
    static func makeCSV(context: ModelContext) -> URL? {
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate)]))) ?? []
        let body = (try? context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let iso = ISO8601DateFormatter()

        var s = "date;seance;exercice;muscle;serie;poids;reps;echauffement;e1rm\n"
        for ses in sessions where !ses.isActive {
            for e in ses.sortedExercises {
                for (i, set) in e.sortedSets.enumerated() where set.isDone {
                    let e1 = e.tracking == .weight ? Stats.e1RM(weight: set.weight, reps: set.reps) : 0
                    s += "\(iso.string(from: ses.startDate));\(ses.name);\(e.exerciseName);\(e.muscleRaw);\(i + 1);\(set.weight);\(set.reps);\(set.isWarmup ? 1 : 0);\(String(format: "%.1f", e1))\n"
                }
            }
        }
        var b = "date;poids;masse_grasse;taille;poitrine;bras;cuisses;hanches;cou;mollets;epaules\n"
        func v(_ d: Double?) -> String { d.map { String($0) } ?? "" }
        for e in body {
            b += "\(iso.string(from: e.date));\(v(e.weight));\(v(e.bodyFat));\(v(e.waist));\(v(e.chest));\(v(e.arms));\(v(e.thighs));\(v(e.hips));\(v(e.neck));\(v(e.calves));\(v(e.shoulders))\n"
        }

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ForgeExport", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("forge-seances.csv")
        let url2 = dir.appendingPathComponent("forge-corps.csv")
        do {
            try s.write(to: url, atomically: true, encoding: .utf8)
            try b.write(to: url2, atomically: true, encoding: .utf8)
        } catch { return nil }
        return url
    }

    static var bodyURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("ForgeExport/forge-corps.csv")
    }
}
