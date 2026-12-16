import Foundation
import ARKit
import CoreImage
import Vision
import UIKit

/// Pilote le scan : face (photo + maillage 3D moyenné) puis profil (rotation de la tête).
final class FaceScanner: NSObject, ObservableObject, ARSessionDelegate {

    enum Step: Equatable {
        case front, side, analyzing, finished, failed(String)
    }

    struct Pose {
        var yaw: Float
        var pitch: Float
        var roll: Float
        var distance: Float
    }

    @Published var step: Step = .front
    @Published var instruction = "Place ton visage dans l'ovale"
    @Published var progress: Double = 0
    @Published var faceDetected = false
    @Published var result: ScanResult?

    let session = ARSession()
    var sex: FacetSex = .male

    static var isSupported: Bool { ARFaceTrackingConfiguration.isSupported }

    private let ciContext = CIContext()
    private var holdStart: Date?
    private var meshSum: [SIMD3<Float>] = []
    private var meshCount = 0
    private var frontMesh: [SIMD3<Float>] = []
    private var frontImage: CGImage?
    private var sideImage: CGImage?
    private var orientation: CGImagePropertyOrientation = .leftMirrored
    private var bestSideYaw: Float = 0
    private var notes: [String] = []
    private var lastSideCapture = Date.distantPast

    private let holdDuration: TimeInterval = 1.6
    private let targetSideYaw: Float = 55

    // MARK: Contrôle

    func start() {
        guard Self.isSupported else {
            step = .failed("Le scan 3D nécessite un iPhone avec Face ID.")
            return
        }
        holdStart = nil
        meshSum = []
        meshCount = 0
        frontMesh = []
        frontImage = nil
        sideImage = nil
        bestSideYaw = 0
        notes = []
        progress = 0
        result = nil
        step = .front
        instruction = "Place ton visage dans l'ovale"

        let config = ARFaceTrackingConfiguration()
        config.isLightEstimationEnabled = true
        config.maximumNumberOfTrackedFaces = 1
        session.delegate = self
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
    }

    func stop() {
        session.pause()
    }

    func skipProfile() {
        guard step == .side else { return }
        notes.append("Profil passé : seule la photo de face est enregistrée (les critères de profil viennent du maillage 3D).")
        finishCapture()
    }

    // MARK: ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard step == .front || step == .side else { return }

        guard let face = frame.anchors.compactMap({ $0 as? ARFaceAnchor }).first, face.isTracked else {
            faceDetected = false
            if step == .side {
                // Le suivi décroche souvent quand la tête est bien de profil : on valide si on est allé assez loin.
                if bestSideYaw >= 40 {
                    finishCapture()
                } else {
                    instruction = "Reviens un peu face caméra, puis tourne lentement"
                }
            } else {
                resetHold()
                instruction = "Place ton visage dans l'ovale"
            }
            return
        }

        faceDetected = true
        let pose = Self.pose(face: face, camera: frame.camera)

        switch step {
        case .front: handleFront(frame: frame, face: face, pose: pose)
        case .side: handleSide(frame: frame, pose: pose)
        default: break
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        step = .failed("La caméra Face ID n'a pas pu démarrer : \(error.localizedDescription)")
    }

    // MARK: Étape 1 : face

    private func handleFront(frame: ARFrame, face: ARFaceAnchor, pose: Pose) {
        let light = frame.lightEstimate?.ambientIntensity ?? 1000
        var issue: String?

        if pose.distance > 0.55 {
            issue = "Rapproche un peu le téléphone"
        } else if pose.distance < 0.22 {
            issue = "Éloigne un peu le téléphone"
        } else if abs(pose.yaw) > 5 {
            issue = "Tourne la tête pour être bien de face"
        } else if abs(pose.pitch) > 8 {
            issue = "Mets le téléphone à hauteur des yeux"
        } else if abs(pose.roll) > 5 {
            issue = "Redresse la tête"
        } else if !Self.isNeutral(face) {
            issue = "Expression neutre : bouche fermée, sans sourire"
        } else if light < 250 {
            issue = "Trop sombre : mets-toi face à une lumière"
        }

        if let issue {
            instruction = issue
            resetHold()
            return
        }

        if holdStart == nil { holdStart = Date() }
        accumulate(face.geometry.vertices)
        let elapsed = Date().timeIntervalSince(holdStart ?? Date())
        progress = min(1, elapsed / holdDuration)
        instruction = "Ne bouge plus…"

        if elapsed >= holdDuration {
            captureFront(frame: frame, light: light)
        }
    }

