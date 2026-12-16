import SwiftUI
import UIKit

enum FacetTheme {
    static let bg = Color(red: 0.035, green: 0.035, blue: 0.055)
    static let card = Color(red: 0.085, green: 0.085, blue: 0.115)
    static let cardStroke = Color.white.opacity(0.06)
    static let violet = Color(red: 0.48, green: 0.38, blue: 1.0)
    static let cyan = Color(red: 0.24, green: 0.83, blue: 1.0)
    static let accent = LinearGradient(colors: [violet, cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let textDim = Color.white.opacity(0.55)

    static func color(for score: Double) -> Color {
        switch score {
        case ..<45: return Color(red: 1.0, green: 0.36, blue: 0.38)
        case ..<60: return Color(red: 1.0, green: 0.60, blue: 0.27)
        case ..<72: return Color(red: 1.0, green: 0.84, blue: 0.32)
        case ..<84: return Color(red: 0.47, green: 0.90, blue: 0.47)
        default: return Color(red: 0.25, green: 0.95, blue: 0.78)
        }
    }
}

struct FacetCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FacetTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(FacetTheme.cardStroke, lineWidth: 1)
            )
    }
}

struct FacetSectionTitle: View {
    let text: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon).foregroundStyle(FacetTheme.cyan)
            }
            Text(text).font(.title3.weight(.bold))
            Spacer()
        }
        .padding(.top, 6)
    }
}

struct FacetScoreRing: View {
    let score: Double
    var size: CGFloat = 160
    var lineWidth: CGFloat = 14
    var caption: String? = nil
    @State private var shown: Double

    init(score: Double, size: CGFloat = 160, lineWidth: CGFloat = 14, caption: String? = nil, animated: Bool = true) {
        self.score = score
        self.size = size
        self.lineWidth = lineWidth
        self.caption = caption
        _shown = State(initialValue: animated ? 0 : score)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, shown / 100))
                .stroke(AngularGradient(colors: [FacetTheme.violet, FacetTheme.cyan, FacetTheme.violet], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int(score.rounded()))")
                    .font(.system(size: size * 0.34, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                if let caption {
                    Text(caption)
                        .font(.system(size: max(10, size * 0.08), weight: .medium))
                        .foregroundStyle(FacetTheme.textDim)
                }
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) { shown = score }
        }
        .onChange(of: score) { _, newValue in
            withAnimation(.easeOut(duration: 0.6)) { shown = newValue }
        }
    }
}

struct FacetScoreBar: View {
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

struct FacetFacePhoto: View {
    let file: String?
    var size: CGFloat = 96

    var body: some View {
        Group {
            if let image = FacetImageFiles.load(file) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    FacetTheme.card
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: size * 0.4))
                        .foregroundStyle(FacetTheme.textDim)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(FacetTheme.accent, lineWidth: 2))
    }
}

extension View {
    func facetBackground() -> some View {
        self.background(FacetTheme.bg.ignoresSafeArea())
    }
}
