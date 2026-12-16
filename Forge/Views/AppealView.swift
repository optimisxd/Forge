import SwiftUI
import UIKit

// MARK: - Facteurs d'appeal

struct AppealFactor: Identifiable {
    enum Group: String, CaseIterable {
        case presentation, attitude

        var label: String { self == .presentation ? "Présentation" : "Attitude" }
        var icon: String { self == .presentation ? "tshirt.fill" : "person.wave.2.fill" }
        var weight: Double { self == .presentation ? 0.25 : 0.20 }
    }

    let id: String
    let name: String
    let icon: String
    let group: Group
    /// Repères pour les niveaux 1, 3 et 5.
    let anchors: [String]
    let tip: String
    /// Vitesse à laquelle ce facteur peut s'améliorer.
    let speed: String

    func anchor(for level: Int) -> String {
        switch level {
        case ...1: return anchors[0]
        case 2: return "Entre les deux : " + anchors[0].lowercased()
        case 3: return anchors[1]
        case 4: return "Presque : " + anchors[2].lowercased()
        default: return anchors[2]
        }
    }

    static let all: [AppealFactor] = [
        AppealFactor(id: "hair", name: "Coiffure", icon: "comb.fill", group: .presentation,
                     anchors: ["Pas de vraie coupe, rarement entretenue",
                               "Coupe correcte, refaite de temps en temps",
                               "Coupe choisie pour ta forme de visage, entretenue toutes les 3–5 semaines"],
                     tip: "Va chez un bon coiffeur avec les coupes recommandées par Facet pour ta forme de visage, et refais-la toutes les 3–5 semaines.",
                     speed: "1 semaine"),
        AppealFactor(id: "style", name: "Style vestimentaire", icon: "tshirt", group: .presentation,
                     anchors: ["Vêtements trop grands ou trop petits, au hasard",
                               "Basiques propres, coupe à peu près juste",
                               "Vêtements bien ajustés à ta carrure, tenues cohérentes"],
                     tip: "Le fit compte plus que la marque : t-shirts et chemises ajustés aux épaules, pantalons à la bonne longueur, 2–3 couleurs neutres qui vont ensemble.",
                     speed: "2 semaines"),
        AppealFactor(id: "skin", name: "Soin de la peau", icon: "drop.fill", group: .presentation,
                     anchors: ["Aucune routine",
                               "Je me lave le visage, parfois une crème",
                               "Routine matin et soir, SPF, peau nette"],
                     tip: "Nettoyant doux + hydratant matin et soir, SPF le matin. La routine du module Facet te guide.",
                     speed: "1–2 mois"),
        AppealFactor(id: "hygiene", name: "Hygiène & odeur", icon: "sparkles", group: .presentation,
                     anchors: ["Irrégulier",
                               "Douche et déo tous les jours",
                               "Douche, déo, parfum léger, dents, ongles et haleine soignés"],
                     tip: "Douche quotidienne, déo, un parfum discret (1–2 sprays), dents et ongles nets. C'est le facteur le plus rapide à corriger.",
                     speed: "immédiat"),
        AppealFactor(id: "grooming", name: "Pilosité & sourcils", icon: "mustache.fill", group: .presentation,
                     anchors: ["Jamais entretenus",
                               "Rasé ou taillé de temps en temps",
                               "Barbe ou rasage nets, sourcils propres, nuque dégagée"],
                     tip: "Contours de barbe nets (ou rasage propre), sourcils dégagés entre les deux, nuque refaite entre deux coupes.",
                     speed: "immédiat"),
        AppealFactor(id: "posture", name: "Posture", icon: "figure.stand", group: .attitude,
                     anchors: ["Dos voûté, tête en avant",
                               "Correcte quand j'y pense",
                               "Droit naturellement, épaules ouvertes, tête dans l'axe"],
                     tip: "Tête au-dessus des épaules, épaules basses et ouvertes. Renforce le haut du dos (rowing, face pulls) et fais des checks posture dans la journée.",
                     speed: "2–4 semaines"),
        AppealFactor(id: "voice", name: "Voix", icon: "waveform", group: .attitude,
                     anchors: ["Je parle vite, bas ou en marmonnant",
                               "Voix normale",
                               "Voix posée, claire, débit calme, je projette"],
                     tip: "Parle plus lentement et plus distinctement, respire avec le ventre, finis tes phrases sans monter le ton. Enregistre-toi pour t'écouter.",
                     speed: "quelques mois"),
        AppealFactor(id: "confidence", name: "Assurance", icon: "eye", group: .attitude,
                     anchors: ["J'évite le regard, je suis mal à l'aise",
                               "À l'aise avec les gens que je connais",
                               "Contact visuel naturel, à l'aise avec des inconnus"],
                     tip: "Tiens le contact visuel une seconde de plus, prends ta place (ne te fais pas petit), et expose-toi un peu plus chaque semaine aux situations qui te gênent.",
                     speed: "quelques mois"),
        AppealFactor(id: "social", name: "Humour & social", icon: "bubble.left.and.bubble.right.fill", group: .attitude,
                     anchors: ["Je parle peu, je n'ose pas",
                               "Ça va en petit groupe",
                               "Je fais rire, je lance les conversations, je mets à l'aise"],
                     tip: "Pose des questions ouvertes, écoute vraiment, raconte des anecdotes courtes. Ça se travaille comme un muscle : plus tu pratiques, plus c'est naturel.",
                     speed: "quelques mois"),
        AppealFactor(id: "energy", name: "Énergie & sourire", icon: "face.smiling", group: .attitude,
                     anchors: ["Fermé, l'air fatigué ou blasé",
                               "Neutre",
                               "Souriant, expressif, énergie positive"],
                     tip: "Sommeil suffisant, sport régulier, et sourire vraiment quand tu salues quelqu'un : c'est ce qui change le plus la première impression.",
                     speed: "2 semaines")
    ]
}

