import Foundation
import Vision
import CoreGraphics
import UIKit

struct FacetAnalysisFailure: Error {
    let message: String
}

/// Pipeline complet : photo de face + maillage 3D + photo de profil → ScanResult.
enum FacetAnalyzer {

    static func run(front: CGImage?,
                    side: CGImage?,
                    mesh: [SIMD3<Float>],
                    sex: FacetSex,
                    notes: [String],
                    source: ScanSource = .scan) -> Result<ScanResult, FacetAnalysisFailure> {
        guard let front else {
            return .failure(FacetAnalysisFailure(message: "Aucune photo de face n'a été capturée."))
        }

        let landmarks: FaceLandmarks2D
        do {
            landmarks = try LandmarkAnalyzer.detect(in: front)
        } catch {
            return .failure(FacetAnalysisFailure(message: "Je n'ai pas réussi à lire les points de ton visage sur la photo. Réessaie face à une lumière, sans rien devant le visage."))
        }

        var notes = notes
        if source == .photo {
            switch checkPhotoPose(front) {
            case .failure(let f): return .failure(f)
            case .success(let extra): notes += extra
            }
            if landmarks.faceBox.width < 260 {
                notes.append("Visage petit sur la photo : la note de peau est moins fiable. Utilise une photo plus rapprochée.")
            }
            notes.append("Les filtres, le maquillage et la retouche faussent surtout la note de peau.")
        }

        let frontM = LandmarkAnalyzer.measure(landmarks)
        let profileM = MeshAnalyzer.analyze(mesh)
        let skinM = SkinAnalyzer.analyze(image: front, landmarks: landmarks)

        let id = UUID()
        let portrait = cropAroundFace(front, box: landmarks.faceBox) ?? front
        let frontFile = FacetImageFiles.save(portrait, name: "\(id.uuidString)-front.jpg") ?? ""
        let sideFile = side.flatMap { FacetImageFiles.save(squareCrop($0), name: "\(id.uuidString)-side.jpg") }

        let result = ScoringEngine.makeResult(id: id,
                                              front: frontM,
                                              profile: profileM,
                                              skin: skinM,
                                              sex: sex,
                                              frontFile: frontFile,
                                              sideFile: sideFile,
                                              notes: notes,
                                              source: source)
        return .success(result)
    }

    /// Vérifie qu'une photo importée est bien de face (rotation de la tête).
    static func checkPhotoPose(_ image: CGImage) -> Result<[String], FacetAnalysisFailure> {
        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        try? handler.perform([request])
        let faces = request.results ?? []
        guard let face = faces.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else {
            return .failure(FacetAnalysisFailure(message: "Aucun visage trouvé sur la photo."))
        }
        var notes: [String] = []
        if faces.count > 1 {
            notes.append("Plusieurs visages sur la photo : c'est le plus grand qui a été analysé.")
        }
        let yaw = abs(face.yaw?.doubleValue ?? 0) * 180 / .pi
        let roll = abs(face.roll?.doubleValue ?? 0) * 180 / .pi
        if yaw > 22 {
            return .failure(FacetAnalysisFailure(message: "La tête est trop tournée sur cette photo (environ \(Int(yaw))°). Choisis une photo bien de face, regard vers l'objectif."))
        }
        if yaw > 8 {
            notes.append("Tête légèrement tournée (≈ \(Int(yaw))°) : la symétrie et les largeurs sont un peu faussées.")
        }
        if roll > 25 {
            notes.append("Tête très penchée sur la photo : les mesures sont corrigées, mais moins précises.")
        }
        return .success(notes)
    }

    /// Remet une photo importée à l'endroit (EXIF) et limite sa taille.
    static func normalizedPhoto(_ image: UIImage, maxSide: CGFloat = 2200) -> CGImage? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, maxSide / longest)
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.cgImage
    }

    /// Recadrage carré autour du visage (repère Vision → repère image).
    static func cropAroundFace(_ image: CGImage, box: CGRect) -> CGImage? {
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let side = min(max(box.width, box.height) * 1.9, min(W, H))
        let cx = box.midX
        let cy = H - box.midY
        var x = cx - side / 2
        var y = cy - side / 2 - side * 0.04
        x = min(max(0, x), W - side)
        y = min(max(0, y), H - side)
        return image.cropping(to: CGRect(x: x, y: y, width: side, height: side).integral)
    }

    static func squareCrop(_ image: CGImage) -> CGImage {
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let side = min(W, H)
        let rect = CGRect(x: (W - side) / 2, y: (H - side) / 2, width: side, height: side).integral
        return image.cropping(to: rect) ?? image
    }
}

enum FacetImageFiles {
    static var directory: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("scans", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func save(_ image: CGImage, name: String) -> String? {
        guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.85) else { return nil }
        do {
            try data.write(to: directory.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        return UIImage(contentsOfFile: directory.appendingPathComponent(name).path)
    }

    static func delete(_ name: String?) {
        guard let name, !name.isEmpty else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
    }
}
