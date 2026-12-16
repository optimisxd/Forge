import SwiftUI
import SwiftData
import Charts

enum BodyMetric: String, CaseIterable, Identifiable {
    case weight = "Poids"
    case height = "Taille"
    case bodyFat = "Masse grasse"
    case leanMass = "Masse maigre"
    case ffmi = "FFMI"
    case bmi = "IMC"
    case navyBF = "MG estimée (Navy)"
    case whtr = "Taille / hauteur"
    case adonis = "Indice d'Adonis"
    case waist = "Tour de taille"
    case chest = "Poitrine"
    case shoulders = "Épaules"
    case arms = "Bras"
    case forearms = "Avant-bras"
    case thighs = "Cuisses"
    case calves = "Mollets"
    case hips = "Hanches"
    case neck = "Cou"
    case wrist = "Poignet"
    case ankle = "Cheville"

    var id: String { rawValue }

    var unit: String {
        switch self {
        case .weight, .leanMass: return "kg"
        case .height: return "cm"
        case .bodyFat, .navyBF: return "%"
        case .bmi, .ffmi, .whtr, .adonis: return ""
        default: return "cm"
        }
    }

    var isDerived: Bool { [.bmi, .ffmi, .leanMass, .navyBF, .whtr, .adonis].contains(self) }

    var lowerIsBetter: Bool { [.bodyFat, .navyBF, .waist, .whtr].contains(self) }

    var digits: Int { (self == .whtr || self == .adonis) ? 3 : 1 }

    var icon: String {
        switch self {
        case .weight: return "scalemass.fill"
        case .height: return "ruler"
        case .bodyFat, .navyBF: return "drop.fill"
        case .leanMass: return "bolt.heart.fill"
        case .ffmi: return "figure.strengthtraining.traditional"
        case .bmi: return "person.fill"
        case .whtr: return "ruler.fill"
        case .adonis: return "triangle.fill"
        case .waist, .hips: return "circle.dashed"
        case .chest, .shoulders: return "figure.arms.open"
        case .arms, .forearms, .wrist: return "hand.raised.fill"
        case .thighs, .calves, .ankle: return "figure.walk"
        case .neck: return "person.crop.circle"
        }
    }

    var color: Color {
        switch self {
        case .weight: return .cyan
        case .height: return .mint
        case .bodyFat, .navyBF: return .yellow
        case .leanMass, .ffmi: return Theme.good
        case .bmi, .whtr, .adonis: return .purple
        default: return Theme.accent
        }
    }

    static var inputs: [BodyMetric] { allCases.filter { !$0.isDerived } }

    func value(_ e: BodyEntry, heightCm profileHeight: Double, male: Bool = true) -> Double? {
        let heightCm = e.height ?? profileHeight
        switch self {
        case .weight: return e.weight
        case .height: return e.height
        case .bodyFat: return e.bodyFat
        case .leanMass:
            guard let w = e.weight, let bf = e.bodyFat ?? BodyMetric.navyBF.value(e, heightCm: profileHeight, male: male) else { return nil }
            return w * (1 - bf / 100)
        case .bmi:
            guard let w = e.weight else { return nil }
            return Stats.bmi(weight: w, heightCm: heightCm)
        case .ffmi:
            guard let w = e.weight, let bf = e.bodyFat ?? BodyMetric.navyBF.value(e, heightCm: profileHeight, male: male) else { return nil }
            return Stats.ffmi(weight: w, bodyFat: bf, heightCm: heightCm)
        case .navyBF:
            guard heightCm > 0, let w = e.waist, let n = e.neck, w > n else { return nil }
            let logH: Double = log10(heightCm)
            if male {
                let denom: Double = 1.0324 - 0.19077 * log10(w - n) + 0.15456 * logH
                return 495.0 / denom - 450.0
            }
            guard let h = e.hips else { return nil }
            let denomF: Double = 1.29579 - 0.35004 * log10(w + h - n) + 0.22100 * logH
            return 495.0 / denomF - 450.0
        case .whtr:
            guard heightCm > 0, let w = e.waist else { return nil }
            return w / heightCm
        case .adonis:
            guard let s = e.shoulders, let w = e.waist, w > 0 else { return nil }
            return s / w
        case .waist: return e.waist
        case .chest: return e.chest
        case .shoulders: return e.shoulders
        case .arms: return e.arms
        case .forearms: return e.forearms
        case .thighs: return e.thighs
        case .calves: return e.calves
        case .hips: return e.hips
        case .neck: return e.neck
        case .wrist: return e.wrist
        case .ankle: return e.ankle
        }
    }

