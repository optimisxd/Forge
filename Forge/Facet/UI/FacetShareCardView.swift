import SwiftUI
import UIKit

/// Carte 9:16 rendue en image pour les stories.
struct FacetShareCardView: View {
    let scan: ScanResult
    let photo: UIImage?

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.06, green: 0.05, blue: 0.12), Color(red: 0.02, green: 0.02, blue: 0.04)],
                           startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(FacetTheme.violet.opacity(0.35))
                .blur(radius: 80)
                .frame(width: 300)
                .offset(x: -90, y: -200)
            Circle()
                .fill(FacetTheme.cyan.opacity(0.25))
                .blur(radius: 80)
                .frame(width: 260)
                .offset(x: 110, y: 160)

            VStack(spacing: 18) {
                HStack {
                    Image(systemName: "faceid")
                    Text("FACET").font(.system(size: 15, weight: .heavy, design: .rounded)).tracking(3)
                    Spacer()
                    Text(scan.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(FacetTheme.textDim)
                }
                .padding(.top, 8)

                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 130, height: 130)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(FacetTheme.accent, lineWidth: 3))
                }

                FacetScoreRing(score: scan.overall, size: 150, lineWidth: 12, caption: "/ 100", animated: false)

                Text(scan.tier)
                    .font(.headline)
                FacetPSLBadge(score: scan.overall)

                HStack(spacing: 6) {
                    Text("Potentiel")
                        .foregroundStyle(FacetTheme.textDim)
                    Text("\(Int(scan.potential.rounded()))")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(FacetTheme.cyan)
                }
                .font(.subheadline)

                VStack(spacing: 9) {
                    ForEach(MetricCategory.allCases) { c in
                        if let s = scan.categoryScore(c) {
                            HStack(spacing: 10) {
                                Text(c.label)
                                    .font(.footnote.weight(.semibold))
                                    .frame(width: 78, alignment: .leading)
                                FacetScoreBar(score: s)
                                Text("\(Int(s.rounded()))")
                                    .font(.footnote.weight(.bold))
                                    .frame(width: 26, alignment: .trailing)
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Spacer(minLength: 0)
            }
            .padding(24)
            .foregroundStyle(.white)
        }
    }
}
