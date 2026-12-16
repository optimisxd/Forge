import SwiftUI
import UIKit

struct FacetResultView: View {
    let scan: ScanResult

    @Environment(FacetRoutineStore.self) private var routine
    @State private var shareImage: Image?
    @State private var showMethod = false
    @AppStorage("facet.psl") private var pslEnabled = true
    @State private var routineMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                hero
                categories
                pslSection
                strengthsSection
                weaknessesSection
                planSection
                faceShapeSection
                allMetricsSection
                notesSection
            }
            .padding()
        }
        .facetBackground()
        .navigationTitle("Résultat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview("Mon score Facet", image: shareImage)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .sheet(isPresented: $showMethod) { NavigationStack { FacetMethodologyView() } }
        .task { await renderShareImage() }
        .foregroundStyle(.white)
    }

    // MARK: En-tête

    private var hero: some View {
        FacetCard(padding: 20) {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    FacetFacePhoto(file: scan.frontImageFile, size: 84)
                    if let side = scan.sideImageFile {
                        FacetFacePhoto(file: side, size: 84)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(scan.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(FacetTheme.textDim)
                        Label((scan.source ?? .scan).label, systemImage: (scan.source ?? .scan).icon)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08), in: Capsule())
                        Text("Visage \(scan.faceShape.label.lowercased())")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08), in: Capsule())
                    }
                }

                HStack(spacing: 22) {
                    FacetScoreRing(score: scan.overall, size: 150, lineWidth: 13, caption: "note globale")
                    VStack(alignment: .leading, spacing: 10) {
                        Text(scan.tier)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        FacetPSLBadge(score: scan.overall)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Potentiel")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(FacetTheme.textDim)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(Int(scan.potential.rounded()))")
                                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                                    .foregroundStyle(FacetTheme.accent)
                                Text(String(format: "+%.0f", max(0, scan.potential - scan.overall)))
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(FacetTheme.cyan)
                            }
                            HStack(spacing: 6) {
                                Text("en appliquant les conseils")
                                    .font(.caption2)
                                    .foregroundStyle(FacetTheme.textDim)
                                FacetPSLBadge(score: scan.potential, compact: true)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                Button {
                    showMethod = true
                } label: {
                    Label("Comment la note est calculée", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(FacetTheme.textDim)
                }
            }
        }
    }

    // MARK: Catégories

    private var categories: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(MetricCategory.allCases) { c in
                if let s = scan.categoryScore(c) {
                    FacetCategoryTile(category: c, score: s)
                }
            }
        }
    }

    // MARK: Échelle PSL

    @ViewBuilder
    private var pslSection: some View {
        if pslEnabled {
            VStack(spacing: 10) {
                FacetSectionTitle(text: "Échelle PSL", icon: "chart.bar.fill")
                FacetCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        FacetPSLScaleView(score: scan.overall, potential: scan.potential)
                        Text("Tier calculé à partir de la note /100. Les seuils sont provisoires tant que l'échelle n'est pas calibrée sur plusieurs visages.")
                            .font(.caption2)
                            .foregroundStyle(FacetTheme.textDim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: Points forts / défauts

    private var strengthsSection: some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Points forts", icon: "star.fill")
            ForEach(scan.strengths) { m in
                NavigationLink {
                    FacetMetricDetailView(metric: m, sex: scan.sex)
                } label: {
                    traitRow(m, icon: "checkmark.seal.fill", tint: .green, text: m.id.info.strength)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var weaknessesSection: some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Défauts", icon: "exclamationmark.triangle.fill")
            ForEach(scan.weaknesses) { m in
                NavigationLink {
                    FacetMetricDetailView(metric: m, sex: scan.sex)
                } label: {
                    traitRow(m, icon: "arrow.down.right.circle.fill", tint: .orange,
                             text: ScoringEngine.weaknessText(for: m, sex: scan.sex))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func traitRow(_ m: MetricResult, icon: String, tint: Color, text: String) -> some View {
        FacetCard(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(m.id.info.name).font(.headline)
                        Spacer()
                        Text("\(Int(m.score.rounded()))")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(FacetTheme.color(for: m.score))
                    }
                    Text(text)
                        .font(.subheadline)
                        .foregroundStyle(FacetTheme.textDim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Plan d'amélioration

    private var planSection: some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Comment t'améliorer", icon: "arrow.up.forward.circle.fill")

            let targets = improvementTargets
            ForEach(targets) { m in
                FacetCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(m.id.info.name).font(.headline)
                            Spacer()
                            if m.id.info.improvable {
                                Text("Améliorable")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(FacetTheme.cyan.opacity(0.18), in: Capsule())
                                    .foregroundStyle(FacetTheme.cyan)
                            } else {
                                Text("Structurel · style")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                                    .foregroundStyle(FacetTheme.textDim)
                            }
                        }
                        ForEach(Array(m.id.info.tips.prefix(4).enumerated()), id: \.offset) { _, tip in
                            HStack(alignment: .top, spacing: 8) {
                                Circle().fill(FacetTheme.accent).frame(width: 6, height: 6).padding(.top, 7)
                                Text(tip)
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.85))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }

            Button {
                let n = routine.adapt(to: scan)
                routineMessage = n > 0 ? "\(n) habitude\(n > 1 ? "s" : "") ajoutée\(n > 1 ? "s" : "") à ta routine" : "Ta routine contient déjà ces habitudes"
            } label: {
                Label(routineMessage ?? "Adapter ma routine à ce scan", systemImage: routineMessage == nil ? "plus.circle.fill" : "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(routineMessage != nil)
        }
    }

    /// Les critères à travailler en priorité : d'abord les améliorables, puis les structurels.
    private var improvementTargets: [MetricResult] {
        let weak = scan.weaknesses
        let improvable = weak.filter { $0.id.info.improvable }
        let structural = weak.filter { !$0.id.info.improvable }
        var list = improvable + structural
        // On ajoute toujours la peau si elle n'est pas parfaite : c'est le levier le plus rapide.
        if !list.contains(where: { $0.id.category == .skin }),
           let skin = scan.metrics(in: .skin).min(by: { $0.score < $1.score }), skin.score < 85 {
            list.append(skin)
        }
        return Array(list.prefix(5))
    }

    // MARK: Forme du visage

    private var faceShapeSection: some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Forme du visage", icon: "face.dashed")
            FacetCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(scan.faceShape.label)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(FacetTheme.accent)
                    Text(MetricCatalog.shapeDescription(scan.faceShape))
                        .font(.subheadline)
                        .foregroundStyle(FacetTheme.textDim)
                    Text("Coupes qui te vont")
                        .font(.headline)
                        .padding(.top, 4)
                    FacetFlowTags(tags: MetricCatalog.haircuts(scan.faceShape, sex: scan.sex))
                }
            }
        }
    }

    // MARK: Tous les critères

    private var allMetricsSection: some View {
        VStack(spacing: 10) {
            FacetSectionTitle(text: "Les 18 critères", icon: "list.bullet.rectangle")
            ForEach(MetricCategory.allCases) { c in
                let ms = scan.metrics(in: c)
                if !ms.isEmpty {
                    FacetCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 12) {
                            Label(c.label, systemImage: c.icon)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(FacetTheme.cyan)
                            ForEach(ms) { m in
                                NavigationLink {
                                    FacetMetricDetailView(metric: m, sex: scan.sex)
                                } label: {
                                    VStack(spacing: 6) {
                                        HStack {
                                            Text(m.id.info.name).font(.subheadline)
                                            Spacer()
                                            Text(m.id.info.format(m.value))
                                                .font(.caption)
                                                .foregroundStyle(FacetTheme.textDim)
                                            Text("\(Int(m.score.rounded()))")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(FacetTheme.color(for: m.score))
                                                .frame(width: 30, alignment: .trailing)
                                            Image(systemName: "chevron.right")
                                                .font(.caption2)
                                                .foregroundStyle(FacetTheme.textDim)
                                        }
                                        FacetScoreBar(score: m.score)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var notesSection: some View {
        if !scan.notes.isEmpty {
            FacetCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Remarques sur ce scan", systemImage: "lightbulb")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.yellow)
                    ForEach(scan.notes, id: \.self) { n in
                        Text("• " + n)
                            .font(.footnote)
                            .foregroundStyle(FacetTheme.textDim)
                    }
                }
            }
        }
    }

    // MARK: Partage

    @MainActor
    private func renderShareImage() {
        let card = FacetShareCardView(scan: scan, photo: FacetImageFiles.load(scan.frontImageFile))
            .frame(width: 360, height: 640)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let ui = renderer.uiImage {
            shareImage = Image(uiImage: ui)
        }
    }
}

/// Petites étiquettes qui passent à la ligne.
struct FacetFlowTags: View {
    let tags: [String]

    var body: some View {
        FacetFlowLayout(spacing: 8) {
            ForEach(tags, id: \.self) { t in
                Text(t)
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
        }
    }
}

struct FacetFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += s.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, s.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}
