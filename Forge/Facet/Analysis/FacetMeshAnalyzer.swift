import Foundation
import simd

struct ProfileMeasurements {
    var chinProjection: Double?   // mm (positif = menton en avant de la verticale de nasion)
    var eLine: Double?            // mm (positif = lèvre devant la ligne nez–menton)
    var noseProjection: Double?   // ratio
    var jawAngle: Double?         // degrés
}

/// Analyse du profil à partir du maillage 3D Face ID (1220 points, en mètres).
/// Repère ARKit du visage : x vers la gauche du visage, y vers le haut, z vers l'avant (vers la caméra).
enum MeshAnalyzer {

    static func analyze(_ vertices: [SIMD3<Float>]) -> ProfileMeasurements? {
        guard vertices.count > 500 else { return nil }
        let v = vertices.map { SIMD3<Double>(Double($0.x), Double($0.y), Double($0.z)) }

        let halfWidth = v.map { abs($0.x) }.max() ?? 0
        guard halfWidth > 0.03 else { return nil }

        // Points sur la ligne médiane (profil).
        let band = halfWidth * 0.05
        let mid = v.filter { abs($0.x) < band }
        guard mid.count > 15 else { return nil }

        // Bout du nez : point le plus en avant.
        guard let tip = mid.max(by: { $0.z < $1.z }),
              let menton = mid.min(by: { $0.y < $1.y }) else { return nil }

        // Pogonion : point le plus avancé du menton.
        let chinZone = mid.filter { $0.y < menton.y + 0.03 }
        guard let pog = chinZone.max(by: { $0.z < $1.z }) else { return nil }

        // Sous-nasal : creux juste sous le nez.
        let underNose = mid.filter { $0.y < tip.y - 0.006 && $0.y > tip.y - 0.035 && $0.y > pog.y }
        guard let sn = underNose.min(by: { $0.z < $1.z }) else { return nil }

        // Nasion : creux entre le front et le nez.
        let aboveNose = mid.filter { $0.y > tip.y + 0.015 && $0.y < tip.y + 0.07 }
        let nasion = aboveNose.min(by: { $0.z < $1.z })

        // Lèvres : la bouche est à environ 1/3 entre le sous-nasal et le menton.
        let stomionY = sn.y - (sn.y - menton.y) / 3
        let lowerLip = mid.filter { $0.y < stomionY && $0.y > stomionY - 0.016 }.max(by: { $0.z < $1.z })

        var result = ProfileMeasurements()

        // Ligne E (Ricketts) dans le plan y–z.
        if let lip = lowerLip {
            let a = SIMD2<Double>(tip.y, tip.z)
            let b = SIMD2<Double>(pog.y, pog.z)
            let p = SIMD2<Double>(lip.y, lip.z)
            let d = b - a
            let len = simd_length(d)
            if len > 0.01 {
                var n = SIMD2<Double>(-d.y, d.x) / len      // normale
                if n.y < 0 { n = -n }                       // orientée vers l'avant (+z)
                result.eLine = simd_dot(p - a, n) * 1000
            }
        }

        if let nasion {
            result.chinProjection = (pog.z - nasion.z) * 1000
            let noseLength = simd_distance(SIMD2<Double>(nasion.y, nasion.z), SIMD2<Double>(tip.y, tip.z))
            if noseLength > 0.02 {
                result.noseProjection = (tip.z - sn.z) / noseLength
            }
        }

        // Ligne de mâchoire : du menton vers le bas de la mâchoire sur les côtés.
        let lateral = v.filter { abs($0.x) > halfWidth * 0.6 && abs($0.x) < halfWidth * 0.8 && $0.y < sn.y }
        let leftSide = lateral.filter { $0.x > 0 }.min(by: { $0.y < $1.y })
        let rightSide = lateral.filter { $0.x < 0 }.min(by: { $0.y < $1.y })
        let sides = [leftSide, rightSide].compactMap { $0 }
        if !sides.isEmpty {
            let gy = sides.map(\.y).reduce(0, +) / Double(sides.count)
            let gz = sides.map(\.z).reduce(0, +) / Double(sides.count)
            let run = menton.z - gz
            if run > 0.005 {
                result.jawAngle = atan2(gy - menton.y, run) * 180 / .pi
            }
        }

        if result.eLine == nil && result.chinProjection == nil && result.jawAngle == nil {
            return nil
        }
        return result
    }
}
