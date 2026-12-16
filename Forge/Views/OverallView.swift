import SwiftUI
import SwiftData

// MARK: - Modèle

struct OverallDetail: Identifiable {
    let id = UUID()
    let name: String
    let value: String
    let score: Double
}

struct OverallComponent: Identifiable {
    enum Kind: String, CaseIterable {
        case face, physique, height, strength

        var label: String {
            switch self {
            case .face: return "Visage"
            case .physique: return "Physique"
            case .height: return "Taille"
            case .strength: return "Force"
            }
        }

        var icon: String {
            switch self {
            case .face: return "faceid"
            case .physique: return "figure.arms.open"
            case .height: return "ruler"
            case .strength: return "dumbbell.fill"
            }
        }

        /// Poids dans la note globale (somme = 1).
        var weight: Double {
            switch self {
            case .face: return 0.35
            case .physique: return 0.30
            case .height: return 0.15
            case .strength: return 0.20
            }
        }
    }

    let kind: Kind
    var id: String { kind.rawValue }
    let score: Double?
    let potential: Double?
    let details: [OverallDetail]
    let missing: String?
}

struct OverallResult {
    let components: [OverallComponent]
    let levers: [String]
    let notes: [String]

    private func weighted(_ value: (OverallComponent) -> Double?) -> Double? {
        var total = 0.0, weights = 0.0
        for c in components {
            guard let v = value(c) else { continue }
            total += v * c.kind.weight
            weights += c.kind.weight
        }
        return weights > 0 ? total / weights : nil
    }

    var overall: Double? { weighted { $0.score } }
    var potential: Double? { weighted { $0.potential ?? $0.score } }

    /// Part de la note réellement mesurée (1 = toutes les composantes).
    var coverage: Double {
        components.filter { $0.score != nil }.reduce(0) { $0 + $1.kind.weight }
    }
}

// MARK: - Records testés (saisis à la main)

enum ManualRecords {
    static let key = "overall.records"
    static let weightLifts = ["Développé couché", "Squat barre", "Soulevé de terre", "Développé militaire"]
    static let repLifts = ["Tractions", "Dips"]

