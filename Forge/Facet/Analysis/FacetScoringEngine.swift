import Foundation

struct MetricSpec {
    let lo: Double
    let hi: Double
    /// Distance hors de la zone idéale à laquelle la note tombe à ~46.
    let tol: Double
    /// Critère « plus c'est bas, mieux c'est » (asymétrie, défauts de peau).
    var lowerIsBetter: Bool = false

    var rangeText: String {
        lowerIsBetter ? "≤ \(fmt(hi))" : "\(fmt(lo)) – \(fmt(hi))"
    }

    private func fmt(_ v: Double) -> String { String(format: "%.2f", v) }
}

enum ScoringEngine {

    // MARK: Zones idéales

    static func spec(_ id: MetricID, sex: FacetSex) -> MetricSpec {
        let m = sex == .male
        switch id {
        case .symmetry:       return MetricSpec(lo: 0, hi: 0.03, tol: 0.035, lowerIsBetter: true)
        case .thirds:         return m ? MetricSpec(lo: 0.95, hi: 1.10, tol: 0.12) : MetricSpec(lo: 0.92, hi: 1.05, tol: 0.12)
        case .lowerThird:     return MetricSpec(lo: 1.8, hi: 2.3, tol: 0.35)
        case .fwhr:           return m ? MetricSpec(lo: 1.80, hi: 2.00, tol: 0.18) : MetricSpec(lo: 1.65, hi: 1.85, tol: 0.18)
        case .canthalTilt:    return m ? MetricSpec(lo: 3, hi: 8, tol: 4) : MetricSpec(lo: 4, hi: 10, tol: 4)
        case .eyeSpacing:     return MetricSpec(lo: 0.95, hi: 1.20, tol: 0.18)
        case .eyeShape:       return m ? MetricSpec(lo: 0.26, hi: 0.36, tol: 0.07) : MetricSpec(lo: 0.32, hi: 0.42, tol: 0.07)
        case .jawRatio:       return m ? MetricSpec(lo: 0.82, hi: 0.95, tol: 0.08) : MetricSpec(lo: 0.74, hi: 0.86, tol: 0.08)
        case .jawAngle:       return m ? MetricSpec(lo: 10, hi: 24, tol: 8) : MetricSpec(lo: 12, hi: 27, tol: 8)
        case .chinProjection: return m ? MetricSpec(lo: -6, hi: 2, tol: 5) : MetricSpec(lo: -8, hi: 0, tol: 5)
        case .eLine:          return MetricSpec(lo: -4, hi: 0, tol: 3)
        case .noseProjection: return MetricSpec(lo: 0.40, hi: 0.60, tol: 0.10)
        case .noseWidth:      return m ? MetricSpec(lo: 0.95, hi: 1.15, tol: 0.15) : MetricSpec(lo: 0.85, hi: 1.05, tol: 0.15)
        case .mouthWidth:     return MetricSpec(lo: 1.40, hi: 1.65, tol: 0.20)
        case .lipRatio:       return m ? MetricSpec(lo: 1.3, hi: 2.0, tol: 0.45) : MetricSpec(lo: 1.4, hi: 1.9, tol: 0.45)
        case .skinTexture:    return MetricSpec(lo: 0, hi: 0.022, tol: 0.025, lowerIsBetter: true)
        case .skinClarity:    return MetricSpec(lo: 0, hi: 0.012, tol: 0.012, lowerIsBetter: true)
        case .skinEvenness:   return MetricSpec(lo: 0, hi: 0.045, tol: 0.045, lowerIsBetter: true)
        }
    }

    // MARK: Notation d'un critère

    static func score(_ x: Double, _ s: MetricSpec) -> Double {
        guard x.isFinite else { return 50 }
        if s.lowerIsBetter {
            if x <= s.hi {
                return 100 - 8 * max(0, x) / max(s.hi, 1e-9)
            }
            return falloff(x - s.hi, tol: s.tol)
        }
        if x >= s.lo && x <= s.hi {
            let mid = (s.lo + s.hi) / 2
            let half = max((s.hi - s.lo) / 2, 1e-9)
            return 92 + 8 * (1 - abs(x - mid) / half)
        }
        let d = x < s.lo ? s.lo - x : x - s.hi
        return falloff(d, tol: s.tol)
    }

    private static func falloff(_ d: Double, tol: Double) -> Double {
        let v = 92 * exp(-pow(d / max(tol, 1e-9), 2) * log(2))
        return max(15, v)
    }

    /// Indique si une valeur est sous la zone idéale (true), au-dessus (false) ou dedans (nil).
    static func direction(_ x: Double, _ s: MetricSpec) -> Bool? {
        if x < s.lo && !s.lowerIsBetter { return true }
        if x > s.hi { return false }
        return nil
    }

