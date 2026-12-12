import SwiftUI
import SwiftData
import UserNotifications

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @AppStorage(Prefs.name) private var name = ""
    @AppStorage(Prefs.heightCm) private var heightCm = 0.0
    @AppStorage(Prefs.birthYear) private var birthYear = 0
    @AppStorage(Prefs.sex) private var sex = "H"
    @AppStorage(Prefs.goalWeight) private var goalWeight = 0.0
    @AppStorage(Prefs.defaultRest) private var defaultRest = 90

    @AppStorage(Prefs.notifTraining) private var notifTraining = true
    @AppStorage(Prefs.notifTrainingTime) private var notifTrainingTime = 17 * 60
    @AppStorage(Prefs.notifReport) private var notifReport = true
    @AppStorage(Prefs.notifReportDay) private var notifReportDay = 1
    @AppStorage(Prefs.notifReportTime) private var notifReportTime = 19 * 60
    @AppStorage(Prefs.notifWeigh) private var notifWeigh = true
    @AppStorage(Prefs.notifWeighDay) private var notifWeighDay = 2
    @AppStorage(Prefs.notifWeighTime) private var notifWeighTime = 8 * 60
    @AppStorage(Prefs.notifInactivity) private var notifInactivity = true
    @AppStorage(Prefs.notifInactivityDays) private var notifInactivityDays = 3
    @AppStorage(Prefs.notifRest) private var notifRest = true

    @State private var authStatus: UNAuthorizationStatus = .notDetermined
    @State private var exportURL: URL?
    @State private var message: String?
    @State private var confirmWipe = false
    @State private var editHeight = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Profil") {
                    TextField("Prénom", text: $name)
                    Button { editHeight = true } label: {
                        HStack {
                            Text("Taille").foregroundStyle(.primary)
                            Spacer()
                            Text(heightCm > 0 ? "\(Fmt.num(heightCm)) cm" : "À renseigner").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    HStack {
                        Text("Année de naissance")
                        Spacer()
                        TextField("AAAA", value: $birthYear, format: .number.grouping(.never)).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 80)
                    }
                    Picker("Sexe", selection: $sex) {
                        Text("Homme").tag("H")
                        Text("Femme").tag("F")
                    }
                    HStack {
                        Text("Poids objectif")
                        Spacer()
                        TextField("kg", value: $goalWeight, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                        Text("kg").foregroundStyle(.secondary)
                    }
                }

                Section("Entraînement") {
                    Stepper(value: $defaultRest, in: 15...600, step: 15) {
                        HStack { Text("Repos par défaut"); Spacer(); Text(Fmt.clock(TimeInterval(defaultRest))).monospacedDigit().foregroundStyle(.secondary) }
                    }
                }

                Section {
                    if authStatus == .denied {
                        Label("Notifications refusées — active-les dans Réglages iOS > Forge.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange).font(.subheadline)
                        Button("Ouvrir les Réglages iOS") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                    } else if authStatus == .notDetermined {
                        Button("Autoriser les notifications") {
                            NotificationManager.shared.requestAuthorization { _ in refreshAuth() }
                        }
                    }
                    Toggle("Rappel les jours de séance", isOn: $notifTraining)
                    if notifTraining {
                        DatePicker("Heure", selection: $notifTrainingTime.asTime, displayedComponents: .hourAndMinute)
                    }
                    Toggle("Bilan hebdomadaire", isOn: $notifReport)
                    if notifReport {
                        dayPicker("Jour du bilan", selection: $notifReportDay)
                        DatePicker("Heure", selection: $notifReportTime.asTime, displayedComponents: .hourAndMinute)
                    }
                    Toggle("Rappel de pesée", isOn: $notifWeigh)
                    if notifWeigh {
                        dayPicker("Jour de pesée", selection: $notifWeighDay)
                        DatePicker("Heure", selection: $notifWeighTime.asTime, displayedComponents: .hourAndMinute)
                    }
                    Toggle("Relance si inactif", isOn: $notifInactivity)
                    if notifInactivity {
                        Stepper("Après \(notifInactivityDays) jours sans séance", value: $notifInactivityDays, in: 1...14)
                    }
                    Toggle("Fin du temps de repos", isOn: $notifRest)
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Les rappels de séance suivent les jours assignés dans Programme > Semaine.")
                }

                Section("Données") {
                    Button("Préparer l'export CSV") {
                        exportURL = Exporter.makeCSV(context: context)
                    }
                    if let url = exportURL {
                        ShareLink("Partager les séances (CSV)", item: url)
                        ShareLink("Partager les mesures (CSV)", item: Exporter.bodyURL)
                    }
                    Button("Réinstaller le Protocole 2") {
                        Seed.installProtocol2(context)
                        NotificationManager.shared.rescheduleAll(context: context)
                        message = "Routines du Protocole 2 ajoutées."
                    }
                    Button("Restaurer les exercices par défaut") {
                        let n = Seed.restoreMissing(context)
                        message = n == 0 ? "Tous les exercices par défaut sont déjà là." : "\(n) exercice(s) ajouté(s)."
                    }
                    Button("Tout effacer", role: .destructive) { confirmWipe = true }
                }

                Section {
                    HStack { Text("Version"); Spacer(); Text(appVersion).foregroundStyle(.secondary) }
                } footer: {
                    Text("Tes données restent sur ton iPhone. Le re-signement de l'app (AltStore) ne les efface pas.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .onAppear(perform: refreshAuth)
            .sheet(isPresented: $editHeight) { HeightEditSheet() }
            .onDisappear {
                NotificationManager.shared.rescheduleAll(context: context)
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK") { message = nil }
            }
            .confirmationDialog("Effacer toutes les données ?", isPresented: $confirmWipe, titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) { wipe() }
            } message: {
                Text("Séances, routines, mesures et exercices perso seront supprimés définitivement.")
            }
        }
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    private func dayPicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(Stats.weekOrder, id: \.self) { Text(Stats.dayName($0)).tag($0) }
        }
    }

    private func refreshAuth() {
        Task {
            let s = await UNUserNotificationCenter.current().notificationSettings()
            authStatus = s.authorizationStatus
        }
    }

    private func wipe() {
        do {
            try context.delete(model: SetEntry.self)
            try context.delete(model: SessionExercise.self)
            try context.delete(model: WorkoutSession.self)
            try context.delete(model: TemplateItem.self)
            try context.delete(model: WorkoutTemplate.self)
            try context.delete(model: BodyEntry.self)
            try context.delete(model: Exercise.self)
            try context.save()
            UserDefaults.standard.set(false, forKey: Seed.v2Key)
            Seed.seedIfNeeded(context)
            message = "Données effacées. Les exercices et routines par défaut ont été recréés."
        } catch {
            message = "Erreur : \(error.localizedDescription)"
        }
    }
}