// MARK: - Calcul

enum AppealEngine {
    static let key = "appeal.answers"
    static let overallWeight = 0.55

    static func decode(_ raw: String) -> [String: Int] {
        guard let data = raw.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        return dict
    }

    static func encode(_ dict: [String: Int]) -> String {
        guard let data = try? JSONEncoder().encode(dict) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Niveau 1–5 → note /100
    static func levelScore(_ level: Int) -> Double { Double(min(5, max(1, level))) * 20 }

    static func groupScore(_ group: AppealFactor.Group, answers: [String: Int]) -> Double? {
        let levels = AppealFactor.all.filter { $0.group == group }.compactMap { answers[$0.id] }
        guard !levels.isEmpty else { return nil }
        return levels.map(levelScore).reduce(0, +) / Double(levels.count)
    }

    static func appeal(overall: Double?, answers: [String: Int]) -> Double? {
        var total = 0.0, weights = 0.0
        if let o = overall {
            total += o * overallWeight
            weights += overallWeight
        }
        for g in AppealFactor.Group.allCases {
            if let s = groupScore(g, answers: answers) {
                total += s * g.weight
                weights += g.weight
            }
        }
        guard weights > overallWeight, overall != nil else { return nil }
        return total / weights
    }

    /// Appeal si tous les facteurs étaient au niveau 4 minimum (atteignable en quelques mois).
    static func potential(overall: Double?, overallPotential: Double?, answers: [String: Int]) -> Double? {
        var improved = answers
        for f in AppealFactor.all { improved[f.id] = max(answers[f.id] ?? 3, 4) }
        return appeal(overall: overallPotential ?? overall, answers: improved)
    }

    static func quickWins(_ answers: [String: Int]) -> [AppealFactor] {
        let speedRank = ["immédiat": 0, "1 semaine": 1, "2 semaines": 2, "2–4 semaines": 3, "1–2 mois": 4, "quelques mois": 5]
        return AppealFactor.all
            .filter { (answers[$0.id] ?? 0) > 0 && (answers[$0.id] ?? 0) <= 3 }
            .sorted {
                let a = (answers[$0.id] ?? 0, speedRank[$0.speed] ?? 9)
                let b = (answers[$1.id] ?? 0, speedRank[$1.speed] ?? 9)
                return a.1 != b.1 ? a.1 < b.1 : a.0 < b.0
            }
    }

    static func label(_ score: Double) -> String {
        switch score {
        case 88...: return "Appeal exceptionnel"
        case 78..<88: return "Très fort appeal"
        case 68..<78: return "Bon appeal"
        case 58..<68: return "Appeal moyen"
        case 48..<58: return "Appeal à travailler"
        default: return "Gros potentiel inexploité"
        }
    }
}

// MARK: - Carte dans l'écran Overall

struct AppealCard: View {
    let overall: Double?
    @AppStorage(AppealEngine.key) private var answersRaw = ""