    static func decode(_ raw: String) -> [String: Double] {
        guard let data = raw.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: Double].self, from: data) else { return [:] }
        return dict
    }

    static func encode(_ dict: [String: Double]) -> String {
        guard let data = try? JSONEncoder().encode(dict.filter { $0.value > 0 }) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Calcul

enum OverallEngine {

    static func compute(analysis a: BodyAnalysis, sessions: [WorkoutSession], face: ScanResult?, records: [String: Double] = [:]) -> OverallResult {
        let faceC = faceComponent(face)
        let physiqueC = physiqueComponent(a)
        let heightC = heightComponent(a)
        let strengthC = strengthComponent(a, sessions: sessions, records: records)
        let components = [faceC, physiqueC, heightC, strengthC]

        var notes: [String] = []
        if let age = a.age, age < 18 {
            notes.append("Tu es encore en croissance : la force et le FFMI montent naturellement pendant ces années. Les repères utilisés sont ceux des adultes.")
        }
        if face?.source == .photo {
            notes.append("La note visage vient d'une photo (2D) : un scan Face ID est plus complet.")
        }

        return OverallResult(components: components,
                             levers: levers(components: components, analysis: a, sessions: sessions),
                             notes: notes)
    }

    // MARK: Visage

    static func faceComponent(_ face: ScanResult?) -> OverallComponent {
        guard let face else {
            return OverallComponent(kind: .face, score: nil, potential: nil, details: [],
                                    missing: "Fais un scan dans « Analyse du visage » (onglet Corps).")
        }
        var details = [OverallDetail(name: "Note Facet", value: "\(Int(face.overall.rounded())) / 100", score: face.overall)]
        for c in MetricCategory.allCases {
            if let s = face.categoryScore(c) {
                details.append(OverallDetail(name: c.label, value: "\(Int(s.rounded()))", score: s))
            }
        }
        return OverallComponent(kind: .face, score: face.overall, potential: face.potential, details: details, missing: nil)
    }

    // MARK: Physique

    static func physiqueComponent(_ a: BodyAnalysis) -> OverallComponent {
        var details: [OverallDetail] = []

        if let ffmi = a.ffmi {
            let pts: [(Double, Double)] = a.male
                ? [(16, 25), (18, 40), (20, 60), (22, 78), (23.5, 90), (25, 96), (28, 96)]
                : [(12, 25), (14, 40), (16, 60), (17.5, 78), (19, 90), (20, 95), (23, 95)]
            details.append(OverallDetail(name: "FFMI", value: String(format: "%.1f", ffmi), score: interp(ffmi, pts)))
        }
        if let bf = a.bodyFat {
            // Ni trop gras, ni trop sec : une masse grasse trop basse n'est pas récompensée.
            let pts: [(Double, Double)] = a.male
                ? [(4, 40), (6, 65), (8, 85), (10, 96), (13, 100), (15, 95), (18, 78), (22, 60), (28, 40), (35, 25)]
                : [(10, 40), (13, 62), (16, 85), (19, 96), (22, 100), (25, 94), (28, 78), (32, 60), (38, 40), (45, 25)]
            let label = String(format: "%.1f %%", bf) + (a.bodyFatIsEstimate ? " (est.)" : "")
            details.append(OverallDetail(name: "Masse grasse", value: label, score: interp(bf, pts)))
        }
        if a.male, let adonis = a.adonis {
            let pts: [(Double, Double)] = [(1.2, 30), (1.3, 50), (1.4, 68), (1.5, 88), (1.58, 98), (1.65, 100), (1.8, 96)]
            details.append(OverallDetail(name: "Épaules / taille", value: String(format: "%.2f", adonis), score: interp(adonis, pts)))
        }
        if !a.male, let w = a.waist, let hips = a.hips, hips > 0 {
            let whr = w / hips
            let pts: [(Double, Double)] = [(0.6, 90), (0.68, 100), (0.75, 98), (0.8, 85), (0.85, 70), (0.9, 55), (1.0, 35)]
            details.append(OverallDetail(name: "Taille / hanches", value: String(format: "%.2f", whr), score: interp(whr, pts)))
        }
        if let whtr = a.whtr {
            let pts: [(Double, Double)] = [(0.36, 80), (0.40, 90), (0.43, 98), (0.47, 98), (0.50, 82), (0.55, 60), (0.60, 40), (0.68, 25)]
            details.append(OverallDetail(name: "Tour de taille / hauteur", value: String(format: "%.3f", whtr), score: interp(whtr, pts)))
        }

        guard !details.isEmpty else {
            return OverallComponent(kind: .physique, score: nil, potential: nil, details: [],
                                    missing: "Ajoute ton poids, ta masse grasse (ou tour de taille + cou) et ton tour d'épaules dans l'onglet Corps.")
        }
        let score = details.map(\.score).reduce(0, +) / Double(details.count)
        // Le physique se travaille : jusqu'à +15 points sur 1–2 ans d'entraînement et de nutrition.
        let potential = max(score, min(95, score + 15))
        var missing: String? = nil
        if details.count < 3 {
            missing = "Plus de mesures = note plus fiable : poids, masse grasse, tours de taille, de cou et d'épaules."
        }
        return OverallComponent(kind: .physique, score: score, potential: potential, details: details, missing: missing)
    }

    // MARK: Taille

    static func heightComponent(_ a: BodyAnalysis) -> OverallComponent {
        guard a.hasHeight else {
            return OverallComponent(kind: .height, score: nil, potential: nil, details: [],
                                    missing: "Renseigne ta taille dans les réglages de Forge ou dans l'onglet Corps.")
        }
        let pts: [(Double, Double)] = a.male
            ? [(155, 15), (160, 22), (168, 40), (175, 58), (180, 70), (185, 83), (190, 93), (195, 97), (200, 95), (205, 88), (212, 78)]
            : [(145, 40), (150, 52), (158, 72), (165, 90), (170, 96), (175, 92), (180, 84), (185, 74), (192, 62)]
        let s = interp(a.heightCm, pts)
        let detail = OverallDetail(name: "Taille", value: String(format: "%.0f cm", a.heightCm), score: s)
        return OverallComponent(kind: .height, score: s, potential: s, details: [detail], missing: nil)
    }

    // MARK: Force

    private struct Lift {
        let name: String
        let match: (String) -> Bool
        /// Ratio charge / poids de corps : débutant, novice, intermédiaire, avancé, élite (hommes).
        let standards: [Double]
    }

    private static let lifts: [Lift] = [
        Lift(name: "Développé couché", match: { $0 == "développé couché" }, standards: [0.5, 0.75, 1.0, 1.25, 1.6]),
        Lift(name: "Squat barre", match: { $0 == "squat barre" }, standards: [0.75, 1.0, 1.5, 2.0, 2.5]),
        Lift(name: "Soulevé de terre", match: { $0 == "soulevé de terre" }, standards: [1.0, 1.25, 1.75, 2.25, 2.75]),
        Lift(name: "Développé militaire", match: { $0 == "développé militaire" }, standards: [0.35, 0.5, 0.7, 0.9, 1.1])
    ]

    /// Score associé à chaque niveau de standard : débutant → élite.
    private static let levelScores: [Double] = [30, 45, 65, 82, 95]

    static func strengthComponent(_ a: BodyAnalysis, sessions: [WorkoutSession], records: [String: Double] = [:]) -> OverallComponent {
        let done = sessions.filter { !$0.isActive }
        var details: [OverallDetail] = []
        let femaleFactor = a.male ? 1.0 : 0.62

        if let bw = a.weight, bw > 0 {
            for lift in lifts {
                var best = 0.0
                for s in done {
                    for e in s.exercises where e.tracking == .weight && lift.match(e.exerciseName.lowercased()) {
                        best = max(best, e.bestE1RM)
                    }
                }
                let tested = records[lift.name] ?? 0
                let usesTested = tested > best
                best = max(best, tested)
                guard best > 0 else { continue }
                let ratio = best / bw
                let pts = zip(lift.standards, levelScores).map { ($0 * femaleFactor, $1) }
                let curve = [(0.0, 10.0)] + pts + [(lift.standards.last! * femaleFactor * 1.3, 99.0)]
                details.append(OverallDetail(name: lift.name,
                                             value: String(format: "%.0f kg", best) + (usesTested ? " testé" : " est.") + String(format: " · %.2f× PDC", ratio),
                                             score: interp(ratio, curve)))
            }
        }

        // Tractions et dips : meilleur nombre de reps au poids du corps
        let repLifts: [(String, String, [(Double, Double)])] = [
            ("Tractions", "tractions", a.male ? [(0, 10), (1, 30), (5, 50), (10, 70), (15, 84), (20, 93), (25, 97)] : [(0, 15), (1, 50), (3, 65), (6, 80), (10, 92), (15, 97)]),
            ("Dips", "dips", a.male ? [(0, 10), (3, 30), (10, 55), (20, 75), (30, 88), (40, 95)] : [(0, 15), (2, 40), (6, 60), (12, 80), (20, 93)])
        ]
        for (label, prefix, curve) in repLifts {
            var best = 0
            for s in done {
                for e in s.exercises where e.tracking == .bodyweight && e.exerciseName.lowercased().hasPrefix(prefix) {
                    best = max(best, e.bestReps)
                }
            }
            let tested = Int(records[label] ?? 0)
            let usesTested = tested > best
            best = max(best, tested)
            guard best > 0 else { continue }
            details.append(OverallDetail(name: label, value: "\(best) reps" + (usesTested ? " testé" : ""), score: interp(Double(best), curve)))
        }

        guard !details.isEmpty else {
            let why = a.weight == nil
                ? "Ajoute ton poids dans Corps, et enregistre des séances avec développé couché, squat barre, soulevé de terre, développé militaire ou tractions."
                : "Enregistre des séances avec développé couché, squat barre, soulevé de terre, développé militaire, tractions ou dips."
            return OverallComponent(kind: .strength, score: nil, potential: nil, details: [], missing: why)
        }
        let score = details.map(\.score).reduce(0, +) / Double(details.count)
        let potential = max(score, min(95, score + 20))
        return OverallComponent(kind: .strength, score: score, potential: potential, details: details, missing: nil)
    }

    // MARK: Leviers

    static func levers(components: [OverallComponent], analysis a: BodyAnalysis, sessions: [WorkoutSession]) -> [String] {
        var out: [(Double, String)] = []
        for c in components {
            guard let s = c.score else { continue }
            let gain = ((c.potential ?? s) - s) * c.kind.weight
            guard gain > 0.5 else { continue }
            switch c.kind {
            case .physique:
                let worst = c.details.min { $0.score < $1.score }
                var text = "Physique : "
                switch worst?.name ?? "" {
                case "Masse grasse":
                    if let bf = a.bodyFat, bf < (a.male ? 8 : 15) {
                        text += "ta masse grasse est très basse. Remonter un peu est meilleur pour la santé, la récupération et la force."
                    } else {
                        text += "baisser la masse grasse progressivement (léger déficit, protéines, sans régime extrême). C'est aussi ce qui dessine le plus la mâchoire."
                    }
                case "FFMI":
                    text += "prendre du muscle : léger surplus calorique, protéines, progression en charge sur les gros mouvements."
                case "Épaules / taille":
                    text += "élargir les épaules (développé militaire, élévations latérales, tractions) et garder la taille fine."
                case "Tour de taille / hauteur", "Taille / hanches":
                    text += "réduire le tour de taille : masse grasse abdominale d'abord (nutrition, activité, sommeil)."
                default:
                    text += "entraînement régulier et nutrition."
                }
                out.append((gain, text))
            case .strength:
                let worst = c.details.min { $0.score < $1.score }
                out.append((gain, "Force : ton point le plus faible est « \(worst?.name ?? "—") ». Progresse dessus avec une surcharge progressive (+2,5 kg ou +1 rep quand c'est propre)."))
            case .face:
                out.append((gain, "Visage : suis le plan d'amélioration de Facet. La peau est le levier le plus rapide."))
            case .height:
                break
            }
        }
        return out.sorted { $0.0 > $1.0 }.map(\.1)
    }

    // MARK: Outil

    static func interp(_ x: Double, _ pts: [(Double, Double)]) -> Double {
        guard let first = pts.first, let last = pts.last else { return 50 }
        if x <= first.0 { return first.1 }
        if x >= last.0 { return last.1 }
        for i in 0..<(pts.count - 1) {
            let (x0, y0) = pts[i], (x1, y1) = pts[i + 1]
            if x >= x0 && x <= x1 {
                let t = x1 == x0 ? 0 : (x - x0) / (x1 - x0)
                return y0 + t * (y1 - y0)
            }
        }
        return last.1
    }
}

// MARK: - Données partagées par la carte et l'écran

struct OverallData<Content: View>: View {
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @AppStorage(Prefs.sex) private var sex = "H"
    @AppStorage(Prefs.birthYear) private var birthYear = 0
    @State private var faces = FacetScanStore.shared
    @AppStorage(ManualRecords.key) private var recordsRaw = ""

    @ViewBuilder let content: (OverallResult) -> Content

    var body: some View {
        let analysis = BodyAnalysis(heightCm: heightCm, entries: entries, male: sex != "F", birthYear: birthYear)
        content(OverallEngine.compute(analysis: analysis, sessions: sessions, face: faces.latest,
                                      records: ManualRecords.decode(recordsRaw)))
    }
}

struct OverallRing: View {
    let score: Double?
    var size: CGFloat = 120
    var lineWidth: CGFloat = 11
    var caption = "overall"

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0.001, (score ?? 0) / 100)))
                .stroke(Theme.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(score.map { "\(Int($0.rounded()))" } ?? "—")
                    .font(.system(size: size * 0.32, weight: .heavy, design: .rounded))
                Text(caption)
                    .font(.system(size: max(9, size * 0.085), weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct ComponentBar: View {
    let score: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(FacetTheme.color(for: score))
                    .frame(width: geo.size.width * CGFloat(max(0.02, min(score, 100) / 100)))
            }
        }
        .frame(height: 6)
    }
}

