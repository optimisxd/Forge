import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == true }) private var active: [WorkoutSession]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var allSessions: [WorkoutSession]

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = UIColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 0.92)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            DashboardView()
                .tabItem { Label("Accueil", systemImage: "house.fill") }
                .tag(AppTab.home)
            PlanView()
                .tabItem { Label("Programme", systemImage: "calendar") }
                .tag(AppTab.plan)
            ProgressTabView()
                .tabItem { Label("Progression", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.progress)
            BodyView()
                .tabItem { Label("Corps", systemImage: "figure.arms.open") }
                .tag(AppTab.body)
            ReportView()
                .tabItem { Label("Bilan", systemImage: "list.bullet.clipboard") }
                .tag(AppTab.report)
        }
        .fullScreenCover(isPresented: Binding(
            get: { router.showWorkout && active.first != nil },
            set: { router.showWorkout = $0 }
        )) {
            if let session = active.first {
                ActiveWorkoutView(session: session)
            }
        }
        .sheet(isPresented: Binding(
            get: { router.finishedSessionID != nil },
            set: { if !$0 { router.finishedSessionID = nil } }
        )) {
            if let id = router.finishedSessionID, let s = allSessions.first(where: { $0.uuid == id }) {
                WorkoutSummaryView(session: s, history: allSessions)
            }
        }
    }
}

/// Bandeau "séance en cours" réutilisable
struct ActiveSessionBanner: View {
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == true }) private var active: [WorkoutSession]
    @Environment(AppRouter.self) private var router

    var body: some View {
        if let s = active.first {
            Button {
                router.showWorkout = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill")
                        .font(.headline)
                        .frame(width: 38, height: 38)
                        .background(.black.opacity(0.15), in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Séance en cours").font(.caption).opacity(0.75)
                        Text(s.name).font(.headline)
                    }
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(Fmt.clock(Date.now.timeIntervalSince(s.startDate))).monospacedDigit().font(.title3.bold())
                    }
                }
                .foregroundStyle(.black)
                .padding(14)
                .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}

/// Fond de page commun
struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
    }
}

extension View {
    func screenBackground() -> some View { modifier(ScreenBackground()) }
}
