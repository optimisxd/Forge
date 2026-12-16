import SwiftUI
import PhotosUI
import UIKit

/// Analyse à partir de photos de la photothèque (sans scan Face ID).
struct FacetPhotoImportView: View {
    let sex: FacetSex
    var onComplete: (ScanResult) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var frontItem: PhotosPickerItem?
    @State private var sideItem: PhotosPickerItem?
    @State private var frontImage: UIImage?
    @State private var sideImage: UIImage?
    @State private var analyzing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(spacing: 12) {
                        slot(title: "De face", subtitle: "obligatoire", image: frontImage, selection: $frontItem)
                        slot(title: "De profil", subtitle: "optionnel", image: sideImage, selection: $sideItem)
                    }

                    FacetCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Pour une note fiable", systemImage: "lightbulb")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(FacetTheme.cyan)
                            tip("Bien de face, regard vers l'objectif, tête droite")
                            tip("Expression neutre, bouche fermée")
                            tip("Lumière de face, sans filtre ni retouche")
                            tip("Visage assez grand sur la photo (pas une photo de groupe)")
                            tip("Pas de grand-angle de près (selfie collé au visage) : ça déforme le nez et la mâchoire")
                        }
                    }

                    FacetCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Photo = analyse 2D", systemImage: "info.circle")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(FacetTheme.textDim)
                            Text("Symétrie, proportions, yeux, largeur de mâchoire, nez, bouche, lèvres et peau sont notés. Le profil (menton, ligne E, nez) et la ligne de mâchoire demandent le scan 3D Face ID. La photo de profil sert d'illustration dans le résultat.")
                                .font(.footnote)
                                .foregroundStyle(FacetTheme.textDim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button {
                        analyze()
                    } label: {
                        HStack(spacing: 10) {
                            if analyzing {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                            }
                            Text(analyzing ? "Analyse en cours…" : "Analyser")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(FacetTheme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.white)
                    }
                    .disabled(frontImage == nil || analyzing)
                    .opacity(frontImage == nil ? 0.5 : 1)
                }
                .padding()
            }
            .facetBackground()
            .foregroundStyle(.white)
            .navigationTitle("Importer des photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annuler") { dismiss() }
                        .disabled(analyzing)
                }
            }
            .onChange(of: frontItem) { _, item in load(item) { frontImage = $0 } }
            .onChange(of: sideItem) { _, item in load(item) { sideImage = $0 } }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(analyzing)
    }

    // MARK: Sous-vues

    private func slot(title: String, subtitle: String, image: UIImage?, selection: Binding<PhotosPickerItem?>) -> some View {
        PhotosPicker(selection: selection, matching: .images) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(FacetTheme.card)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(minWidth: 0, maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.white, FacetTheme.violet)
                                .padding(8)
                        }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: title == "De face" ? "person.crop.square" : "person.crop.square.filled.and.at.rectangle")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(FacetTheme.accent)
                        Text(title).font(.headline)
                        Text(subtitle).font(.caption).foregroundStyle(FacetTheme.textDim)
                    }
                }
            }
            .frame(height: 220)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(image == nil ? FacetTheme.cardStroke : Color.clear, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            )
        }
        .buttonStyle(.plain)
        .disabled(analyzing)
    }

    private func tip(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(FacetTheme.accent).frame(width: 5, height: 5).padding(.top, 7)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Chargement et analyse

    private func load(_ item: PhotosPickerItem?, assign: @escaping (UIImage?) -> Void) {
        errorMessage = nil
        guard let item else { assign(nil); return }
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let image = data.flatMap { UIImage(data: $0) }
            await MainActor.run {
                if image == nil { errorMessage = "Impossible d'ouvrir cette photo." }
                assign(image)
            }
        }
    }

    private func analyze() {
        guard let frontImage else { return }
        analyzing = true
        errorMessage = nil
        let side = sideImage
        let sex = self.sex
        DispatchQueue.global(qos: .userInitiated).async {
            let front = FacetAnalyzer.normalizedPhoto(frontImage)
            let sideCG = side.flatMap { FacetAnalyzer.normalizedPhoto($0) }
            let outcome = FacetAnalyzer.run(front: front, side: sideCG, mesh: [], sex: sex, notes: [], source: .photo)
            DispatchQueue.main.async {
                analyzing = false
                switch outcome {
                case .success(let result):
                    onComplete(result)
                case .failure(let f):
                    errorMessage = f.message
                }
            }
        }
    }
}