    func set(_ e: BodyEntry, _ v: Double?) {
        switch self {
        case .weight: e.weight = v
        case .height: e.height = v
        case .bodyFat: e.bodyFat = v
        case .waist: e.waist = v
        case .chest: e.chest = v
        case .shoulders: e.shoulders = v
        case .arms: e.arms = v
        case .forearms: e.forearms = v
        case .thighs: e.thighs = v
        case .calves: e.calves = v
        case .hips: e.hips = v
        case .neck: e.neck = v
        case .wrist: e.wrist = v
        case .ankle: e.ankle = v
        default: break
        }
    }

    var hint: String {
        switch self {
        case .weight: return "Le matin, à jeun, après les toilettes"
        case .height: return "Pieds nus, dos contre un mur, le matin"
        case .bodyFat: return "Balance à impédance, pince ou DEXA"
        case .waist: return "Au niveau du nombril, ventre relâché"
        case .chest: return "Sous les aisselles, au niveau des tétons"
        case .shoulders: return "Tour complet au point le plus large des deltoïdes"
        case .arms: return "Biceps contracté, au plus gros"
        case .forearms: return "Au plus gros, poing serré"
        case .thighs: return "Au plus gros, sous le pli fessier"
        case .calves: return "Au plus gros, debout"
        case .hips: return "Au plus large des fessiers"
        case .neck: return "Juste sous la pomme d'Adam"
        case .wrist: return "Au-dessus de l'os du poignet (côté main)"
        case .ankle: return "Au plus fin, au-dessus de la malléole"
        default: return ""
        }
    }
}

struct BodyView: View {
    enum TimeRange: String, CaseIterable { case m1 = "1M", m3 = "3M", y1 = "1A", all = "Tout" }

    @Environment(\.modelContext) private var context
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @Query(sort: \ProgressPhoto.date, order: .reverse) private var photos: [ProgressPhoto]
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @AppStorage(Prefs.goalWeight) private var goalWeight = 0.0
    @AppStorage(Prefs.sex) private var sex = "H"
    @AppStorage(Prefs.birthYear) private var birthYear = 0
    @State private var metric: BodyMetric = .weight
    @State private var range: TimeRange = .m3
    @State private var showNew = false
    @State private var editing: BodyEntry?
    @State private var showAllMetrics = false

    private var male: Bool { sex != "F" }

    private var rangeStart: Date {
        let cal = Calendar.current
        switch range {
        case .m1: return cal.date(byAdding: .month, value: -1, to: .now) ?? .distantPast
        case .m3: return cal.date(byAdding: .month, value: -3, to: .now) ?? .distantPast
        case .y1: return cal.date(byAdding: .year, value: -1, to: .now) ?? .distantPast
        case .all: return .distantPast
        }
    }

    private func latest(_ m: BodyMetric) -> (Double, Double?)? {
        let vals = entries.compactMap { e in m.value(e, heightCm: heightCm, male: male) }
        if m == .height && vals.isEmpty && heightCm > 0 { return (heightCm, nil) }
        guard let first = vals.first else { return nil }
        let prev = vals.dropFirst().first
        return (first, prev.map { first - $0 })
    }

