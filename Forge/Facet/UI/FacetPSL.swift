import SwiftUI

/// Échelle PSL (looksmaxxing) dérivée de la note /100.
/// Les seuils sont dans `thresholds` : à resserrer quand l'échelle aura été calibrée sur plusieurs visages.
enum PSLTier: Int, CaseIterable, Identifiable {
    case sub3, sub5, ltn, mtn, htn, chadlite, chad, adamlite, adam, trueAdam

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .sub3: return "Sub 3"
        case .sub5: return "Sub 5"
        case .ltn: return "LTN"
        case .mtn: return "Average"
        case .htn: return "HTN"
        case .chadlite: return "Chadlite"
        case .chad: return "Chad"
        case .adamlite: return "Adamlite"
        case .adam: return "Adam"
        case .trueAdam: return "True Adam"
        }
    }

    var fullName: String {
        switch self {
        case .ltn: return "LTN · Low-tier normie"
        case .mtn: return "Average · Mid-tier normie"
        case .htn: return "HTN · High-tier normie"
        default: return label
        }
    }

    /// Note /100 minimale pour atteindre chaque tier (même ordre que les cas).
    static let thresholds: [Double] = [0, 40, 52, 62, 70, 77, 83, 89, 93, 97]

    /// Points (note /100 → PSL) pour l'interpolation de la valeur PSL affichée.
    private static let pslCurve: [(Double, Double)] = [
        (0, 1.0), (40, 3.0), (52, 3.5), (62, 4.0), (70, 4.75), (77, 5.5),
        (83, 6.25), (89, 7.0), (93, 7.5), (97, 8.0), (100, 8.0)
    ]

    static func from(score: Double) -> PSLTier {
        var tier = PSLTier.sub3
        for t in allCases where score >= thresholds[t.rawValue] { tier = t }
        return tier
    }

    static func psl(score: Double) -> Double {
        let s = min(100, max(0, score))
        for i in 0..<(pslCurve.count - 1) {
            let (x0, y0) = pslCurve[i], (x1, y1) = pslCurve[i + 1]
            if s >= x0 && s <= x1 {
                let t = x1 == x0 ? 0 : (s - x0) / (x1 - x0)
                return y0 + t * (y1 - y0)
            }
        }
        return 8.0
    }

    var color: Color {
        switch self {
        case .sub3: return Color(red: 1.0, green: 0.36, blue: 0.38)
        case .sub5: return Color(red: 1.0, green: 0.52, blue: 0.3)
        case .ltn: return Color(red: 1.0, green: 0.7, blue: 0.3)
        case .mtn: return Color(red: 1.0, green: 0.84, blue: 0.32)
        case .htn: return Color(red: 0.6, green: 0.9, blue: 0.4)
        case .chadlite: return Color(red: 0.35, green: 0.9, blue: 0.55)
        case .chad: return Color(red: 0.25, green: 0.9, blue: 0.8)
        case .adamlite: return FacetTheme.cyan
        case .adam: return FacetTheme.violet
        case .trueAdam: return Color(red: 1.0, green: 0.8, blue: 0.35)
        }
    }

    /// Plage de notes couverte par le tier, pour l'affichage.
    var rangeText: String {
        let lo = Int(Self.thresholds[rawValue])
        if rawValue + 1 < Self.thresholds.count {
            return "\(lo)–\(Int(Self.thresholds[rawValue + 1]) - 1)"
        }
        return "\(lo)+"
    }
}

/// Badge « Chad · PSL 6.3 », masqué si l'échelle PSL est désactivée dans les réglages.
struct FacetPSLBadge: View {
    let score: Double
    var compact = false
    @AppStorage("facet.psl") private var enabled = true

    var body: some View {
        if enabled {
            let tier = PSLTier.from(score: score)
            HStack(spacing: 5) {
                Text(tier.label)
                    .fontWeight(.heavy)
                if !compact {
                    Text(String(format: "PSL %.1f", PSLTier.psl(score: score)))
                        .opacity(0.75)
                }
            }
            .font(compact ? .caption2 : .caption)
            .foregroundStyle(tier.color)
            .padding(.horizontal, compact ? 7 : 10)
            .padding(.vertical, compact ? 3 : 5)
            .background(tier.color.opacity(0.15), in: Capsule())
            .overlay(Capsule().stroke(tier.color.opacity(0.35), lineWidth: 1))
        }
    }
}

/// Échelle complète, avec ta position et celle de ton potentiel.
struct FacetPSLScaleView: View {
    let score: Double
    let potential: Double

    var body: some View {
        let current = PSLTier.from(score: score)
        let target = PSLTier.from(score: potential)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(PSLTier.allCases.reversed())) { t in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(t.color.opacity(t == current ? 1 : 0.35))
                        .frame(width: 6, height: 20)
                    Text(t.fullName)
                        .font(.subheadline.weight(t == current ? .heavy : .regular))
                        .foregroundStyle(t == current ? t.color : Color.white.opacity(0.7))
                    Spacer()
                    if t == current {
                        Text("toi")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(t.color.opacity(0.2), in: Capsule())
                            .foregroundStyle(t.color)
                    } else if t == target && target != current {
                        Text("potentiel")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(FacetTheme.cyan)
                    }
                    Text(t.rangeText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(FacetTheme.textDim)
                        .frame(width: 46, alignment: .trailing)
                }
            }
        }
    }
}
