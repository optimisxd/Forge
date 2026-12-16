import Foundation
import CoreGraphics

struct SkinMeasurements {
    var texture: Double    // micro-relief relatif (bas = lisse)
    var clarity: Double    // variabilité des rougeurs (bas = net)
    var evenness: Double   // irrégularité de luminosité (bas = uniforme)
}

/// Analyse de la peau sur des zones des joues, du front et du menton.
enum SkinAnalyzer {

    private static let patchSize = 64

    static func analyze(image: CGImage, landmarks L: FaceLandmarks2D) -> SkinMeasurements? {
        let ipd = simd_distance_v2(L.pupilA, L.pupilB)
        guard ipd > 30 else { return nil }

        let browY = LandmarkAnalyzer.mean(L.browA + L.browB).y
        let chin = LandmarkAnalyzer.minY(L.contour)
        let midX = (L.pupilA.x + L.pupilB.x) / 2

        // Zones en repère Vision : (centre, largeur, hauteur)
        let zones: [(V2, Double, Double)] = [
            (V2(L.pupilA.x, L.pupilA.y - 0.55 * ipd), 0.30 * ipd, 0.28 * ipd),   // joue
            (V2(L.pupilB.x, L.pupilB.y - 0.55 * ipd), 0.30 * ipd, 0.28 * ipd),   // joue
            (V2(midX, browY + 0.28 * ipd), 0.60 * ipd, 0.20 * ipd),              // front
            (V2(chin.x, chin.y + 0.20 * ipd), 0.30 * ipd, 0.15 * ipd)            // menton
        ]

        let H = Double(image.height), W = Double(image.width)
        var textures: [Double] = []
        var rednesses: [Double] = []
        var evens: [Double] = []
        var lumas: [Double] = []

        for (center, w, h) in zones {
            // Conversion repère Vision (bas-gauche) → CGImage (haut-gauche)
            var rect = CGRect(x: center.x - w / 2, y: H - (center.y + h / 2), width: w, height: h)
            rect = rect.intersection(CGRect(x: 0, y: 0, width: W, height: H))
            guard rect.width >= 16, rect.height >= 12,
                  let stats = patchStats(image, rect: rect.integral) else { continue }
            textures.append(stats.texture)
            rednesses.append(stats.redness)
            evens.append(stats.evenness)
            lumas.append(stats.meanLuma)
        }

        guard textures.count >= 2 else { return nil }

        // Différence de luminosité entre zones (taches, brillance, cernes…)
        let lumaMean = lumas.reduce(0, +) / Double(lumas.count)
        let lumaStd = sqrt(lumas.map { pow($0 - lumaMean, 2) }.reduce(0, +) / Double(lumas.count))
        let crossZone = lumaMean > 1 ? lumaStd / lumaMean : 0

        return SkinMeasurements(
            texture: avg(textures),
            clarity: avg(rednesses),
            evenness: avg(evens) * 0.6 + crossZone * 0.4)
    }

    private struct PatchStats {
        var texture: Double
        var redness: Double
        var evenness: Double
        var meanLuma: Double
    }

    private static func patchStats(_ image: CGImage, rect: CGRect) -> PatchStats? {
        guard let crop = image.cropping(to: rect) else { return nil }
        let n = patchSize
        var data = [UInt8](repeating: 0, count: n * n * 4)
        let ok: Bool = data.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n,
                                      bitsPerComponent: 8, bytesPerRow: n * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(crop, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard ok else { return nil }

        var luma = [Double](repeating: 0, count: n * n)
        var red = [Double](repeating: 0, count: n * n)
        for i in 0..<(n * n) {
            let r = Double(data[i * 4]), g = Double(data[i * 4 + 1]), b = Double(data[i * 4 + 2])
            luma[i] = 0.299 * r + 0.587 * g + 0.114 * b
            red[i] = (r - g) / (r + g + b + 1)
        }

        let meanL = luma.reduce(0, +) / Double(luma.count)
        guard meanL > 25, meanL < 245 else { return nil }   // zone trop sombre ou cramée

        // Grain : résidu haute fréquence (pixel − moyenne locale 3×3)
        let small = boxBlur(luma, n: n, radius: 1)
        var residual = [Double](repeating: 0, count: n * n)
        for i in 0..<(n * n) { residual[i] = luma[i] - small[i] }
        let texture = std(residual) / meanL

        // Uniformité : variations basse fréquence
        let large = boxBlur(luma, n: n, radius: 6)
        let evenness = std(large) / meanL

        // Rougeurs : écart-type de la rougeur lissée légèrement
        let redSmooth = boxBlur(red, n: n, radius: 1)
        let redness = std(redSmooth)

        return PatchStats(texture: texture, redness: redness, evenness: evenness, meanLuma: meanL)
    }

    private static func boxBlur(_ src: [Double], n: Int, radius: Int) -> [Double] {
        var out = [Double](repeating: 0, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                var sum = 0.0
                var count = 0.0
                let y0 = max(0, y - radius), y1 = min(n - 1, y + radius)
                let x0 = max(0, x - radius), x1 = min(n - 1, x + radius)
                for yy in y0...y1 {
                    for xx in x0...x1 {
                        sum += src[yy * n + xx]
                        count += 1
                    }
                }
                out[y * n + x] = sum / count
            }
        }
        return out
    }

    private static func std(_ a: [Double]) -> Double {
        guard !a.isEmpty else { return 0 }
        let m = a.reduce(0, +) / Double(a.count)
        return sqrt(a.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(a.count))
    }

    private static func avg(_ a: [Double]) -> Double {
        a.isEmpty ? 0 : a.reduce(0, +) / Double(a.count)
    }

    private static func simd_distance_v2(_ a: V2, _ b: V2) -> Double {
        let d = a - b
        return (d.x * d.x + d.y * d.y).squareRoot()
    }
}