    var body: some View {
        let analysis = BodyAnalysis(heightCm: heightCm, entries: entries, male: male, birthYear: birthYear)
        let available = BodyMetric.allCases.filter { latest($0) != nil }
        let shown = showAllMetrics ? available : Array(available.prefix(6))

        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    OverallCard()

                    MorphologyCard(analysis: analysis)

                    FacetEntryCard()

                    if !available.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "Mesures actuelles", icon: "ruler", trailing: "\(available.count)")
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                ForEach(shown) { m in
                                    if let r = latest(m) {
                                        MetricTile(metric: m, value: r.0, delta: r.1, selected: metric == m)
                                            .onTapGesture { withAnimation { metric = m } }
                                    }
                                }
                            }
                            if available.count > 6 {
                                Button(showAllMetrics ? "Voir moins" : "Voir les \(available.count) mesures") {
                                    withAnimation { showAllMetrics.toggle() }
                                }
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }

                    chartCard

                    NavigationLink {
                        PhotosView()
                    } label: {
                        Card {
                            HStack(spacing: 12) {
                                Image(systemName: "camera.fill").font(.title3).foregroundStyle(.black)
                                    .frame(width: 44, height: 44).background(Theme.gradient, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Photos de progression").font(.headline).foregroundStyle(.primary)
                                    Text(photos.isEmpty ? "Compare ton physique avant / après" : "\(photos.count) photo\(photos.count > 1 ? "s" : "") · dernière \(Fmt.relative(photos[0].date))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    historyCard
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle("Corps")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showNew = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(isPresented: $showNew) { BodyEntryEditView(entry: nil) }
            .sheet(item: $editing) { e in BodyEntryEditView(entry: e) }
        }
    }

    // MARK: Chart

    private var chartCard: some View {
        let pts = entries.filter { $0.date >= rangeStart }
            .compactMap { e in metric.value(e, heightCm: heightCm, male: male).map { ChartPoint(date: e.date, value: $0) } }
            .sorted { $0.date < $1.date }
        return Card {
            HStack {
                Menu {
                    ForEach(BodyMetric.allCases) { m in
                        Button { metric = m } label: { Label(m.rawValue, systemImage: m.icon) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: metric.icon).foregroundStyle(metric.color)
                        Text(metric.rawValue).font(.headline).foregroundStyle(.primary)
                        Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            Picker("Période", selection: $range) {
                ForEach(TimeRange.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if pts.count < 2 {
                Text("Il faut au moins 2 mesures sur la période pour tracer la courbe.")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 80)
            } else {
                let first = pts.first?.value ?? 0
                let last = pts.last?.value ?? 0
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(Fmt.num(last, digits: metric.digits)) \(metric.unit)").font(.title2.bold())
                    DeltaLabel(value: last - first, unit: metric.unit, lowerIsBetter: metric.lowerIsBetter)
                    if first != 0 {
                        Text(Fmt.signed((last - first) / first * 100, unit: "%")).font(.caption.bold()).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Chart {
                    ForEach(pts) { p in
                        AreaMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                            .foregroundStyle(LinearGradient(colors: [metric.color.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.catmullRom)
                        LineMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                            .foregroundStyle(metric.color)
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                        PointMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                            .foregroundStyle(metric.color)
                            .symbolSize(28)
                    }
                    if metric == .weight && goalWeight > 0 {
                        RuleMark(y: .value("Objectif", goalWeight))
                            .foregroundStyle(Theme.good)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .leading) {
                                Text("Objectif \(Fmt.num(goalWeight))").font(.caption2).foregroundStyle(Theme.good)
                            }
                    }
                    if metric == .adonis {
                        RuleMark(y: .value("Idéal", 1.618))
                            .foregroundStyle(Theme.accent2)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .leading) {
                                Text("Nombre d'or 1,618").font(.caption2).foregroundStyle(Theme.accent2)
                            }
                    }
                    if metric == .whtr {
                        RuleMark(y: .value("Seuil", 0.5))
                            .foregroundStyle(Theme.bad.opacity(0.7))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 220)
            }
        }
    }

    // MARK: History

    private var historyCard: some View {
        Card {
            SectionTitle(title: "Historique", icon: "clock.arrow.circlepath", trailing: "\(entries.count)")
            if entries.isEmpty {
                Text("Ajoute ta première mesure avec le bouton +.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(entries.prefix(30)) { e in
                Button { editing = e } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fmt.date(e.date)).font(.subheadline.bold()).foregroundStyle(.primary)
                            Text(summary(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        if let w = e.weight { Text(Fmt.kg(w)).bold().monospacedDigit().foregroundStyle(.primary) }
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        context.delete(e)
                        try? context.save()
                    } label: { Label("Supprimer", systemImage: "trash") }
                }
            }
        }
    }

    private func summary(_ e: BodyEntry) -> String {
        BodyMetric.inputs.filter { $0 != .weight }.compactMap { m in
            m.value(e, heightCm: heightCm).map { "\(m.rawValue) \(Fmt.num($0))" }
        }.joined(separator: " · ")
    }
}

struct MetricTile: View {
    let metric: BodyMetric
    let value: Double
    let delta: Double?
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: metric.icon).font(.caption.bold()).foregroundStyle(metric.color)
                Text(metric.rawValue).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Text("\(Fmt.num(value, digits: metric.digits)) \(metric.unit)").font(.title3.bold()).monospacedDigit()
            if let d = delta, abs(d) > 0.0001 {
                DeltaLabel(value: d, unit: metric.unit, lowerIsBetter: metric.lowerIsBetter)
            } else {
                Text(" ").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selected ? metric.color : Theme.stroke, lineWidth: selected ? 1.5 : 1))
    }
}

// MARK: - Analyse morpho

struct MorphologyCard: View {
    let analysis: BodyAnalysis
    @State private var expanded = false
    @State private var editHeight = false

    var body: some View {
        let a = analysis
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ANALYSE MORPHO").font(.caption.bold()).foregroundStyle(.secondary).tracking(1)
                    Text(a.hasHeight ? "\(Fmt.num(a.heightCm / 100, digits: 2)) m\(a.weight.map { " · " + Fmt.kg($0) } ?? "")" : "Renseigne ta taille")
                        .font(.title2.bold())
                }
                Spacer()
                Button { editHeight = true } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "figure.stand").font(.system(size: 30)).foregroundStyle(Theme.gradient)
                        Text(a.hasHeight ? "Modifier" : "Ajouter").font(.caption2.bold()).foregroundStyle(Theme.accent)
                    }
                    .padding(8)
                    .background(Theme.card2.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }

            if !a.hasHeight {
                Text("Ajoute ta taille (bouton à droite) pour débloquer l'IMC, le FFMI, la masse grasse estimée, ton potentiel musculaire et les calculs ajustés à ta taille.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    gauge("FFMI", a.ffmi.map { Fmt.num($0) } ?? "—", a.ffmi.map(BodyAnalysis.ffmiLabel) ?? "MG + poids", color: Theme.good)
                    gauge(a.bodyFatIsEstimate ? "MG (Navy)" : "Masse grasse", a.bodyFat.map { "\(Fmt.num($0)) %" } ?? "—", a.bodyFat == nil ? "taille + cou" : "", color: .yellow)
                    gauge("IMC", a.bmi.map { Fmt.num($0) } ?? "—", a.bmi.map { $0 < 25 ? "Normal" : "Musclé ?" } ?? "", color: .purple)
                    gauge("Taille/hauteur", a.whtr.map { Fmt.num($0, digits: 2) } ?? "—", a.whtr.map(BodyAnalysis.whtrLabel) ?? "tour de taille", color: .mint)
                    gauge("Adonis", a.adonis.map { Fmt.num($0, digits: 2) } ?? "—", a.adonis.map { "idéal 1,62 (\(Fmt.num($0 / 1.618 * 100, digits: 0)) %)" } ?? "épaules + taille", color: Theme.accent2)
                    gauge("Masse maigre", a.leanMass.map { Fmt.kg($0) } ?? "—", a.fatMass.map { "gras \(Fmt.kg($0))" } ?? "", color: .cyan)
                }

                if expanded {
                    VStack(alignment: .leading, spacing: 10) {
                        Divider().overlay(Theme.stroke)
                        row("Poids « IMC normal » pour \(Fmt.num(a.heightCm / 100, digits: 2)) m", "\(Fmt.num(a.healthyRange.lowerBound, digits: 0))–\(Fmt.num(a.healthyRange.upperBound, digits: 0)) kg")
                        row("Poids idéal (Devine)", Fmt.kg(a.devineWeight))
                        if let bmr = a.bmr {
                            row("Métabolisme de base", "\(Fmt.num(bmr, digits: 0)) kcal/j")
                        }
                        row("Amplitude par rep vs 1,75 m", Fmt.signed(a.romBonusPct, unit: "%", digits: 0))
                        Text("À ta taille, la barre parcourt plus de distance à chaque rep : à charge égale, tu fournis plus de travail qu'un gabarit moyen. Forge en tient compte dans le « travail mécanique ».")
                            .font(.caption).foregroundStyle(.secondary)

                        Divider().overlay(Theme.stroke)
                        Text("Objectifs de masse maigre (FFMI)").font(.subheadline.bold())
                        ForEach([20.0, 22.0, 24.0, 25.0], id: \.self) { f in
                            let target = a.leanMass(forFFMI: f)
                            HStack {
                                Text("FFMI \(Fmt.num(f, digits: 0))").font(.caption.bold()).frame(width: 64, alignment: .leading)
                                Text("\(Fmt.kg(target)) maigre").font(.caption)
                                Spacer()
                                Text("≈ \(Fmt.kg(target / 0.88)) à 12 %").font(.caption).foregroundStyle(.secondary)
                                if let lean = a.leanMass {
                                    Image(systemName: lean >= target ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(lean >= target ? Theme.good : .secondary).font(.caption)
                                }
                            }
                        }

                        Divider().overlay(Theme.stroke)
                        Text("Potentiel musculaire naturel (Casey Butt)").font(.subheadline.bold())
                        if let maxLean = a.maxLeanMass {
                            row("Masse maigre max estimée", Fmt.kg(maxLean))
                            row("Poids de scène à 10 % de gras", Fmt.kg(maxLean / 0.9))
                            if let lean = a.leanMass {
                                let pct = lean / maxLean * 100
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("Potentiel atteint").font(.caption)
                                        Spacer()
                                        Text("\(Fmt.num(pct, digits: 0)) %").font(.caption.bold())
                                    }
                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Theme.card2)
                                            Capsule().fill(Theme.gradient).frame(width: g.size.width * min(1, pct / 100))
                                        }
                                    }
                                    .frame(height: 8)
                                }
                            }
                        } else {
                            Text("Mesure ton tour de poignet et de cheville (onglet +) pour estimer ta masse musculaire maximale naturelle à ta taille.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Text("Estimations statistiques, pas un diagnostic médical.").font(.caption2).foregroundStyle(.tertiary)
                    }
                }

                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    HStack {
                        Text(expanded ? "Réduire" : "Analyse complète")
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    }
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(18)
        .background {
            ZStack {
                Theme.card
                LinearGradient(colors: [Color.purple.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.stroke))
        .sheet(isPresented: $editHeight) { HeightEditSheet().presentationDetents([.large]) }
    }

    private func gauge(_ title: String, _ value: String, _ sub: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.headline).monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            Text(sub).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .padding(10)
        .background(Theme.card2.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.caption)
            Spacer()
            Text(value).font(.caption.bold()).monospacedDigit()
        }
    }
}

struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

// MARK: - Saisie

struct BodyEntryEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    let entry: BodyEntry?
    @AppStorage(Prefs.heightCm) private var profileHeight = 0.0

    @State private var date = Date()
    @State private var values: [BodyMetric: String] = [:]
    @State private var notes = ""
    @State private var loaded = false

    private let mainMetrics: [BodyMetric] = [.weight, .height, .bodyFat]
    private let girth: [BodyMetric] = [.waist, .chest, .shoulders, .arms, .forearms, .thighs, .calves, .hips, .neck]
    private let skeleton: [BodyMetric] = [.wrist, .ankle]

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date", selection: $date)
                section("Poids & composition", mainMetrics, footer: "Sans balance à impédance, la masse grasse est estimée avec ton tour de taille, ton cou et ta taille (formule US Navy).")
                section("Mensurations", girth, footer: "Mesure toujours au même endroit, à froid, le matin.")
                section("Ossature (une seule fois suffit)", skeleton, footer: "Poignet + cheville + taille = estimation de ton potentiel musculaire naturel.")
                Section("Notes") {
                    TextField("Sommeil, forme, alimentation…", text: $notes, axis: .vertical)
                }
            }
            .navigationTitle(entry == nil ? "Nouvelle mesure" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() }.bold() }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func section(_ title: String, _ metrics: [BodyMetric], footer: String) -> some View {
        Section {
            ForEach(metrics) { m in
                HStack(spacing: 10) {
                    Image(systemName: m.icon).foregroundStyle(m.color).frame(width: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.rawValue)
                        if !m.hint.isEmpty { Text(m.hint).font(.caption2).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    TextField(placeholder(m), text: Binding(get: { values[m] ?? "" }, set: { values[m] = $0 }))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 70)
                    Text(m.unit).foregroundStyle(.secondary).frame(width: 26, alignment: .leading)
                }
            }
        } header: {
            Text(title)
        } footer: {
            Text(footer)
        }
    }

    private func placeholder(_ m: BodyMetric) -> String {
        let last = entries.first { $0 !== entry && m.value($0, heightCm: 0) != nil }
        if let v = last.flatMap({ m.value($0, heightCm: 0) }) { return Fmt.num(v) }
        if m == .height && profileHeight > 0 { return Fmt.num(profileHeight) }
        return "—"
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let e = entry {
            date = e.date
            notes = e.notes
            for m in BodyMetric.inputs {
                if let v = m.value(e, heightCm: 0) { values[m] = Fmt.num(v, digits: 2) }
            }
        }
    }

    private func save() {
        let e = entry ?? BodyEntry(date: date)
        if entry == nil { context.insert(e) }
        e.date = date
        e.notes = notes
        for m in BodyMetric.inputs {
            m.set(e, Fmt.parse(values[m] ?? ""))
        }
        try? context.save()
        HeightSync.syncProfile(context: context)
        WidgetSync.update(context: context)
        dismiss()
    }
}