    private func captureFront(frame: ARFrame, light: CGFloat) {
        guard let image = uprightImage(from: frame.capturedImage, detectOrientation: true) else {
            instruction = "Visage non détecté sur la photo, on recommence"
            resetHold()
            return
        }
        frontImage = image
        let n = Float(max(meshCount, 1))
        frontMesh = meshSum.map { $0 / n }
        if light < 600 {
            notes.append("Éclairage moyen pendant le scan : la note de peau peut être un peu faussée.")
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        step = .side
        progress = 0
        holdStart = nil
        instruction = "Maintenant tourne lentement la tête sur le côté"
    }

    // MARK: Étape 2 : profil

    private func handleSide(frame: ARFrame, pose: Pose) {
        let yaw = abs(pose.yaw)
        progress = min(1, Double(yaw / targetSideYaw))

        // On garde l'image la plus tournée (au plus toutes les 0,15 s pour ne pas ralentir).
        if yaw > bestSideYaw + 3, yaw > 25, Date().timeIntervalSince(lastSideCapture) > 0.15 {
            if let img = uprightImage(from: frame.capturedImage, detectOrientation: false) {
                sideImage = img
                bestSideYaw = yaw
                lastSideCapture = Date()
            }
        }

        if yaw >= targetSideYaw {
            finishCapture()
        } else if yaw < 15 {
            instruction = "Tourne lentement la tête sur le côté"
        } else {
            instruction = "Continue… encore un peu"
        }
    }

    // MARK: Analyse

    private func finishCapture() {
        guard step == .side else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        step = .analyzing
        progress = 1
        instruction = "Analyse en cours…"
        session.pause()

        let front = frontImage
        let side = sideImage
        let mesh = frontMesh
        let sex = self.sex
        let notes = self.notes

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let outcome = FacetAnalyzer.run(front: front, side: side, mesh: mesh, sex: sex, notes: notes)
            DispatchQueue.main.async {
                guard let self else { return }
                switch outcome {
                case .success(let r):
                    self.result = r
                    self.step = .finished
                case .failure(let f):
                    self.step = .failed(f.message)
                }
            }
        }
    }

    // MARK: Utilitaires

    private func resetHold() {
        holdStart = nil
        progress = 0
        meshSum = []
        meshCount = 0
    }

    private func accumulate(_ vertices: [SIMD3<Float>]) {
        if meshSum.count != vertices.count {
            meshSum = vertices
            meshCount = 1
            return
        }
        for i in 0..<vertices.count {
            meshSum[i] += vertices[i]
        }
        meshCount += 1
    }

    static func isNeutral(_ face: ARFaceAnchor) -> Bool {
        let b = face.blendShapes
        func v(_ k: ARFaceAnchor.BlendShapeLocation) -> Float { b[k]?.floatValue ?? 0 }
        return v(.jawOpen) < 0.15
            && v(.mouthSmileLeft) < 0.3 && v(.mouthSmileRight) < 0.3
            && v(.eyeBlinkLeft) < 0.5 && v(.eyeBlinkRight) < 0.5
    }

    /// Orientation de la tête par rapport à la caméra, en degrés.
    static func pose(face: ARFaceAnchor, camera: ARCamera) -> Pose {
        let ft = face.transform
        let ct = camera.transform
        let facePos = SIMD3<Float>(ft.columns.3.x, ft.columns.3.y, ft.columns.3.z)
        let camPos = SIMD3<Float>(ct.columns.3.x, ct.columns.3.y, ct.columns.3.z)
        let forward = simd_normalize(SIMD3<Float>(ft.columns.2.x, ft.columns.2.y, ft.columns.2.z))
        let right = simd_normalize(SIMD3<Float>(ft.columns.0.x, ft.columns.0.y, ft.columns.0.z))

        let toCam = camPos - facePos
        let distance = simd_length(toCam)
        let toCamN = toCam / max(distance, 0.0001)

        // Lacet : angle entre la direction du visage et la direction de la caméra, à l'horizontale.
        let f2 = SIMD2<Float>(forward.x, forward.z)
        let c2 = SIMD2<Float>(toCamN.x, toCamN.z)
        let yaw = atan2(f2.x * c2.y - f2.y * c2.x, simd_dot(f2, c2))

        let pitch = asin(clamp(forward.y)) - asin(clamp(toCamN.y))
        let roll = asin(clamp(right.y))

        let k = 180 / Float.pi
        return Pose(yaw: yaw * k, pitch: pitch * k, roll: roll * k, distance: distance)
    }

    private static func clamp(_ v: Float) -> Float { min(1, max(-1, v)) }

    /// Convertit l'image caméra (paysage) en image droite. L'orientation est détectée sur la photo de face
    /// puis réutilisée pour le profil (Vision détecte mal les visages de profil).
    private func uprightImage(from buffer: CVPixelBuffer, detectOrientation: Bool) -> CGImage? {
        let base = CIImage(cvPixelBuffer: buffer)

        if !detectOrientation {
            let oriented = base.oriented(orientation)
            return ciContext.createCGImage(oriented, from: oriented.extent)
        }

        let candidates: [CGImagePropertyOrientation] = [.leftMirrored, .right, .rightMirrored, .left]
        var best: (image: CGImage, score: Double, orientation: CGImagePropertyOrientation)?

        for o in candidates {
            let oriented = base.oriented(o)
            guard let cg = ciContext.createCGImage(oriented, from: oriented.extent) else { continue }
            let request = VNDetectFaceRectanglesRequest()
            let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
            try? handler.perform([request])
            guard let face = request.results?.first else { continue }
            let roll = abs(face.roll?.doubleValue ?? 0)
            let score = Double(face.confidence) - roll
            if best == nil || score > best!.score {
                best = (cg, score, o)
            }
            if roll < 0.35 { break }   // visage droit trouvé
        }

        guard let best else { return nil }
        orientation = best.orientation
        return best.image
    }
}
