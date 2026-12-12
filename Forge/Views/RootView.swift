import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Query(filter: #Predicate<WorkoutSession> { $0.isActive == true }) private var active: [WorkoutSession]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var allSessions: [WorkoutSession]

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            DashboardView()
                .tabItem { Label("Accueil", systemImage: "house.fill") }
                .tag(AppTab.home)
            SessionsView()
                .tabItem { Label("Séances", systemImage: "dumbbell.fill") }
                .tag(AppTab.sessions)
            PlanView()
                .tabItem { Label("Programme", systemImage: "calendar") }
                .tag(AppTab.plan)
            BodyView()
                .tabItem { Label("Corps", systemImage: "figure.arms.open") }
                .tag(AppTab.body)
            ReportView()
                .tabItem { Label("Bilan", systemImage: "chart.bar.xaxis") }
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
                HStack {
                    Image(systemName: "play.circle.fill").font(.title2)
                    VStack(alignment: .leading) {
                        Text("Séance en cours").font(.caption).opacity(0.8)
                        Text(s.name).font(.headline)
                    }
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(Fmt.clock(Date.now.timeIntervalSince(s.startDate))).monospacedDigit().font(.headline)
                    }
                }
                .foregroundStyle(.black)
                .padding(14)
                .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}
