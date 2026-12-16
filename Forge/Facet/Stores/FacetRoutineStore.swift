import Foundation
import Observation
import UserNotifications

struct FacetRoutineItem: Codable, Identifiable, Hashable {
    enum Moment: String, Codable, CaseIterable, Identifiable {
        case morning, day, evening
        var id: String { rawValue }
        var label: String {
            switch self {
            case .morning: return "Matin"
            case .day: return "Journée"
            case .evening: return "Soir"
            }
        }
        var icon: String {
            switch self {
            case .morning: return "sunrise"
            case .day: return "sun.max"
            case .evening: return "moon.stars"
            }
        }
    }

    var id: UUID = UUID()
    var title: String
    var icon: String
    var moment: Moment
}

@Observable
final class FacetRoutineStore {
    static let shared = FacetRoutineStore()

    private struct Saved: Codable {
        var items: [FacetRoutineItem]
        var completions: [String: [UUID]]
        var remindersOn: Bool
        var reminderHour: Int
        var reminderMinute: Int
        var weeklyScanReminder: Bool
    }

    private(set) var items: [FacetRoutineItem] = []
    private(set) var completions: [String: [UUID]] = [:]
    private(set) var remindersOn = false
    private(set) var reminderHour = 8
    private(set) var reminderMinute = 0
    private(set) var weeklyScanReminder = false

    private let fileURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("routine.json")

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    init() {
        load()
        if items.isEmpty { items = Self.defaultItems }
    }

    static let defaultItems: [FacetRoutineItem] = [
        FacetRoutineItem(title: "Nettoyant doux", icon: "drop", moment: .morning),
        FacetRoutineItem(title: "Hydratant", icon: "humidity", moment: .morning),
        FacetRoutineItem(title: "Crème solaire SPF 30+", icon: "sun.max", moment: .morning),
        FacetRoutineItem(title: "Boire 2 L d'eau", icon: "waterbottle", moment: .day),
        FacetRoutineItem(title: "Posture : tête dans l'axe, menton rentré", icon: "figure.stand", moment: .day),
        FacetRoutineItem(title: "Langue posée au palais", icon: "mouth", moment: .day),
        FacetRoutineItem(title: "Nettoyant + hydratant", icon: "drop.fill", moment: .evening),
        FacetRoutineItem(title: "Pas d'écran 30 min avant de dormir", icon: "iphone.slash", moment: .evening),
        FacetRoutineItem(title: "8 h de sommeil", icon: "bed.double", moment: .evening)
    ]

    // MARK: Jour

    var todayKey: String { dayFormatter.string(from: Date()) }

    func isDone(_ item: FacetRoutineItem, on key: String? = nil) -> Bool {
        completions[key ?? todayKey]?.contains(item.id) ?? false
    }

    func toggle(_ item: FacetRoutineItem) {
        var done = completions[todayKey] ?? []
        if let idx = done.firstIndex(of: item.id) {
            done.remove(at: idx)
        } else {
            done.append(item.id)
        }
        completions[todayKey] = done
        save()
    }

    var todayProgress: Double {
        guard !items.isEmpty else { return 0 }
        let ids = Set(items.map(\.id))
        let done = (completions[todayKey] ?? []).filter { ids.contains($0) }.count
        return Double(done) / Double(items.count)
    }

