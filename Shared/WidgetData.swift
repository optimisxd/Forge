import Foundation

/// Instantané des données affichées par les widgets (écrit par l'app, lu par l'extension)
struct WidgetData: Codable {
    struct Routine: Codable {
        var name: String
        var symbol: String
        var colorIndex: Int
        var subtitle: String
        var exercises: [String]
        var sets: Int
    }

    struct Lift: Codable {
        var name: String
        var value: String
        var changePct: Double
        var spark: [Double]
    }

    var generatedAt: Date = .now
    var planName: String = ""
    /// Clé = weekday Calendar (1 = dimanche) en String
    var plan: [String: [Routine]] = [:]
    var dayNotes: [String: String] = [:]
    var weekDoneDays: [Int] = []
    var weekStart: Date = .now
    var weekSessions: Int = 0
    var weekPlanned: Int = 0
    var weekVolume: Double = 0
    var weekSets: Int = 0
    var streak: Int = 0
    var lastWeight: Double?
    var weightDelta30: Double?
    var avgProgress: Double = 0
    var lifts: [Lift] = []
    var weeklyVolumes: [Double] = []
    var level: Int = 1
    var levelTitle: String = "Recrue"
    var levelProgress: Double = 0
    var lastSessionName: String?
    var lastSessionDate: Date?

    static let placeholder: WidgetData = {
        var d = WidgetData()
        d.planName = "Protocole 2"
        let push = Routine(name: "Push optimisé", symbol: "figure.strengthtraining.traditional", colorIndex: 0, subtitle: "Poids",
                           exercises: ["Développé couché", "Développé militaire haltères", "Élévations latérales"], sets: 14)
        for wd in 1...7 { d.plan[String(wd)] = [push] }
        d.weekSessions = 2
        d.weekPlanned = 5
        d.weekDoneDays = [2, 4]
        d.weekVolume = 8450
        d.streak = 6
        d.lastWeight = 92.4
        d.weightDelta30 = 1.2
        d.avgProgress = 6.4
        d.lifts = [
            Lift(name: "Développé couché", value: "82,5 kg", changePct: 8.2, spark: [70, 72, 74, 75, 78, 80, 82.5]),
            Lift(name: "Tractions", value: "11 reps", changePct: 22, spark: [8, 8, 9, 9, 10, 11]),
            Lift(name: "Rowing barre", value: "88 kg", changePct: 5.1, spark: [80, 82, 84, 85, 88]),
        ]
        d.weeklyVolumes = [6000, 7200, 6800, 8100, 7900, 8450, 9000, 8450]
        d.level = 7
        d.levelTitle = "Guerrier"
        d.levelProgress = 0.62
        return d
    }()
}

enum SharedStore {
    static let defaultGroup = "group.com.jules.forge"

    /// Identifiant de bundle de l'app principale (l'extension retire son suffixe)
    static var appBundleID: String {
        let id = Bundle.main.bundleIdentifier ?? "com.jules.forge"
        return id.split(separator: ".").filter { $0 != "widget" && $0 != "ForgeWidget" }.joined(separator: ".")
    }

    /// AltStore renomme les App Groups (ajout de l'ID d'équipe) : on essaie plusieurs candidats
    static var candidateGroups: [String] {
        var c: [String] = []
        if let alt = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] { c += alt }
        c.append("group." + appBundleID)
        c.append(defaultGroup)
        return c
    }

    static var containerURL: URL? {
        for g in candidateGroups {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) { return url }
        }
        return nil
    }

    static var fileURL: URL? { containerURL?.appendingPathComponent("forge-widget.json") }

    static func write(_ data: WidgetData) {
        guard let url = fileURL else { return }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        if let d = try? enc.encode(data) { try? d.write(to: url, options: .atomic) }
    }

    static func read() -> WidgetData? {
        guard let url = fileURL, let d = try? Data(contentsOf: url) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .secondsSince1970
        return try? dec.decode(WidgetData.self, from: d)
    }
}
