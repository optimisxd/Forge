import SwiftUI
import Charts

struct FacetHistoryView: View {
    @Environment(FacetScanStore.self) private var store
    @State private var selected: MetricCategory?
    @State private var toDelete: ScanResult?

    var body: some View {
        NavigationStack {
            Group {
                if store.scans.isEmpty {
                    ContentUnavailableView("Aucun scan pour l'instant",
                                           systemImage: "chart.line.uptrend.xyaxis",
                                           description: Text("Fais un scan dans l'onglet Scan, puis refais-en un chaque semaine dans la même lumière pour suivre ta progression."))
                } else {
                    List {
                        Section {
                            summary
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets())
                        }
                        Section {
                            chartCard
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets())
                        }
                        Section("Tous les scans") {
                            ForEach(store.sorted) { scan in
                                NavigationLink(value: scan) {
                                    row(scan)
                                }
                                .listRowBackground(FacetTheme.card)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        toDelete = scan
                                    } label: {
                                        Label("Supprimer", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listSectionSpacing(14)
                }
            }
            .facetBackground()
            .navigationTitle("Progrès")
            .toolbar { ToolbarItem(placement: .topBarLeading) { FacetCloseButton() } }
            .navigationDestination(for: ScanResult.self) { scan in
                FacetResultView(scan: scan)
            }
            .confirmationDialog("Supprimer ce scan ?",
                                isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    if let s = toDelete { store.delete(s) }
                    toDelete = nil
                }
            } message: {
                Text("La photo et les résultats seront effacés de ton iPhone.")
            }
        }
    }

    // MARK: Résumé

    private var summary: some View {
        let scans = store.chronological
        let first = scans.first?.overall ?? 0
        let last = scans.last?.overall ?? 0
        let best = store.best?.overall ?? 0
        return HStack(spacing: 10) {
            statTile("Scans", "\(scans.count)", FacetTheme.textDim)
            statTile("Meilleur", "\(Int(best.rounded()))", FacetTheme.cyan)
            statTile("Évolution", String(format: "%+.0f", last - first), last - first >= 0 ? .green : .orange)
        }
    }

    private func statTile(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.weight(.heavy))
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(FacetTheme.textDim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(FacetTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: Courbe

    private struct Point: Identifiable {
        let id = UUID()
        let date: Date
        let value: Double
        let series: String
    }

    private var points: [Point] {
        var out: [Point] = []
        for s in store.chronological {
            if let c = selected {
                if let v = s.categoryScore(c) {
                    out.append(Point(date: s.date, value: v, series: c.label))
                }
            } else {
                out.append(Point(date: s.date, value: s.overall, series: "Note"))
                out.append(Point(date: s.date, value: s.potential, series: "Potentiel"))
            }
        }
        return out
    }

    private var chartCard: some View {
        FacetCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Global", isOn: selected == nil) { selected = nil }
                        ForEach(MetricCategory.allCases) { c in
                            chip(c.label, isOn: selected == c) { selected = c }
                        }
                    }
                }

                Chart(points) { p in
                    LineMark(x: .value("Date", p.date), y: .value("Score", p.value))
                        .foregroundStyle(by: .value("Série", p.series))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    PointMark(x: .value("Date", p.date), y: .value("Score", p.value))
                        .foregroundStyle(by: .value("Série", p.series))
                        .symbolSize(40)
                }
                .chartForegroundStyleScale(domain: seriesNames, range: seriesColors)
                .chartYScale(domain: 0...100)
                .chartLegend(position: .bottom)
                .frame(height: 220)
            }
            .foregroundStyle(.white)
        }
    }

    private var seriesNames: [String] {
        if let c = selected { return [c.label] }
        return ["Note", "Potentiel"]
    }

    private var seriesColors: [Color] {
        selected == nil ? [FacetTheme.cyan, FacetTheme.violet] : [FacetTheme.cyan]
    }

    private func chip(_ text: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(isOn ? AnyShapeStyle(FacetTheme.accent) : AnyShapeStyle(Color.white.opacity(0.08)), in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }

    // MARK: Ligne

    private func row(_ scan: ScanResult) -> some View {
        HStack(spacing: 14) {
            FacetFacePhoto(file: scan.frontImageFile, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(scan.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    Image(systemName: (scan.source ?? .scan).icon)
                    Text(scan.tier)
                    FacetPSLBadge(score: scan.overall, compact: true)
                }
                .font(.caption)
                .foregroundStyle(FacetTheme.textDim)
            }
            Spacer()
            if let prev = store.previous(before: scan) {
                let d = scan.overall - prev.overall
                Text(String(format: "%+.1f", d))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(d >= 0 ? Color.green : Color.orange)
            }
            Text("\(Int(scan.overall.rounded()))")
                .font(.title3.weight(.heavy))
                .foregroundStyle(FacetTheme.color(for: scan.overall))
        }
        .padding(.vertical, 4)
        .foregroundStyle(.white)
    }
}
