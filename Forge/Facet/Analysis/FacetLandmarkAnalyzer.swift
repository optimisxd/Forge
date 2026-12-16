import Foundation
import CoreGraphics
import Vision
import simd

typealias V2 = SIMD2<Double>

/// Points du visage en pixels, repère Vision (origine en bas à gauche, y vers le haut).
struct FaceLandmarks2D {
    var eyeA: [V2]          // œil situé à gauche de l'image
    var eyeB: [V2]          // œil situé à droite de l'image
    var browA: [V2]
    var browB: [V2]
    var nose: [V2]
    var outerLips: [V2]
    var innerLips: [V2]
    var contour: [V2]
    var median: [V2]
    var pupilA: V2
    var pupilB: V2
    var imageSize: CGSize
    var faceBox: CGRect     // en pixels, repère Vision
}

struct FrontMeasurements {
    var landmarks: FaceLandmarks2D
    var asymmetry: Double
    var thirdsRatio: Double
    var lowerThirdRatio: Double?
    var fwhr: Double
    var canthalTilt: Double
    var eyeSpacing: Double
    var eyeShape: Double
    var noseWidth: Double
    var mouthWidth: Double
    var lipRatio: Double?
    var jawRatio: Double?
    var lengthRatio: Double
    var chinTaper: Double?
    var ipd: Double
}

enum LandmarkAnalyzer {

    enum Failure: Error { case noFace, missingLandmarks }

    // MARK: Détection

    static func detect(in image: CGImage) throws -> FaceLandmarks2D {
        let request = VNDetectFaceLandmarksRequest()
        request.revision = VNDetectFaceLandmarksRequestRevision3
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        try handler.perform([request])

        let faces = request.results ?? []
        guard let face = faces.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else {
            throw Failure.noFace
        }
        guard let lm = face.landmarks else { throw Failure.missingLandmarks }

        let size = CGSize(width: image.width, height: image.height)
        func pts(_ region: VNFaceLandmarkRegion2D?) -> [V2] {
            guard let region else { return [] }
            return region.pointsInImage(imageSize: size).map { V2(Double($0.x), Double($0.y)) }
        }

        let e1 = pts(lm.leftEye), e2 = pts(lm.rightEye)
        let b1 = pts(lm.leftEyebrow), b2 = pts(lm.rightEyebrow)
        let nose = pts(lm.nose)
        let outer = pts(lm.outerLips)
        let contour = pts(lm.faceContour)

        guard e1.count >= 4, e2.count >= 4, b1.count >= 3, b2.count >= 3,
              nose.count >= 4, outer.count >= 6, contour.count >= 7 else {
            throw Failure.missingLandmarks
        }

        // Range les yeux / sourcils de gauche à droite de l'image.
        let eyes = [e1, e2].sorted { mean($0).x < mean($1).x }
        let brows = [b1, b2].sorted { mean($0).x < mean($1).x }

        var pA = mean(eyes[0])
        var pB = mean(eyes[1])
        let pupils = [pts(lm.leftPupil).first, pts(lm.rightPupil).first].compactMap { $0 }.sorted { $0.x < $1.x }
        if pupils.count == 2 {
            pA = pupils[0]
            pB = pupils[1]
        }

        let box = face.boundingBox
        let faceBox = CGRect(x: box.minX * size.width, y: box.minY * size.height,
                             width: box.width * size.width, height: box.height * size.height)

        return FaceLandmarks2D(eyeA: eyes[0], eyeB: eyes[1],
                               browA: brows[0], browB: brows[1],
                               nose: nose, outerLips: outer, innerLips: pts(lm.innerLips),
                               contour: contour, median: pts(lm.medianLine),
                               pupilA: pA, pupilB: pB,
                               imageSize: size, faceBox: faceBox)
    }

    // MARK: Mesures