/// La taille du profil suit toujours la dernière mesure de taille enregistrée
enum HeightSync {
    static func syncProfile(context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        if let h = all.first(where: { $0.height != nil })?.height, h > 0 {
            UserDefaults.standard.set(h, forKey: Prefs.heightCm)
        }
    }

    /// Enregistre une nouvelle taille : met à jour le profil et l'ajoute à la mesure du jour
    static func record(_ cm: Double, context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<BodyEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        if let today = all.first(where: { Calendar.current.isDateInToday($0.date) }) {
            today.height = cm
        } else {
            let e = BodyEntry(date: .now)
            e.height = cm
            context.insert(e)
        }
        try? context.save()
        UserDefaults.standard.set(cm, forKey: Prefs.heightCm)
        WidgetSync.update(context: context)
    }
}

struct HeightEditSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.heightCm) private var profileHeight = 0.0
    @State private var cm = 198.0

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Image(systemName: "ruler").font(.system(size: 40)).foregroundStyle(Theme.gradient)
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text("\(Fmt.num(cm)) cm").font(.system(size: 56, weight: .heavy, design: .rounded)).monospacedDigit()
                    Text("\(Fmt.num(cm / 100, digits: 2)) m").font(.headline).foregroundStyle(.secondary)
                }
                HStack(spacing: 14) {
                    stepButton("−1", -1)
                    stepButton("−0,5", -0.5)
                    stepButton("+0,5", 0.5)
                    stepButton("+1", 1)
                }
                Slider(value: $cm, in: 140...230, step: 0.5).tint(Theme.accent).padding(.horizontal)
                Text("Pieds nus, dos et talons contre un mur, le matin (on perd jusqu'à 1 cm dans la journée). Ta taille est utilisée pour l'IMC, le FFMI, la masse grasse estimée, ton potentiel musculaire, le travail mécanique et la nutrition.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal)
                Spacer()
                Button {
                    HeightSync.record(cm, context: context)
                    dismiss()
                } label: {
                    Label("Enregistrer ma taille", systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal)
            }
            .padding(.top, 24)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Ma taille")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } } }
            .onAppear { if profileHeight > 0 { cm = profileHeight } }
        }
    }

    private func stepButton(_ title: String, _ delta: Double) -> some View {
        Button { cm = min(230, max(140, cm + delta)) } label: {
            Text(title).font(.subheadline.bold()).frame(width: 62, height: 44).background(Theme.card2, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
