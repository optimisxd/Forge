import SwiftUI

struct FacetOnboardingView: View {
    @AppStorage("facet.onboarded") private var onboarded = false
    @AppStorage(Prefs.sex) private var sexRaw = "H"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "faceid")
                        .font(.system(size: 54, weight: .light))
                        .foregroundStyle(FacetTheme.accent)
                    Text("Facet")
                        .font(.system(size: 44, weight: .heavy, design: .rounded))
                    Text("Scanne ton visage en 3D, obtiens une note sur 100, tes points forts, tes défauts et un plan concret pour progresser.")
                        .foregroundStyle(FacetTheme.textDim)
                }
                .padding(.top, 40)

                VStack(alignment: .leading, spacing: 16) {
                    step("1", "Scan de face", "La caméra Face ID capture 1 220 points 3D et une photo, expression neutre.")
                    step("2", "Scan de profil", "Tu tournes la tête sur le côté, comme pour configurer Face ID.")
                    step("3", "18 critères", "Symétrie, proportions, yeux, mâchoire, profil, peau. Tout est calculé sur ton iPhone, rien n'est envoyé.")
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Les références idéales dépendent du sexe")
                        .font(.headline)
                    Picker("Profil", selection: $sexRaw) {
                        ForEach(FacetSex.allCases) { s in
                            Text(s.label).tag(s.forgeCode)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("Modifiable plus tard dans les réglages.")
                        .font(.footnote)
                        .foregroundStyle(FacetTheme.textDim)
                }

                Button {
                    onboarded = true
                } label: {
                    Text("C'est parti")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(FacetTheme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.white)
                }
                .padding(.top, 10)
            }
            .padding(24)
        }
        .facetBackground()
        .foregroundStyle(.white)
    }

    private func step(_ n: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(n)
                .font(.headline)
                .frame(width: 34, height: 34)
                .background(FacetTheme.accent, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(FacetTheme.textDim)
            }
        }
    }
}
