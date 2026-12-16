import SwiftUI
import UIKit

/// Module Facet (analyse du visage), ouvert en plein écran depuis l'onglet Corps de Forge.
struct FacetRootView: View {
    @AppStorage("facet.onboarded") private var onboarded = false
    @State private var scans = FacetScanStore.shared
    @State private var routine = FacetRoutineStore.shared

    var body: some View {
        TabView {
            FacetHomeView()
                .tabItem { Label("Scan", systemImage: "faceid") }
            FacetHistoryView()
                .tabItem { Label("Progrès", systemImage: "chart.line.uptrend.xyaxis") }
            FacetRoutineView()
                .tabItem { Label("Routine", systemImage: "checklist") }
            FacetSettingsView()
                .tabItem { Label("Réglages", systemImage: "gearshape") }
        }
        .tint(FacetTheme.cyan)
        .environment(scans)
        .environment(routine)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            FacetOnboardingView()
        }
    }
}

/// Bouton pour revenir à Forge.
struct FacetCloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.1), in: Circle())
        }
        .accessibilityLabel("Revenir à Forge")
    }
}

/// Carte d'accès à Facet affichée dans l'onglet Corps de Forge.
struct FacetEntryCard: View {
    @State private var store = FacetScanStore.shared
    @State private var open = false

    var body: some View {
        Button {
            open = true
        } label: {
            HStack(spacing: 14) {
                if let last = store.latest {
                    FacetScoreRing(score: last.overall, size: 64, lineWidth: 7, animated: false)
                } else {
                    Image(systemName: "faceid")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(FacetTheme.accent)
                        .frame(width: 64, height: 64)
                        .background(Color.white.opacity(0.05), in: Circle())
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Analyse du visage")
                        .font(.headline)
                        .foregroundStyle(.white)
                    if let last = store.latest {
                        Text("\(last.tier) · potentiel \(Int(last.potential.rounded()))")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1)
                    } else {
                        Text("Scan 3D Face ID, note sur 100, conseils")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(red: 0.09, green: 0.09, blue: 0.105))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(LinearGradient(colors: [FacetTheme.violet.opacity(0.6), FacetTheme.cyan.opacity(0.4)],
                                           startPoint: .leading, endPoint: .trailing), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $open) {
            FacetRootView()
        }
    }
}