    var body: some View {
        let answers = AppealEngine.decode(answersRaw)
        let appeal = AppealEngine.appeal(overall: overall, answers: answers)
        NavigationLink {
            AppealView()
        } label: {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundStyle(.black)
                        .frame(width: 48, height: 48)
                        .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Calculateur d'appeal").font(.headline)
                        if let appeal {
                            Text("\(Int(appeal.rounded())) · \(AppealEngine.label(appeal))")
                                .font(.subheadline)
                                .foregroundStyle(FacetTheme.color(for: appeal))
                        } else {
                            Text("Style, coiffure, posture, voix, assurance… en 1 minute")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Écran

struct AppealView: View {
    @AppStorage(AppealEngine.key) private var answersRaw = ""

    var body: some View {
        OverallData { result in
            content(result)
        }
    }

    private func content(_ result: OverallResult) -> some View {
        let answers = AppealEngine.decode(answersRaw)
        let appeal = AppealEngine.appeal(overall: result.overall, answers: answers)
        let potential = AppealEngine.potential(overall: result.overall, overallPotential: result.potential, answers: answers)
        let answeredCount = AppealFactor.all.filter { answers[$0.id] != nil }.count

        return ScrollView {
            VStack(spacing: 14) {
                Card(padding: 20) {
                    HStack(spacing: 20) {
                        OverallRing(score: appeal, size: 130, lineWidth: 12, caption: "appeal")
                        VStack(alignment: .leading, spacing: 8) {
                            if let appeal {
                                Text(AppealEngine.label(appeal))
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let o = result.overall {
                                HStack(spacing: 6) {
                                    Text("Overall").foregroundStyle(.secondary)
                                    Text("\(Int(o.rounded()))").bold()
                                    if let appeal {
                                        let d = appeal - o
                                        Text(String(format: "→ %+.0f", d))
                                            .bold()
                                            .foregroundStyle(d >= 0 ? Theme.good : Theme.accent2)
                                    }
                                }
                                .font(.subheadline)
                            } else {
                                Text("Complète d'abord ton Overall (visage, mesures, séances).")
                                    .font(.caption)
                                    .foregroundStyle(Theme.accent2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let potential, let appeal, potential > appeal + 0.5 {
                                HStack(spacing: 6) {
                                    Text("Potentiel").foregroundStyle(.secondary)
                                    Text("\(Int(potential.rounded()))")
                                        .bold()
                                        .foregroundStyle(Theme.gradient)
                                }
                                .font(.subheadline)
                            }
                            Text("\(answeredCount)/\(AppealFactor.all.count) facteurs remplis")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }

                ForEach(AppealFactor.Group.allCases, id: \.self) { group in
                    groupCard(group, answers: answers)
                }

                let wins = AppealEngine.quickWins(answers)
                if !wins.isEmpty {
                    Card {
                        SectionTitle(title: "Gains rapides", icon: "bolt.fill")
                        ForEach(wins.prefix(4)) { f in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Label(f.name, systemImage: f.icon).font(.subheadline.bold())
                                    Spacer()
                                    Text(f.speed)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 7).padding(.vertical, 3)
                                        .background(Theme.accent.opacity(0.18), in: Capsule())
                                        .foregroundStyle(Theme.accent)
                                }
                                Text(f.tip)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                Card {
                    SectionTitle(title: "Comment c'est calculé", icon: "function")
                    Text("Appeal = Overall 55 % (visage, physique, taille, force) + présentation 25 % + attitude 20 %. Chaque facteur va de 1 à 5 (1 = 20, 5 = 100). Le potentiel suppose tous les facteurs au moins à 4 et ton Overall à son potentiel.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("On a tous tendance à se surnoter ou se sous-noter : pour un résultat honnête, fais remplir les facteurs par un ami qui te dira la vérité.")
                        .font(.caption)
                        .foregroundStyle(Theme.accent2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Appeal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Réinitialiser") { answersRaw = "" }
                    .font(.subheadline)
                    .disabled(answers.isEmpty)
            }
        }
    }

    private func groupCard(_ group: AppealFactor.Group, answers: [String: Int]) -> some View {
        Card {
            HStack {
                Label(group.label, systemImage: group.icon)
                    .font(.headline)
                    .foregroundStyle(Theme.accent)
                Text("\(Int(group.weight * 100)) %").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if let s = AppealEngine.groupScore(group, answers: answers) {
                    Text("\(Int(s.rounded()))")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(FacetTheme.color(for: s))
                }
            }
            ForEach(AppealFactor.all.filter { $0.group == group }) { f in
                factorRow(f, level: answers[f.id])
            }
        }
    }

    private func factorRow(_ f: AppealFactor, level: Int?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(f.name, systemImage: f.icon).font(.subheadline.weight(.semibold))
                Spacer()
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { n in
                        Button {
                            set(f.id, n)
                        } label: {
                            Text("\(n)")
                                .font(.caption.bold())
                                .frame(width: 28, height: 28)
                                .background(
                                    Circle().fill((level ?? 0) >= n ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                                )
                                .foregroundStyle((level ?? 0) >= n ? Color.black : Color.white.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text(level.map { f.anchor(for: $0) } ?? "1 : \(f.anchors[0]) · 5 : \(f.anchors[2])")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private func set(_ id: String, _ level: Int) {
        var answers = AppealEngine.decode(answersRaw)
        answers[id] = level
        answersRaw = AppealEngine.encode(answers)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
