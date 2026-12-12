import SwiftUI
import SwiftData
import PhotosUI
import UIKit

enum PhotoPose: String, CaseIterable, Identifiable {
    case front = "Face"
    case side = "Profil"
    case back = "Dos"
    case flex = "Contracté"
    var id: String { rawValue }
}

struct PhotosView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ProgressPhoto.date, order: .reverse) private var photos: [ProgressPhoto]
    @Query(sort: \BodyEntry.date, order: .reverse) private var entries: [BodyEntry]
    @State private var pose: PhotoPose = .front
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var selected: ProgressPhoto?

    private var posePhotos: [ProgressPhoto] { photos.filter { $0.pose == pose.rawValue } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Picker("Pose", selection: $pose) {
                    ForEach(PhotoPose.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                let list = posePhotos
                if list.count >= 2, let newest = list.first, let oldest = list.last {
                    Card {
                        SectionTitle(title: "Avant / après", icon: "slider.horizontal.below.rectangle",
                                     trailing: "\(Fmt.shortDate(oldest.date)) → \(Fmt.shortDate(newest.date))")
                        CompareSlider(before: oldest, after: newest)
                            .frame(height: 420)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        if let w1 = oldest.weight, let w2 = newest.weight {
                            HStack {
                                Text("\(Fmt.kg(w1)) → \(Fmt.kg(w2))").font(.subheadline.bold())
                                DeltaLabel(value: w2 - w1, unit: "kg")
                                Spacer()
                                let days = Calendar.current.dateComponents([.day], from: oldest.date, to: newest.date).day ?? 0
                                Text("\(days) jours").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                PhotosPicker(selection: $pickerItems, maxSelectionCount: 4, matching: .images) {
                    Label(importing ? "Import…" : "Ajouter des photos (\(pose.rawValue))", systemImage: "plus.viewfinder")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(importing)

                if list.isEmpty {
                    ContentUnavailableView("Pas encore de photo", systemImage: "camera",
                                           description: Text("Prends-toi en photo toutes les 2–4 semaines, même lumière, même pose, même heure. Rien ne motive autant qu'un avant / après."))
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(list) { p in
                        Button { selected = p } label: {
                            ZStack(alignment: .bottomLeading) {
                                PhotoThumb(photo: p)
                                    .frame(height: 160)
                                    .frame(maxWidth: .infinity)
                                    .clipped()
                                Text(Fmt.shortDate(p.date))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .padding(6)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                context.delete(p)
                                try? context.save()
                            } label: { Label("Supprimer", systemImage: "trash") }
                        }
                    }
                }
                Text("Les photos restent uniquement sur ton iPhone, dans Forge.").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Photos")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickerItems) { importItems() }
        .sheet(item: $selected) { p in PhotoDetailView(photo: p) }
    }

    private func importItems() {
        let items = pickerItems
        guard !items.isEmpty else { return }
        importing = true
        let currentPose = pose.rawValue
        let weight = entries.first { $0.weight != nil }?.weight
        Task { @MainActor in
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self), let jpeg = ImageTools.compressed(data) {
                    context.insert(ProgressPhoto(date: .now, imageData: jpeg, pose: currentPose, weight: weight))
                }
            }
            try? context.save()
            pickerItems = []
            importing = false
        }
    }
}

enum ImageTools {
    static func compressed(_ data: Data, maxSide: CGFloat = 1600) -> Data? {
        guard let img = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let out = renderer.image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        return out.jpegData(compressionQuality: 0.82)
    }
}

struct PhotoThumb: View {
    let photo: ProgressPhoto
    var body: some View {
        if let d = photo.imageData, let img = UIImage(data: d) {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            Theme.card2.overlay(Image(systemName: "photo").foregroundStyle(.secondary))
        }
    }
}

struct CompareSlider: View {
    let before: ProgressPhoto
    let after: ProgressPhoto
    @State private var split: CGFloat = 0.5

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                PhotoThumb(photo: after)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                PhotoThumb(photo: before)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: geo.size.width * split)
                    }
                Rectangle().fill(.white).frame(width: 2).offset(x: geo.size.width * split - 1)
                Circle().fill(.white).frame(width: 34, height: 34)
                    .overlay(Image(systemName: "arrow.left.and.right").font(.caption.bold()).foregroundStyle(.black))
                    .offset(x: geo.size.width * split - 17)
                VStack {
                    HStack {
                        Pill(text: "Avant", color: .black.opacity(0.6), textColor: .white)
                        Spacer()
                        Pill(text: "Après", color: .black.opacity(0.6), textColor: .white)
                    }
                    Spacer()
                }
                .padding(10)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                split = min(1, max(0, v.location.x / geo.size.width))
            })
        }
    }
}

struct PhotoDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var photo: ProgressPhoto

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                PhotoThumb(photo: photo)
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 480)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                Form {
                    DatePicker("Date", selection: $photo.date)
                    Picker("Pose", selection: $photo.pose) {
                        ForEach(PhotoPose.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    TextField("Note", text: $photo.note)
                }
                .scrollContentBackground(.hidden)
            }
            .padding()
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(Fmt.date(photo.date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}
