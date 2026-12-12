import Foundation
import SwiftData
import WidgetKit

enum WidgetSync {
    static func update(context: ModelContext) {
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate, order: .reverse)]))) ?? []
        let templates = (try? context.fetch(FetchDescriptor<WorkoutTemplate>())) ?? []
        let body = (try? context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        let photos = (try? context.fetchCount(FetchDescriptor<ProgressPhoto>())) ?? 0
        let d = UserDefaults.standard

        var data = WidgetData()
        data.planName = d.string(forKey: Prefs.planName) ?? ""
        for wd in 1...7 {
            data.plan[String(wd)] = Stats.templates(for: wd, in: templates).map { t in
                WidgetData.Routine(name: t.name, symbol: t.displaySymbol, colorIndex: t.colorIndex, subtitle: t.notes,
                                   exercises: t.sortedItems.map(\.exerciseName), sets: t.items.reduce(0) { $0 + $1.targetSets })
            }
            data.dayNotes[String(wd)] = d.string(forKey: Prefs.dayNote(wd)) ?? ""
        }

        let weekStart = Stats.startOfWeek(.now)
        let report = Stats.report(weekStart: weekStart, sessions: sessions, body: body, planned: Stats.plannedPerWeek(templates: templates))
        data.weekStart = weekStart
        data.weekDoneDays = Array(Set(report.sessions.map { Calendar.current.component(.weekday, from: $0.startDate) }))
        data.weekSessions = report.sessions.count
        data.weekPlanned = report.planned
        data.weekVolume = report.volume
        data.weekSets = report.sets
        data.streak = Stats.weekStreak(sessions: sessions)

        let weights = body.filter { $0.weight != nil }
        data.lastWeight = weights.first?.weight
        let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        if let last = weights.first?.weight, let old = (weights.first { $0.date <= monthAgo } ?? weights.last)?.weight, weights.count > 1 {
            data.weightDelta30 = last - old
        }

        let progress = Stats.progress(sessions: sessions, days: 84)
        let measured = progress.filter { $0.start > 0 }
        data.avgProgress = measured.isEmpty ? 0 : measured.map(\.changePct).reduce(0, +) / Double(measured.count)
        let keys = ["Développé couché", "Tractions pronation", "Rowing barre", "Développé militaire haltères", "Squat barre"]
        var lifts = keys.compactMap { k in progress.first { $0.name == k } }
        if lifts.isEmpty { lifts = Array(progress.sorted { $0.best > $1.best }.prefix(3)) }
        data.lifts = lifts.prefix(3).map { p in
            WidgetData.Lift(name: p.name.replacingOccurrences(of: " pronation", with: ""), value: Stats.perfText(p.current, p.tracking),
                            changePct: p.changePct, spark: p.points.suffix(8).map(\.performance))
        }
        data.weeklyVolumes = Stats.weeklyVolumes(sessions: sessions, weeks: 8).map(\.volume)

        let ach = Gamification.achievements(sessions: sessions, body: body, photos: photos, templates: templates)
        let lvl = Gamification.level(sessions: sessions, achievements: ach)
        data.level = lvl.level
        data.levelTitle = lvl.title
        data.levelProgress = lvl.progress

        if let last = sessions.first(where: { !$0.isActive }) {
            data.lastSessionName = last.name
            data.lastSessionDate = last.startDate
        }

        SharedStore.write(data)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