    static func measure(_ L: FaceLandmarks2D) -> FrontMeasurements {
        // 1. Correction du roulis : on remet la ligne des pupilles à l'horizontale.
        let angle = atan2(L.pupilB.y - L.pupilA.y, L.pupilB.x - L.pupilA.x)
        let c = (L.pupilA + L.pupilB) / 2
        let ca = cos(-angle), sa = sin(-angle)
        func r(_ p: V2) -> V2 {
            let d = p - c
            return V2(c.x + d.x * ca - d.y * sa, c.y + d.x * sa + d.y * ca)
        }
        func rr(_ ps: [V2]) -> [V2] { ps.map(r) }

        let eyeA = rr(L.eyeA), eyeB = rr(L.eyeB)
        let browA = rr(L.browA), browB = rr(L.browB)
        let nose = rr(L.nose)
        let outer = rr(L.outerLips)
        let inner = rr(L.innerLips)
        let contour = rr(L.contour)
        let median = rr(L.median)
        let pA = r(L.pupilA), pB = r(L.pupilB)

        let ipd = max(simd_distance(pA, pB), 1)

        // 2. Yeux
        let aInner = maxX(eyeA), aOuter = minX(eyeA)
        let bInner = minX(eyeB), bOuter = maxX(eyeB)
        let tiltA = deg(atan2(aOuter.y - aInner.y, aInner.x - aOuter.x))
        let tiltB = deg(atan2(bOuter.y - bInner.y, bOuter.x - bInner.x))
        let widthA = max(aInner.x - aOuter.x, 1), widthB = max(bOuter.x - bInner.x, 1)
        let heightA = spanY(eyeA), heightB = spanY(eyeB)
        let eyeWidth = (widthA + widthB) / 2
        let intercanthal = max(bInner.x - aInner.x, 1)

        // 3. Ligne médiane
        var midCandidates = [(aInner.x + bInner.x) / 2, (pA.x + pB.x) / 2]
        if median.count >= 3 { midCandidates.append(mean(median).x) }
        let midX = midCandidates.reduce(0, +) / Double(midCandidates.count)

        // 4. Repères verticaux (y vers le haut)
        let browY = mean(browA + browB).y
        let subnasaleY = minY(nose).y
        let noseWidthPx = max(maxX(nose).x - minX(nose).x, 1)

        let mouthWidthPx = max(maxX(outer).x - minX(outer).x, 1)
        let mouthCX = mean(outer).x
        let outerCentral = outer.filter { abs($0.x - mouthCX) < mouthWidthPx * 0.18 }
        let outerTop = (outerCentral.isEmpty ? outer : outerCentral).map(\.y).max() ?? subnasaleY
        let outerBottom = (outerCentral.isEmpty ? outer : outerCentral).map(\.y).min() ?? subnasaleY

        var stomionY = (outerTop + outerBottom) / 2
        var lipRatio: Double? = nil
        if inner.count >= 4 {
            let innerCX = mean(inner).x
            let innerCentral = inner.filter { abs($0.x - innerCX) < mouthWidthPx * 0.18 }
            let ic = innerCentral.isEmpty ? inner : innerCentral
            let innerTop = ic.map(\.y).max() ?? stomionY
            let innerBottom = ic.map(\.y).min() ?? stomionY
            stomionY = (innerTop + innerBottom) / 2
            let upper = outerTop - innerTop
            let lower = innerBottom - outerBottom
            if upper > 0.5, lower > 0.5 { lipRatio = lower / upper }
        }

        let chin = minY(contour)
        let chinY = chin.y
        let faceWidth = max(maxX(contour).x - minX(contour).x, 1)

        // 5. Proportions
        let middleThird = max(browY - subnasaleY, 1)
        let lowerThird = max(subnasaleY - chinY, 1)
        let thirdsRatio = lowerThird / middleThird

        let upperLipH = subnasaleY - stomionY
        let chinH = stomionY - chinY
        let lowerThirdRatio: Double? = (upperLipH > 1 && chinH > 1) ? chinH / upperLipH : nil

        let fwhr = faceWidth / max(browY - outerTop, 1)

        let jawWidth = widthAt(stomionY, contour: contour, splitX: chin.x)
        let jawRatio = jawWidth.map { $0 / faceWidth }
        let taperWidth = widthAt(chinY + 0.3 * (stomionY - chinY), contour: contour, splitX: chin.x)
        var chinTaper: Double? = nil
        if let t = taperWidth, let j = jawWidth, j > 1 { chinTaper = t / j }

        let lengthRatio = (browY - chinY) / faceWidth

        // 6. Symétrie : différences gauche/droite normalisées par l'écart pupillaire
        var diffs: [Double] = []
        diffs.append(abs((midX - pA.x) - (pB.x - midX)))
        diffs.append(abs(widthA - widthB))
        diffs.append(abs(heightA - heightB))
        let bA = mean(browA), bB = mean(browB)
        diffs.append(abs((bA.y - mean(eyeA).y) - (bB.y - mean(eyeB).y)))
        diffs.append(abs((midX - bA.x) - (bB.x - midX)))
        let mL = minX(outer), mR = maxX(outer)
        diffs.append(abs((midX - mL.x) - (mR.x - midX)))
        diffs.append(abs(mL.y - mR.y))
        diffs.append(abs((midX - minX(nose).x) - (maxX(nose).x - midX)))
        for level in [subnasaleY, stomionY, (stomionY + chinY) / 2] {
            if let hw = halfWidths(at: level, contour: contour, splitX: chin.x, midX: midX) {
                diffs.append(abs(hw.0 - hw.1))
            }
        }
        diffs.append(abs(chin.x - midX))
        let asymmetry = diffs.reduce(0, +) / Double(diffs.count) / ipd

        return FrontMeasurements(
            landmarks: L,
            asymmetry: asymmetry,
            thirdsRatio: thirdsRatio,
            lowerThirdRatio: lowerThirdRatio,
            fwhr: fwhr,
            canthalTilt: (tiltA + tiltB) / 2,
            eyeSpacing: intercanthal / eyeWidth,
            eyeShape: ((heightA / widthA) + (heightB / widthB)) / 2,
            noseWidth: noseWidthPx / intercanthal,
            mouthWidth: mouthWidthPx / noseWidthPx,
            lipRatio: lipRatio,
            jawRatio: jawRatio,
            lengthRatio: lengthRatio,
            chinTaper: chinTaper,
            ipd: ipd)
    }

