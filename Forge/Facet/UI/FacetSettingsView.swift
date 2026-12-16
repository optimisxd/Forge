import SwiftUI

struct FacetSettingsView: View {
    @Environment(FacetScanStore.self) private var store
    @AppStorage(Prefs.sex) private var sexRaw = "H"
    @State private var confirmDelete = false
    @AppStorage("facet.psl") private var pslEnabled = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Références", selection: $sexRaw) {
                        ForEach(FacetSex.allCases) { s in
                            Text(s.label).tag(s.forgeCode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(FacetTheme.card)
                } header: {
                    Text("Profil")
                } footer: {
                    Text("Change les zones idéales (mâchoire, yeux, proportions) utilisées pour les prochains scans.")
                }

                Section {
                    Toggle("Afficher l'échelle PSL", isOn: $pslEnabled)
                        .tint(FacetTheme.cyan)
                        .listRowBackground(FacetTheme.card)
                } header: {
                    Text("Affichage")
                } footer: {
                    Text("Tiers Sub 3 → True Adam calculés depuis la note /100.")
                }

                Section("Méthode") {
                    NavigationLink {
                        FacetMethodologyView()
                    } label: {
                        Label("Comment la note est calculée", systemImage: "function")
                    }
                    .listRowBackground(FacetTheme.card)
                    NavigationLink {
                        FacetScanTipsView()
                    } label: {
                        Label("Réussir un scan fiable", systemImage: "camera.metering.center.weighted")
                    }
                    .listRowBackground(FacetTheme.card)
                }

                Section("Données") {
                    HStack {
                        Text("Scans enregistrés")
                        Spacer()
                        Text("\(store.scans.count)").foregroundStyle(FacetTheme.textDim)
                    }
                    .listRowBackground(FacetTheme.card)
                    Button("Supprimer tous les scans", role: .destructive) {
                        confirmDelete = true
                    }
                    .listRowBackground(FacetTheme.card)
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                            .foregroundStyle(FacetTheme.textDim)
                    }
                    .listRowBackground(FacetTheme.card)
                } footer: {
                    Text("Tout est calculé sur l'iPhone. Aucune photo ne quitte l'appareil.")
                }
            }
            .scrollContentBackground(.hidden)
            .facetBackground()
            .navigationTitle("Réglages")
            .toolbar { ToolbarItem(placement: .topBarLeading) { FacetCloseButton() } }
            .confirmationDialog("Supprimer tous les scans ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Tout supprimer", role: .destructive) { store.deleteAll() }
            } message: {
                Text("Photos et résultats seront effacés définitivement.")
            }
        }
    }
}

struct FacetMethodologyView: View {
    var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    block("Capture",
                          "La caméra Face ID (TrueDepth) suit ton visage avec un maillage de 1 220 points 3D. Pendant 1,6 s, quand tu es bien de face avec une expression neutre, le maillage est moyenné et une photo est prise. Ensuite tu tournes la tête pour la vue de profil.")
                    block("Face : 76 points",
                          "Sur la photo de face, Vision (le framework d'Apple) place 76 repères : yeux, sourcils, nez, lèvres, contour du visage. L'inclinaison de la tête est corrigée, puis on calcule des rapports (donc indépendants de la distance) : tiers du visage, largeur/hauteur, inclinaison et écartement des yeux, largeur de la mâchoire, du nez, de la bouche, équilibre des lèvres, et la symétrie gauche/droite.")
                    block("Profil : maillage 3D",
                          "Le profil est mesuré sur la ligne médiane du maillage 3D, en millimètres réels : projection du menton par rapport à la racine du nez, ligne esthétique de Ricketts (nez–menton), projection du nez et pente de la ligne de mâchoire.")
                    block("Peau",
                          "Quatre zones (deux joues, front, menton) sont analysées : micro-relief (grain), variations de rougeur (boutons, irritations) et différences de luminosité (taches, brillance). Ce critère dépend beaucoup de la lumière.")
                    block("Note sur 100",
                          "Chaque critère a une zone idéale tirée des canons d'esthétique faciale (proportions néoclassiques, règle des cinquièmes, ligne E…), différente selon le sexe. Dans la zone : 92 à 100. En dehors, la note baisse progressivement. Les catégories sont pondérées (harmonie 22 %, peau 20 %, yeux 17 %, mâchoire 15 %, profil 14 %, traits 12 %).")
                    block("Potentiel",
                          "On simule la note si tu améliorais les critères qui bougent sans chirurgie : surtout la peau, la ligne de mâchoire (masse grasse, posture) et le regard (sommeil). Les critères osseux restent identiques.")
                    block("Limites",
                          "Ces zones idéales sont des moyennes statistiques, pas une vérité : elles varient selon les origines et les goûts, et l'attirance réelle dépend aussi du style, de l'expression, de la voix, de la confiance… La lumière, la distance et l'expression font varier la note de quelques points : pour suivre ta progression, scanne-toi toujours dans les mêmes conditions.")
                }
                .padding()
            }
            .facetBackground()
            .foregroundStyle(.white)
            .navigationTitle("Méthode")
            .navigationBarTitleDisplayMode(.inline)
    }

    private func block(_ title: String, _ text: String) -> some View {
        FacetCard(padding: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline).foregroundStyle(FacetTheme.cyan)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct FacetScanTipsView: View {
    private let tips: [(String, String)] = [
        ("sun.max", "Lumière de face et diffuse (face à une fenêtre en journée). Pas de lumière forte au-dessus de la tête."),
        ("ruler", "Téléphone à 30–40 cm, à hauteur des yeux, pas en contre-plongée."),
        ("face.smiling", "Expression neutre : bouche fermée, mâchoire détendue, pas de sourire."),
        ("eyeglasses", "Sans lunettes, cheveux dégagés du front et des oreilles."),
        ("arrow.left.and.right", "Pour le profil, tourne la tête lentement, sans bouger le téléphone."),
        ("calendar", "Pour comparer : même heure, même endroit, même lumière à chaque scan.")
    ]

    var body: some View {
        List {
            ForEach(tips, id: \.1) { tip in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: tip.0)
                        .font(.title3)
                        .foregroundStyle(FacetTheme.cyan)
                        .frame(width: 30)
                    Text(tip.1)
                        .font(.subheadline)
                }
                .padding(.vertical, 4)
                .listRowBackground(FacetTheme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .facetBackground()
        .navigationTitle("Scan fiable")
        .navigationBarTitleDisplayMode(.inline)
    }
}
