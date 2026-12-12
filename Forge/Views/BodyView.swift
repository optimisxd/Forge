import SwiftUI
import SwiftData
import Charts

enum BodyMetric: String, CaseIterable, Identifiable {
    case weight = "Poids"
    case bodyFat = "Masse grasse"
    case leanMass = "Masse maigre"
    case bmi = "IMC"
    case ffmi = "FFMI"
    case waist = "Tour de taille"
    case chest = "Poitrine"
    case shoulders = "Épaules"
    case arms = "Bras"
    case thighs = "Cuisses"
    case calves = "Mollets"
    case hips = "Hanches"
    case neck = "Cou"

    var id: String { rawValue }

    var unit: String {
        switch self {
        case .weight, .leanMass: return "kg"
        case .bodyFat: return "%"
        case .bmi, .ffmi: return ""
        default: return "cm"
        }
    }

    var isDerived: Bool { self == .bmi || self == .ffmi || self == .leanMass }

    /// Pour les deltas : une baisse est-elle une bonne nouvelle ?
    var lowerIsBetter: Bool { self == .bodyFat || self == .waist }

    static var inputs: [BodyMetric] { allCases.filter { !$0.isDerived } }

    func value(_ e: BodyEntry, heightCm: Double) -> Double? {
        switch self {
        case .weight: return e.weight
        case .bodyFat: return e.bodyFat
        case .leanMass:
            guard let w = e.weight, let bf = e.bodyFat else { return nil }
            return w * (1 - bf / 100)
        case .bmi:
            guard let w = e.weight else { return nil }
            return Stats.bmi(weight: w, heightCm: heightCm)
        case .ffmi:
            guard let w = e.weight, let bf = e.bodyFat else { return nil }
            return Stats.ffmi(weight: w, bodyFat: bf, heightCm: heightCm)
        case .waist: return e.waist
        case .chest: return e.chest
        case .shoulders: return e.shoulders
        case .arms: return e.arms
        case .thighs: return e.thighs
        case .calves: return e.calves
        case .hips: return e.hips
        case .neck: return e.neck
        }
    }

    func set(_ e: BodyEntry, _ v: Double?) {
        switch self {
        case .weight: e.weight = v
        case .bodyFat: e.bodyFat = v
        case .waist: e.waist = v
        case .chest: e.chest = v
        case .shoulders: e.shoulders = v
        case .arms: e.arms = v
        case .thighs: e.thighs = v
        case .calves: e.calves = v
        case .hips: e.hips = v
        case .neck: e.neck = v
        case .leanMass, .bmi, .ffmi: break
        }
    }
}

struct BodyView: View {
    enum TimeRange: String, CaseIterable { case m1 = "1M", m3 = "3M", y1 = "1A", all = "Tout" }

