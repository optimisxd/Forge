import Foundation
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
                    notes: [String]) -> Result<ScanResult, FacetAnalysisFailure> {
        guard let front else {
            return .failure(FacetAnalysisFailure(message: "Aucune photo de face n'a été capturée."))
        }

        let landmarks: FaceLandmarks2D
        do {
            landmarks = try LandmarkAnalyzer.detect(in: front)
        } catch {
            return .failure(FacetAnalysisFailure(message: "Je n'ai pas réussi à lire les points de ton visage sur la photo. Réessaie face à une lumière, sans rien devant le visage."))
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
                                              notes: notes)
        return .success(result)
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
