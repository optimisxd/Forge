import Foundation

enum FacetSex: String, Codable, CaseIterable, Identifiable {
    case male, female
    var id: String { rawValue }
    var label: String { self == .male ? "Homme" : "Femme" }

    /// Code utilisé par Forge (Prefs.sex) : "H" / "F".
    var forgeCode: String { self == .male ? "H" : "F" }
    init(forgeCode: String) { self = forgeCode == "F" ? .female : .male }
}

enum MetricCategory: String, Codable, CaseIterable, Identifiable {
    case harmony, eyes, jaw, profile, features, skin

    var id: String { rawValue }

    var label: String {
        switch self {
        case .harmony: return "Harmonie"
        case .eyes: return "Yeux"
        case .jaw: return "Mâchoire"
        case .profile: return "Profil"
        case .features: return "Traits"
        case .skin: return "Peau"
        }
    }

    var icon: String {
        switch self {
        case .harmony: return "square.grid.3x3"
        case .eyes: return "eye"
        case .jaw: return "chevron.compact.down"
        case .profile: return "person.fill.viewfinder"
        case .features: return "mouth"
        case .skin: return "sparkles"
        }
    }

    /// Poids dans la note globale (somme = 1).
    var weight: Double {
        switch self {
        case .harmony: return 0.22
        case .eyes: return 0.17
        case .jaw: return 0.15
        case .profile: return 0.14
        case .features: return 0.12
        case .skin: return 0.20
        }
    }
}

enum MetricID: String, Codable, CaseIterable, Identifiable {
    case symmetry, thirds, lowerThird, fwhr
    case canthalTilt, eyeSpacing, eyeShape
    case jawRatio, jawAngle
    case chinProjection, eLine, noseProjection
    case noseWidth, mouthWidth, lipRatio
    case skinTexture, skinClarity, skinEvenness

    var id: String { rawValue }

    var category: MetricCategory {
        switch self {
        case .symmetry, .thirds, .lowerThird, .fwhr: return .harmony
        case .canthalTilt, .eyeSpacing, .eyeShape: return .eyes
        case .jawRatio, .jawAngle: return .jaw
        case .chinProjection, .eLine, .noseProjection: return .profile
        case .noseWidth, .mouthWidth, .lipRatio: return .features
        case .skinTexture, .skinClarity, .skinEvenness: return .skin
        }
    }

    var info: MetricInfo { MetricCatalog.info(for: self) }
}

struct MetricResult: Codable, Hashable, Identifiable {
    var id: MetricID
    /// Valeur mesurée brute (unité selon le critère).
    var value: Double
    /// Note 0–100.
    var score: Double
}

enum FaceShape: String, Codable, CaseIterable {
    case oval, square, round, oblong, heart, rectangle

    var label: String {
        switch self {
        case .oval: return "Ovale"
        case .square: return "Carré"
        case .round: return "Rond"
        case .oblong: return "Allongé"
        case .heart: return "Cœur"
        case .rectangle: return "Rectangulaire"
        }
    }
}

struct ScanResult: Codable, Hashable, Identifiable {
    var id: UUID
    var date: Date
    var sex: FacetSex
    var overall: Double
    var potential: Double
    var metrics: [MetricResult]
    var faceShape: FaceShape
    var frontImageFile: String
    var sideImageFile: String?
    var notes: [String]
    /// nil pour les anciens scans (= scan 3D)
    var source: ScanSource?
}

enum ScanSource: String, Codable {
    case scan, photo

    var label: String { self == .scan ? "Scan 3D" : "Photo" }
    var icon: String { self == .scan ? "faceid" : "photo" }
}

extension ScanResult {
    func metric(_ id: MetricID) -> MetricResult? {
        metrics.first { $0.id == id }
    }

    func metrics(in category: MetricCategory) -> [MetricResult] {
        metrics.filter { $0.id.category == category }
    }

    func categoryScore(_ category: MetricCategory) -> Double? {
        let ms = metrics(in: category)
        guard !ms.isEmpty else { return nil }
        return ms.map(\.score).reduce(0, +) / Double(ms.count)
    }

    var tier: String {
        switch overall {
        case 88...: return "Exceptionnel"
        case 80..<88: return "Très au-dessus de la moyenne"
        case 70..<80: return "Au-dessus de la moyenne"
        case 60..<70: return "Dans la moyenne"
        case 50..<60: return "Légèrement sous la moyenne"
        default: return "Gros potentiel de progression"
        }
    }

    /// Meilleurs critères (≥ 80), du plus fort au moins fort.
    var strengths: [MetricResult] {
        let strong = metrics.filter { $0.score >= 80 }.sorted { $0.score > $1.score }
        if strong.isEmpty {
            return Array(metrics.sorted { $0.score > $1.score }.prefix(2))
        }
        return Array(strong.prefix(5))
    }

    /// Critères les plus faibles (< 68), du plus faible au moins faible.
    var weaknesses: [MetricResult] {
        let weak = metrics.filter { $0.score < 68 }.sorted { $0.score < $1.score }
        if weak.isEmpty {
            return Array(metrics.sorted { $0.score < $1.score }.prefix(2))
        }
        return Array(weak.prefix(5))
    }
}
