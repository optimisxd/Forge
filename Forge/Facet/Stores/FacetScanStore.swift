import Foundation
import Observation

@Observable
final class FacetScanStore {
    static let shared = FacetScanStore()

    private(set) var scans: [ScanResult] = []

    private let fileURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("scans.json")

    init() {
        load()
    }

    /// Du plus récent au plus ancien.
    var sorted: [ScanResult] { scans.sorted { $0.date > $1.date } }

    /// Du plus ancien au plus récent (pour les courbes).
    var chronological: [ScanResult] { scans.sorted { $0.date < $1.date } }

    var latest: ScanResult? { sorted.first }

    func previous(before scan: ScanResult) -> ScanResult? {
        chronological.last { $0.date < scan.date }
    }

    var best: ScanResult? { scans.max { $0.overall < $1.overall } }

    func add(_ scan: ScanResult) {
        scans.append(scan)
        save()
    }

    func delete(_ scan: ScanResult) {
        FacetImageFiles.delete(scan.frontImageFile)
        FacetImageFiles.delete(scan.sideImageFile)
        scans.removeAll { $0.id == scan.id }
        save()
    }

    func deleteAll() {
        for s in scans {
            FacetImageFiles.delete(s.frontImageFile)
            FacetImageFiles.delete(s.sideImageFile)
        }
        scans = []
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([ScanResult].self, from: data) else { return }
        scans = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(scans) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
