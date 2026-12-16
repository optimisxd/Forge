import SwiftUI

struct FacetHomeView: View {
    @Environment(FacetScanStore.self) private var store
    @Environment(FacetRoutineStore.self) private var routine
    @AppStorage(Prefs.sex) private var sexRaw = "H"

    @State private var showScan = false
    @State private var showImport = false
    @State private var opened: ScanResult?

    private var sex: FacetSex { FacetSex(forgeCode: sexRaw) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let last = store.latest {
                        lastScanCard(last)
                    } else {
                        emptyCard
                    }
                    scanButton
                    importButton
                    if let last = store.latest {
                        quickCategories(last)
                    }
                    routineCard
                }
                .padding()
            }
            .facetBackground()
            .navigationTitle("Facet")
            .toolbar { ToolbarItem(placement: .topBarLeading) { FacetCloseButton() } }
            .navigationDestination(item: $opened) { scan in
                FacetResultView(scan: scan)
            }
            .sheet(isPresented: $showImport) {
                FacetPhotoImportView(sex: sex) { result in
                    store.add(result)
                    showImport = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        opened = result
                    }
                }
            }
            .fullScreenCover(isPresented: $showScan) {
                FacetScanView(sex: sex) { result in
                    store.add(result)
                    showScan = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        opened = result
                    }
                }
            }
        }
    }

    // MARK: Cartes

    private func lastScanCard(_ scan: ScanResult) -> some View {
        Button {
            opened = scan
        } label: {
            FacetCard(padding: 20) {
                HStack(spacing: 18) {
                    FacetScoreRing(score: scan.overall, size: 120, lineWidth: 11, caption: "/ 100")
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Dernier scan")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(FacetTheme.textDim)
                        Text(scan.tier)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        FacetPSLBadge(score: scan.overall)
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.right")
                            Text("Potentiel \(Int(scan.potential.rounded()))")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(FacetTheme.cyan)
                        if let prev = store.previous(before: scan) {
                            deltaLabel(scan.overall - prev.overall)
                        }
                        Text(scan.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(FacetTheme.textDim)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func deltaLabel(_ d: Double) -> some View {
        let up = d >= 0
        return HStack(spacing: 4) {
            Image(systemName: up ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
            Text(String(format: "%+.1f depuis le scan précédent", d))
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(up ? Color.green : Color.orange)
    }

    private var emptyCard: some View {
        FacetCard(padding: 22) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "faceid")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(FacetTheme.accent)
                Text("Ton premier scan")
                    .font(.title2.weight(.bold))
                Text("30 secondes : une capture de face, puis tu tournes la tête sur le côté. Tu obtiens ta note sur 100, tes points forts, tes défauts et comment progresser.")
                    .foregroundStyle(FacetTheme.textDim)
            }
            .foregroundStyle(.white)
        }
    }

    private var scanButton: some View {
        Button {
            showScan = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "viewfinder")
                Text(store.scans.isEmpty ? "Lancer le scan" : "Nouveau scan")
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(FacetTheme.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .foregroundStyle(.white)
            .shadow(color: FacetTheme.violet.opacity(0.45), radius: 18, y: 6)
        }
    }

    private var importButton: some View {
        Button {
            showImport = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "photo.on.rectangle.angled")
                Text("Analyser des photos")
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .foregroundStyle(.white)
        }
    }

    private func quickCategories(_ scan: ScanResult) -> some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Par catégorie", icon: "square.grid.2x2")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(MetricCategory.allCases) { c in
                    if let s = scan.categoryScore(c) {
                        FacetCategoryTile(category: c, score: s)
                    }
                }
            }
        }
    }

    private var routineCard: some View {
        FacetCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: max(0.001, routine.todayProgress))
                        .stroke(FacetTheme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(routine.todayProgress * 100))%")
                        .font(.caption.weight(.bold))
                }
                .frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Routine du jour").font(.headline)
                    Text(routine.streak > 0 ? "🔥 Série de \(routine.streak) jour\(routine.streak > 1 ? "s" : "")" : "Coche tes habitudes dans l'onglet Routine")
                        .font(.subheadline)
                        .foregroundStyle(FacetTheme.textDim)
                }
                Spacer()
            }
            .foregroundStyle(.white)
        }
    }
}

struct FacetCategoryTile: View {
    let category: MetricCategory
    let score: Double

    var body: some View {
        FacetCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: category.icon)
                        .foregroundStyle(FacetTheme.cyan)
                    Text(category.label)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(score.rounded()))")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(FacetTheme.color(for: score))
                }
                FacetScoreBar(score: score)
            }
            .foregroundStyle(.white)
        }
    }
}
