import SwiftUI
import ARKit
import SceneKit

struct FacetScanView: View {
    let sex: FacetSex
    var onComplete: (ScanResult) -> Void

    @StateObject private var scanner = FaceScanner()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if FaceScanner.isSupported {
                ARFaceView(scanner: scanner)
                    .ignoresSafeArea()
            }

            // Assombrit tout sauf l'ovale
            ZStack {
                Color.black.opacity(0.6)
                Ellipse()
                    .frame(width: 270, height: 360)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
            .ignoresSafeArea()
            .allowsHitTesting(false)

            Ellipse()
                .stroke(Color.white.opacity(0.15), lineWidth: 4)
                .frame(width: 270, height: 360)
            Ellipse()
                .trim(from: 0, to: scanner.progress)
                .stroke(FacetTheme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 270, height: 360)
                .animation(.easeOut(duration: 0.15), value: scanner.progress)

            VStack {
                topBar
                Spacer()
                bottomPanel
            }
            .padding()

            if scanner.step == .analyzing {
                analyzingOverlay
            }
            if case .failed(let message) = scanner.step {
                failureOverlay(message)
            }
        }
        .statusBarHidden()
        .onAppear {
            scanner.sex = sex
            scanner.start()
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            scanner.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: scanner.step) { _, newStep in
            if newStep == .finished, let r = scanner.result {
                onComplete(r)
            }
        }
    }

    // MARK: Sous-vues

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .foregroundStyle(.white)

            Spacer()

            HStack(spacing: 8) {
                stepPill("1  Face", active: scanner.step == .front, done: scanner.step != .front)
                stepPill("2  Profil", active: scanner.step == .side, done: scanner.step == .analyzing || scanner.step == .finished)
            }

            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
    }

    private func stepPill(_ text: String, active: Bool, done: Bool) -> some View {
        HStack(spacing: 4) {
            if done && !active { Image(systemName: "checkmark").font(.caption2.bold()) }
            Text(text).font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(active ? AnyShapeStyle(FacetTheme.accent) : AnyShapeStyle(.ultraThinMaterial), in: Capsule())
        .foregroundStyle(.white)
    }

    private var bottomPanel: some View {
        VStack(spacing: 14) {
            Text(scanner.instruction)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .animation(.default, value: scanner.instruction)

            if scanner.step == .side {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.left.and.right")
                    Text("Tourne la tête comme pour l'enregistrement de Face ID, jusqu'à voir l'arc se remplir.")
                        .font(.footnote)
                }
                .foregroundStyle(FacetTheme.textDim)
                .multilineTextAlignment(.center)

                Button("Passer le profil") { scanner.skipProfile() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(FacetTheme.textDim)
            } else if scanner.step == .front {
                Text("Bonne lumière de face, cheveux dégagés du front, sans lunettes.")
                    .font(.footnote)
                    .foregroundStyle(FacetTheme.textDim)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var analyzingOverlay: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            VStack(spacing: 18) {
                ProgressView()
                    .controlSize(.large)
                    .tint(FacetTheme.cyan)
                Text("Analyse de 18 critères…")
                    .font(.headline)
                Text("Proportions, symétrie, profil 3D, peau")
                    .font(.footnote)
                    .foregroundStyle(FacetTheme.textDim)
            }
            .foregroundStyle(.white)
        }
        .transition(.opacity)
    }

    private func failureOverlay(_ message: String) -> some View {
        ZStack {
            Color.black.opacity(0.9).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                Text(message)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                HStack(spacing: 12) {
                    Button("Fermer") { dismiss() }
                        .buttonStyle(.bordered)
                    if FaceScanner.isSupported {
                        Button("Réessayer") { scanner.start() }
                            .buttonStyle(.borderedProminent)
                            .tint(FacetTheme.violet)
                    }
                }
            }
            .padding(30)
        }
    }
}

// MARK: - Vue AR avec maillage du visage

struct ARFaceView: UIViewRepresentable {
    let scanner: FaceScanner

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.session = scanner.session
        view.delegate = context.coordinator
        view.automaticallyUpdatesLighting = true
        view.rendersContinuously = true
        view.scene = SCNScene()
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    final class Coordinator: NSObject, ARSCNViewDelegate {
        func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
            guard anchor is ARFaceAnchor,
                  let device = renderer.device,
                  let geometry = ARSCNFaceGeometry(device: device) else { return nil }
            if let material = geometry.firstMaterial {
                material.fillMode = .lines
                material.lightingModel = .constant
                material.diffuse.contents = UIColor(red: 0.35, green: 0.85, blue: 1.0, alpha: 0.5)
            }
            return SCNNode(geometry: geometry)
        }

        func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
            guard let face = anchor as? ARFaceAnchor,
                  let geometry = node.geometry as? ARSCNFaceGeometry else { return }
            geometry.update(from: face.geometry)
        }
    }
}