    // MARK: Contour

    /// Largeur du contour du visage à une hauteur donnée.
    static func widthAt(_ y: Double, contour: [V2], splitX: Double) -> Double? {
        let left = contour.filter { $0.x < splitX }.sorted { $0.y < $1.y }
        let right = contour.filter { $0.x >= splitX }.sorted { $0.y < $1.y }
        guard let lx = interpX(left, y), let rx = interpX(right, y) else { return nil }
        return rx - lx
    }

    static func halfWidths(at y: Double, contour: [V2], splitX: Double, midX: Double) -> (Double, Double)? {
        let left = contour.filter { $0.x < splitX }.sorted { $0.y < $1.y }
        let right = contour.filter { $0.x >= splitX }.sorted { $0.y < $1.y }
        guard let lx = interpX(left, y), let rx = interpX(right, y) else { return nil }
        return (midX - lx, rx - midX)
    }

    static func interpX(_ pts: [V2], _ y: Double) -> Double? {
        guard pts.count >= 2 else { return nil }
        for i in 0..<(pts.count - 1) {
            let p = pts[i], q = pts[i + 1]
            if p.y <= y && y <= q.y {
                let t = q.y == p.y ? 0 : (y - p.y) / (q.y - p.y)
                return p.x + t * (q.x - p.x)
            }
        }
        return nil
    }

    // MARK: Utilitaires

    static func mean(_ ps: [V2]) -> V2 {
        guard !ps.isEmpty else { return .zero }
        return ps.reduce(V2.zero, +) / Double(ps.count)
    }
    static func minX(_ ps: [V2]) -> V2 { ps.min { $0.x < $1.x } ?? .zero }
    static func maxX(_ ps: [V2]) -> V2 { ps.max { $0.x < $1.x } ?? .zero }
    static func minY(_ ps: [V2]) -> V2 { ps.min { $0.y < $1.y } ?? .zero }
    static func spanY(_ ps: [V2]) -> Double {
        (ps.map(\.y).max() ?? 0) - (ps.map(\.y).min() ?? 0)
    }
    static func deg(_ rad: Double) -> Double { rad * 180 / .pi }
}
