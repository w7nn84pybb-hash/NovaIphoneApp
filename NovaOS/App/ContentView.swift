import SwiftUI
import SwiftData

struct ContentView: View {
    @StateObject private var state = NovaAppState()
    @StateObject private var theme = AppTheme()

    @State private var cockpitRefreshToken = UUID()
    @State private var launch = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if state.isTiltLocked {
                ZenStationView()
                    .environmentObject(theme)
                    .environmentObject(state)

            } else if state.security.isLocked {
                LockScreenView()
                    .environmentObject(theme)
                    .environmentObject(state)

            } else if launch {
                LaunchScreenView(isActive: $launch)
                    .environmentObject(theme)

            } else {
                if state.needsCockpit {
                    CockpitGateView()
                        .environmentObject(theme)
                        .environmentObject(state)
                        .id(cockpitRefreshToken)
                } else {
                    TabView {
                        DashboardView()
                            .tabItem { Label("Home", systemImage: "house.fill") }

                        TradesView()
                            .tabItem { Label("Trades", systemImage: "list.bullet.rectangle") }

                        BlueprintView()
                            .tabItem { Label("Blueprint", systemImage: "compass.drawing") }

                        PerformanceView()
                            .tabItem { Label("Performance", systemImage: "chart.bar.fill") }

                        AuditTabView()
                            .tabItem { Label("Audit", systemImage: "checklist") }
                    }
                    .accentColor(.novaGreen)
                    .environmentObject(theme)
                    .environmentObject(state)
                    .id(cockpitRefreshToken)
                }
            }
        }
        .environmentObject(theme)
        .environmentObject(state)
        .preferredColorScheme(theme.darkMode ? .dark : .light)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                state.checkDomeReset()
                cockpitRefreshToken = UUID()
            }
        }
    }
}