    /// Jours consécutifs avec au moins 70 % de la routine faite.
    var streak: Int {
        let ids = Set(items.map(\.id))
        guard !ids.isEmpty else { return 0 }
        let cal = Calendar.current
        var day = Date()
        var count = 0
        // Si aujourd'hui n'est pas encore validé, on commence à hier.
        if ratio(for: dayFormatter.string(from: day), ids: ids) < 0.7 {
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        while ratio(for: dayFormatter.string(from: day), ids: ids) >= 0.7 {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    private func ratio(for key: String, ids: Set<UUID>) -> Double {
        let done = (completions[key] ?? []).filter { ids.contains($0) }.count
        return Double(done) / Double(ids.count)
    }

    // MARK: Édition

    func add(title: String, moment: FacetRoutineItem.Moment, icon: String = "checkmark.circle") {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !items.contains(where: { $0.title.lowercased() == t.lowercased() }) else { return }
        items.append(FacetRoutineItem(title: t, icon: icon, moment: moment))
        save()
    }

    func remove(_ item: FacetRoutineItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func resetToDefault() {
        items = Self.defaultItems.map { FacetRoutineItem(title: $0.title, icon: $0.icon, moment: $0.moment) }
        save()
    }

    /// Ajoute à la routine les habitudes liées aux points faibles d'un scan. Renvoie le nombre d'ajouts.
    @discardableResult
    func adapt(to scan: ScanResult) -> Int {
        var added = 0
        for m in scan.weaknesses {
            for suggestion in Self.suggestions(for: m.id) {
                let before = items.count
                add(title: suggestion.title, moment: suggestion.moment, icon: suggestion.icon)
                if items.count > before { added += 1 }
            }
        }
        return added
    }

    static func suggestions(for id: MetricID) -> [FacetRoutineItem] {
        switch id {
        case .skinTexture:
            return [FacetRoutineItem(title: "Soin niacinamide ou BHA (3×/semaine)", icon: "flask", moment: .evening),
                    FacetRoutineItem(title: "Ne pas toucher / percer les boutons", icon: "hand.raised", moment: .day)]
        case .skinClarity:
            return [FacetRoutineItem(title: "Soin anti-rougeurs (niacinamide / azélaïque)", icon: "flask", moment: .evening)]
        case .skinEvenness:
            return [FacetRoutineItem(title: "Vitamine C", icon: "sparkles", moment: .morning)]
        case .jawAngle, .jawRatio:
            return [FacetRoutineItem(title: "Repas riche en protéines, pas de grignotage sucré", icon: "fork.knife", moment: .day),
                    FacetRoutineItem(title: "Séance de sport", icon: "dumbbell", moment: .day)]
        case .chinProjection, .eLine:
            return [FacetRoutineItem(title: "Check posture du cou (3× dans la journée)", icon: "figure.stand", moment: .day)]
        case .eyeShape, .canthalTilt:
            return [FacetRoutineItem(title: "Compresse froide / contour des yeux", icon: "eye", moment: .morning)]
        case .lipRatio:
            return [FacetRoutineItem(title: "Baume à lèvres", icon: "mouth", moment: .day)]
        case .symmetry:
            return [FacetRoutineItem(title: "Dormir sur le dos", icon: "bed.double", moment: .evening)]
        default:
            return []
        }
    }

    // MARK: Rappels

    func setReminders(on: Bool) {
        remindersOn = on
        save()
        scheduleNotifications()
    }

    func setReminderTime(hour: Int, minute: Int) {
        reminderHour = hour
        reminderMinute = minute
        save()
        scheduleNotifications()
    }

    func setWeeklyScanReminder(_ on: Bool) {
        weeklyScanReminder = on
        save()
        scheduleNotifications()
    }

    func scheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["facet.routine", "facet.weeklyscan"])
        let daily = remindersOn
        let weekly = weeklyScanReminder
        guard daily || weekly else { return }
        let hour = reminderHour, minute = reminderMinute

        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            if daily {
                let content = UNMutableNotificationContent()
                content.title = "Ta routine du jour"
                content.body = "Coche tes habitudes pour garder ta série 🔥"
                content.sound = .default
                var dc = DateComponents()
                dc.hour = hour
                dc.minute = minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                center.add(UNNotificationRequest(identifier: "facet.routine", content: content, trigger: trigger))
            }
            if weekly {
                let content = UNMutableNotificationContent()
                content.title = "Scan de la semaine"
                content.body = "Refais un scan dans la même lumière pour suivre ta progression."
                content.sound = .default
                var dc = DateComponents()
                dc.weekday = 1   // dimanche
                dc.hour = 11
                dc.minute = 0
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                center.add(UNNotificationRequest(identifier: "facet.weeklyscan", content: content, trigger: trigger))
            }
        }
    }

    // MARK: Persistance

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let s = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        items = s.items
        completions = s.completions
        remindersOn = s.remindersOn
        reminderHour = s.reminderHour
        reminderMinute = s.reminderMinute
        weeklyScanReminder = s.weeklyScanReminder
    }

    private func save() {
        // On ne garde que les 120 derniers jours de coches.
        if completions.count > 120 {
            let keys = completions.keys.sorted().suffix(120)
            completions = completions.filter { keys.contains($0.key) }
        }
        let s = Saved(items: items, completions: completions, remindersOn: remindersOn,
                      reminderHour: reminderHour, reminderMinute: reminderMinute,
                      weeklyScanReminder: weeklyScanReminder)
        guard let data = try? JSONEncoder().encode(s) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