    @Environment(\.modelContext) private var context
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @AppStorage(Prefs.goalWeight) private var goalWeight = 0.0
    @State private var metric: BodyMetric = .weight
    @State private var range: TimeRange = .m3
    @State private var showNew = false
    @State private var editing: BodyEntry?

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
        let vals = entries.compactMap { e in m.value(e, heightCm: heightCm).map { (e.date, $0) } }
        guard let first = vals.first else { return nil }
        let prev = vals.dropFirst().first?.1
        return (first.1, prev.map { first.1 - $0 })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(BodyMetric.allCases) { m in
                            if let r = latest(m) {
                                let v = r.0
                                let d = r.1
                                Button { metric = m } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(m.rawValue).font(.caption).foregroundStyle(.secondary)
                                        Text("\(Fmt.num(v)) \(m.unit)").font(.title3.bold()).monospacedDigit()
                                        if let d, d != 0 {
                                            DeltaLabel(value: d, unit: m.unit, lowerIsBetter: m.lowerIsBetter)
                                        } else {
                                            Text(" ").font(.caption)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(metric == m ? Theme.accent : .clear, lineWidth: 1.5))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    if heightCm <= 0 {
                        Text("Renseigne ta taille dans Réglages pour l'IMC et le FFMI.").textCase(nil)
                    }
                }

                Section {
                    Picker("Mesure", selection: $metric) {
                        ForEach(BodyMetric.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Période", selection: $range) {
                        ForEach(TimeRange.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    chart
                }

                Section("Historique") {
                    if entries.isEmpty {
                        ContentUnavailableView("Aucune mesure", systemImage: "scalemass", description: Text("Ajoute ta première pesée avec le bouton +."))
                    }
                    ForEach(entries) { e in
                        Button { editing = e } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Fmt.date(e.date)).foregroundStyle(.primary)
                                    Text(summary(e)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if let w = e.weight { Text(Fmt.kg(w)).bold().monospacedDigit().foregroundStyle(.primary) }
                            }
                        }
                    }
                    .onDelete { idx in
                        for i in idx { context.delete(entries[i]) }
                        try? context.save()
                    }
                }
            }
            .screenBackground()
            .navigationTitle("Corps")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showNew = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showNew) { BodyEntryEditView(entry: nil) }
            .sheet(item: $editing) { e in BodyEntryEditView(entry: e) }
        }
    }

    @ViewBuilder
    private var chart: some View {
        let pts = entries.filter { $0.date >= rangeStart }
            .compactMap { e in metric.value(e, heightCm: heightCm).map { ChartPoint(date: e.date, value: $0) } }
            .sorted { $0.date < $1.date }
        if pts.count < 2 {
            Text("Il faut au moins 2 mesures sur la période pour tracer la courbe.")
                .font(.caption).foregroundStyle(.secondary).frame(height: 80)
        } else {
            let first = pts.first?.value ?? 0
            let last = pts.last?.value ?? 0
            HStack {
                Text("\(Fmt.num(last)) \(metric.unit)").font(.title2.bold())
                DeltaLabel(value: last - first, unit: metric.unit, lowerIsBetter: metric.lowerIsBetter)
                Spacer()
            }
            Chart {
                ForEach(pts) { p in
                    AreaMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                        .foregroundStyle(Theme.accent)
                        .interpolationMethod(.catmullRom)
                    PointMark(x: .value("Date", p.date), y: .value(metric.rawValue, p.value))
                        .foregroundStyle(Theme.accent2)
                        .symbolSize(30)
                }
                if metric == .weight && goalWeight > 0 {
                    RuleMark(y: .value("Objectif", goalWeight))
                        .foregroundStyle(Theme.good)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Objectif \(Fmt.num(goalWeight))").font(.caption2).foregroundStyle(Theme.good)
                        }
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 220)
        }
    }

    private func summary(_ e: BodyEntry) -> String {
        BodyMetric.inputs.filter { $0 != .weight }.compactMap { m in
            m.value(e, heightCm: heightCm).map { "\(m.rawValue) \(Fmt.num($0))" }
        }.joined(separator: " · ")
    }
}

struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}

struct BodyEntryEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    let entry: BodyEntry?

    @State private var date = Date()
    @State private var values: [BodyMetric: String] = [:]
    @State private var notes = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Date", selection: $date)
                Section {
                    ForEach(BodyMetric.inputs) { m in
                        HStack {
                            Text(m.rawValue)
                            Spacer()
                            TextField(placeholder(m), text: Binding(get: { values[m] ?? "" }, set: { values[m] = $0 }))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 90)
                            Text(m.unit).foregroundStyle(.secondary).frame(width: 28, alignment: .leading)
                        }
                    }
                } header: {
                    Text("Mesures")
                } footer: {
                    Text("Laisse vide ce que tu n'as pas mesuré. Le gris indique ta dernière valeur. Mensurations : mesure toujours au même endroit, à froid.")
                }
                Section("Notes") {
                    TextField("Sommeil, forme, alimentation…", text: $notes, axis: .vertical)
                }
            }
            .navigationTitle(entry == nil ? "Nouvelle mesure" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func placeholder(_ m: BodyMetric) -> String {
        let last = entries.first { $0 !== entry && m.value($0, heightCm: 0) != nil }
        return last.flatMap { m.value($0, heightCm: 0) }.map { Fmt.num($0) } ?? "—"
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
        dismiss()
    }
}
