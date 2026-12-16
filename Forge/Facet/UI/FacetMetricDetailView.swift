import SwiftUI

struct FacetMetricDetailView: View {
    let metric: MetricResult
    let sex: FacetSex

    private var info: MetricInfo { metric.id.info }
    private var spec: MetricSpec { ScoringEngine.spec(metric.id, sex: sex) }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                FacetCard(padding: 20) {
                    VStack(spacing: 14) {
                        Label(metric.id.category.label, systemImage: metric.id.category.icon)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(FacetTheme.cyan)
                        FacetScoreRing(score: metric.score, size: 130, lineWidth: 12, caption: "/ 100")
                        HStack {
                            valueBlock("Ta mesure", info.format(metric.value))
                            Divider().frame(height: 36).overlay(Color.white.opacity(0.15))
                            valueBlock("Zone idéale", idealText)
                        }
                        FacetRangeGauge(value: metric.value, spec: spec)
                            .frame(height: 34)
                    }
                    .frame(maxWidth: .infinity)
                }

                FacetCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ce qu'on mesure").font(.headline)
                        Text(info.explanation)
                            .font(.subheadline)
                            .foregroundStyle(FacetTheme.textDim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                FacetCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(metric.score >= 80 ? "Verdict : point fort" : (metric.score >= 68 ? "Verdict : correct" : "Verdict : à travailler"))
                            .font(.headline)
                            .foregroundStyle(FacetTheme.color(for: metric.score))
                        Text(metric.score >= 80 ? info.strength : ScoringEngine.weaknessText(for: metric, sex: sex))
                            .font(.subheadline)
                            .foregroundStyle(FacetTheme.textDim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                FacetCard(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Conseils").font(.headline)
                            Spacer()
                            Text(info.improvable ? "Améliorable" : "Surtout structurel")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(info.improvable ? FacetTheme.cyan : FacetTheme.textDim)
                        }
                        ForEach(Array(info.tips.enumerated()), id: \.offset) { _, tip in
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
            .padding()
        }
        .facetBackground()
        .foregroundStyle(.white)
        .navigationTitle(info.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var idealText: String {
        spec.lowerIsBetter ? "≤ \(info.format(spec.hi))" : "\(info.format(spec.lo)) – \(info.format(spec.hi))"
    }

    private func valueBlock(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(FacetTheme.textDim)
            Text(value).font(.headline)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Jauge horizontale : zone idéale en surbrillance et position de ta mesure.
struct FacetRangeGauge: View {
    let value: Double
    let spec: MetricSpec

    var body: some View {
        GeometryReader { geo in
            let lo = spec.lowerIsBetter ? 0 : spec.lo - spec.tol * 2
            let hi = spec.hi + spec.tol * 2
            let span = max(hi - lo, 1e-9)
            let w = geo.size.width
            let idealStart = CGFloat((max(spec.lowerIsBetter ? 0 : spec.lo, lo) - lo) / span) * w
            let idealEnd = CGFloat((spec.hi - lo) / span) * w
            let pos = CGFloat((min(max(value, lo), hi) - lo) / span) * w

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 8)
                Capsule()
                    .fill(FacetTheme.accent)
                    .frame(width: max(4, idealEnd - idealStart), height: 8)
                    .offset(x: idealStart)
                Circle()
                    .fill(.white)
                    .frame(width: 18, height: 18)
                    .shadow(color: .black.opacity(0.5), radius: 3)
                    .offset(x: pos - 9)
            }
            .frame(height: geo.size.height)
        }
    }
}
