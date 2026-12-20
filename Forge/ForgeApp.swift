import SwiftUI
import SwiftData
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Prefs.registerDefaults()
        UNUserNotificationCenter.current().delegate = NotificationManager.shared
        return true
    }
}

@main
struct ForgeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    let container: ModelContainer

    init() {
        Prefs.registerDefaults()
        let schema = Schema([Exercise.self, BodyEntry.self, WorkoutTemplate.self, TemplateItem.self, WorkoutSession.self, SessionExercise.self, SetEntry.self, ProgressPhoto.self])
        do {
            container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)])
        } catch {
            fatalError("Impossible d'ouvrir la base de données : \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(AppRouter.shared)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .onAppear {
                    Seed.seedIfNeeded(container.mainContext)
                    WidgetSync.update(context: container.mainContext)
                    LiveWorkout.shared.cleanup(context: container.mainContext)
                    NotificationManager.shared.requestAuthorization { _ in
                        NotificationManager.shared.rescheduleAll(context: container.mainContext)
                    }
                }
                .onOpenURL { url in
                    // Tap sur l'activité en direct / Dynamic Island → séance en cours
                    if url.host == "workout" { AppRouter.shared.showWorkout = true }
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                NotificationManager.shared.rescheduleAll(context: container.mainContext)
                WidgetSync.update(context: container.mainContext)
            } else if scenePhase == .background {
                WidgetSync.update(context: container.mainContext)
            }
        }
    }
}