// MARK: - Carte (onglet Corps)

struct OverallCard: View {
    var body: some View {
        OverallData { result in
            NavigationLink {
                OverallView()
            } label: {
                Card {
                    HStack(spacing: 16) {
                        OverallRing(score: result.overall, size: 104, lineWidth: 10)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text("Overall").font(.headline)
                                if let o = result.overall { FacetPSLBadge(score: o, compact: true) }
                            }
                            ForEach(result.components) { c in
                                HStack(spacing: 6) {
                                    Image(systemName: c.kind.icon)
                                        .font(.caption2)
                                        .frame(width: 14)
                                        .foregroundStyle(.secondary)
                                    Text(c.kind.label)
                                        .font(.caption)
                                        .frame(width: 58, alignment: .leading)
                                    if let s = c.score {
                                        ComponentBar(score: s)
                                        Text("\(Int(s.rounded()))")
                                            .font(.caption.bold())
                                            .frame(width: 24, alignment: .trailing)
                                    } else {
                                        Text("à compléter")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                    }
                                }
                            }
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Écran détaillé

struct OverallView: View {
    @State private var showRecords = false

    var body: some View {
        OverallData { result in
            ScrollView {
                VStack(spacing: 14) {
                    header(result)
                    ForEach(result.components) { c in componentCard(c) }
                    if !result.levers.isEmpty { leversCard(result.levers) }
                    AppealCard(overall: result.overall)
                    methodCard(result)
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Overall")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showRecords) { ManualRecordsSheet() }
        }
    }

    private func header(_ r: OverallResult) -> some View {
        Card(padding: 20) {
            HStack(spacing: 20) {
                OverallRing(score: r.overall, size: 140, lineWidth: 13)
                VStack(alignment: .leading, spacing: 10) {
                    if let o = r.overall { FacetPSLBadge(score: o) }
                    if let p = r.potential, let o = r.overall {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Potentiel").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(Int(p.rounded()))")
                                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Theme.gradient)
                                Text(String(format: "+%.0f", max(0, p - o)))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Theme.accent2)
                            }
                            FacetPSLBadge(score: p, compact: true)
                        }
                    }
                    Text(String(format: "Données : %.0f %% de la note", r.coverage * 100))
                        .font(.caption2)
                        .foregroundStyle(r.coverage < 0.99 ? Theme.accent2 : .secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func componentCard(_ c: OverallComponent) -> some View {
        Card {
            HStack {
                Label(c.kind.label, systemImage: c.kind.icon)
                    .font(.headline)
                    .foregroundStyle(Theme.accent)
                Text("\(Int(c.kind.weight * 100)) %")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let s = c.score {
                    Text("\(Int(s.rounded()))")
                        .font(.title2.weight(.heavy))
                        .foregroundStyle(FacetTheme.color(for: s))
                } else {
                    Text("—").font(.title2.weight(.heavy)).foregroundStyle(.secondary)
                }
            }
            if let s = c.score { ComponentBar(score: s) }
            ForEach(c.details) { d in
                HStack {
                    Text(d.name).font(.subheadline)
                    Spacer()
                    Text(d.value).font(.caption).foregroundStyle(.secondary)
                    Text("\(Int(d.score.rounded()))")
                        .font(.subheadline.bold())
                        .foregroundStyle(FacetTheme.color(for: d.score))
                        .frame(width: 30, alignment: .trailing)
                }
            }
            if let m = c.missing {
                Label(m, systemImage: "plus.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.accent2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if c.kind == .face {
                FacetEntryCard()
            }
            if c.kind == .strength {
                Button {
                    showRecords = true
                } label: {
                    Label("Saisir mes vrais records (1RM testés)", systemImage: "square.and.pencil")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                Text("« est. » = estimé depuis tes séries (formule d'Epley), « testé » = ton record saisi. La meilleure des deux valeurs compte.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func leversCard(_ levers: [String]) -> some View {
        Card {
            SectionTitle(title: "Ce qui ferait le plus monter ta note", icon: "arrow.up.forward.circle.fill")
            ForEach(Array(levers.enumerated()), id: \.offset) { i, text in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(i + 1)")
                        .font(.caption.bold())
                        .foregroundStyle(.black)
                        .frame(width: 22, height: 22)
                        .background(Theme.gradient, in: Circle())
                    Text(text)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func methodCard(_ r: OverallResult) -> some View {
        Card {
            SectionTitle(title: "Comment c'est calculé", icon: "function")
            Text("Moyenne pondérée de 4 composantes : visage 35 % (note Facet), physique 30 % (FFMI, masse grasse, rapport épaules/taille, tour de taille/hauteur), taille 15 %, force 20 % (1RM estimé rapporté au poids de corps sur les gros mouvements, tractions, dips). Une composante sans données est ignorée et les autres sont repondérées.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Ce sont des indicateurs souvent associés à l'attirance dans les études, pas une mesure de ta valeur ni une prédiction de qui te trouvera attirant : le style, l'hygiène, la voix, l'humour et l'assurance comptent aussi beaucoup. Les seuils sont des moyennes, à recalibrer.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(r.notes, id: \.self) { n in
                Label(n, systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.accent2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Saisie des records

struct ManualRecordsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ManualRecords.key) private var recordsRaw = ""
    @State private var values: [String: String] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(ManualRecords.weightLifts, id: \.self) { name in
                        field(name, unit: "kg")
                    }
                } header: {
                    Text("1RM testé (1 répétition max)")
                } footer: {
                    Text("Laisse vide pour utiliser l'estimation calculée depuis tes séances.")
                }
                Section("Reps max au poids du corps") {
                    ForEach(ManualRecords.repLifts, id: \.self) { name in
                        field(name, unit: "reps")
                    }
                }
                Section {
                    Button("Tout effacer", role: .destructive) {
                        values = [:]
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Mes records")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save() }.bold()
                }
            }
            .onAppear(perform: load)
        }
        .preferredColorScheme(.dark)
    }

    private func field(_ name: String, unit: String) -> some View {
        HStack {
            Text(name)
            Spacer()
            TextField("—", text: Binding(
                get: { values[name] ?? "" },
                set: { values[name] = $0 }))
                .keyboardType(unit == "kg" ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
            Text(unit)
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .leading)
        }
    }

    private func load() {
        var v: [String: String] = [:]
        for (k, x) in ManualRecords.decode(recordsRaw) {
            v[k] = x == x.rounded() ? String(Int(x)) : String(format: "%.1f", x)
        }
        values = v
    }

    private func save() {
        var dict: [String: Double] = [:]
        for (k, text) in values {
            let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
            if let x = Double(cleaned), x > 0 { dict[k] = x }
        }
        recordsRaw = ManualRecords.encode(dict)
        dismiss()
    }
}