    static func weaknessText(for m: MetricResult, sex: FacetSex) -> String {
        let info = m.id.info
        let s = spec(m.id, sex: sex)
        switch direction(m.value, s) {
        case .some(true): return info.tooLow.isEmpty ? info.tooHigh : info.tooLow
        case .some(false): return info.tooHigh.isEmpty ? info.tooLow : info.tooHigh
        case .none: return "Proche de l'idéal, mais c'est un de tes critères les moins forts : il y a encore un peu de marge."
        }
    }

    // MARK: Note globale

    static func overall(of metrics: [MetricResult]) -> Double {
        var total = 0.0
        var weights = 0.0
        for c in MetricCategory.allCases {
            let ms = metrics.filter { $0.id.category == c }
            guard !ms.isEmpty else { continue }
            let avg = ms.map(\.score).reduce(0, +) / Double(ms.count)
            total += avg * c.weight
            weights += c.weight
        }
        guard weights > 0 else { return 0 }
        return min(99, max(1, total / weights))
    }

    /// Note atteignable en appliquant les conseils (seuls les critères améliorables sans chirurgie bougent).
    static func potential(of metrics: [MetricResult]) -> Double {
        let improved = metrics.map { m -> MetricResult in
            var copy = m
            let gain = m.id.info.gain
            copy.score = max(m.score, min(96, m.score + gain))
            return copy
        }
        return max(overall(of: metrics), overall(of: improved))
    }

    // MARK: Construction du résultat

    static func makeResult(id: UUID,
                           front: FrontMeasurements,
                           profile: ProfileMeasurements?,
                           skin: SkinMeasurements?,
                           sex: FacetSex,
                           frontFile: String,
                           sideFile: String?,
                           notes: [String],
                           source: ScanSource = .scan) -> ScanResult {
        var raw: [MetricID: Double] = [
            .symmetry: front.asymmetry,
            .thirds: front.thirdsRatio,
            .fwhr: front.fwhr,
            .canthalTilt: front.canthalTilt,
            .eyeSpacing: front.eyeSpacing,
            .eyeShape: front.eyeShape,
            .noseWidth: front.noseWidth,
            .mouthWidth: front.mouthWidth
        ]
        if let v = front.lowerThirdRatio { raw[.lowerThird] = v }
        if let v = front.lipRatio { raw[.lipRatio] = v }
        if let v = front.jawRatio { raw[.jawRatio] = v }

        if let p = profile {
            if let v = p.chinProjection { raw[.chinProjection] = v }
            if let v = p.eLine { raw[.eLine] = v }
            if let v = p.noseProjection { raw[.noseProjection] = v }
            if let v = p.jawAngle { raw[.jawAngle] = v }
        }
        if let s = skin {
            raw[.skinTexture] = s.texture
            raw[.skinClarity] = s.clarity
            raw[.skinEvenness] = s.evenness
        }

        let metrics: [MetricResult] = MetricID.allCases.compactMap { id in
            guard let v = raw[id], v.isFinite else { return nil }
            return MetricResult(id: id, value: v, score: score(v, spec(id, sex: sex)))
        }

        var allNotes = notes
        if source == .photo {
            allNotes.append("Analyse depuis une photo (2D) : le profil et la ligne de mâchoire demandent le scan 3D Face ID, ils ne sont pas notés. La note n'est donc pas directement comparable à celle d'un scan.")
        } else if profile == nil {
            allNotes.append("Le maillage 3D n'a pas pu être analysé : les critères de profil sont absents de ce scan.")
        }
        if skin == nil {
            allNotes.append("La peau n'a pas pu être analysée sur cette photo.")
        }

        return ScanResult(id: id,
                          date: Date(),
                          sex: sex,
                          overall: overall(of: metrics),
                          potential: potential(of: metrics),
                          metrics: metrics,
                          faceShape: faceShape(front, sex: sex),
                          frontImageFile: frontFile,
                          sideImageFile: sideFile,
                          notes: allNotes,
                          source: source)
    }

    // MARK: Forme du visage

    static func faceShape(_ f: FrontMeasurements, sex: FacetSex) -> FaceShape {
        let jaw = f.jawRatio ?? 0.85
        let wideJaw = sex == .male ? 0.90 : 0.84
        let narrowJaw = sex == .male ? 0.82 : 0.76
        let length = f.lengthRatio
        let taper = f.chinTaper ?? 0.7

        if length > 1.08 {
            return jaw >= wideJaw ? .rectangle : .oblong
        }
        if jaw >= wideJaw && length < 1.0 { return .square }
        if jaw < narrowJaw && taper < 0.62 { return .heart }
        if length < 0.88 { return .round }
        return .oval
    }
}
