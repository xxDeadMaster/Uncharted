import SwiftUI

@main
struct UnchartedApp: App {
    @Environment(\.scenePhase) private var phase

    init() {
        SettingKey.registerDefaults()
        _ = FogStore.shared
        _ = Tracker.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .tint(Theme.teal)
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background {
                FogStore.shared.save()
                GameStore.shared.save()
                TripStore.shared.save()
            }
            if newPhase == .active {
                Tracker.shared.start()
                PlaceBook.shared.enqueueMissing()
            }
        }
    }
}

struct RootView: View {
    @AppStorage(SettingKey.onboarded) private var onboarded = false
    @State private var tab = 0

    var body: some View {
        if !onboarded {
            OnboardingView { onboarded = true }
        } else {
            TabView(selection: $tab) {
                MapScreen()
                    .tabItem { Label("Map", systemImage: "map") }
                    .tag(0)
                TripsScreen()
                    .tabItem { Label("Trips", systemImage: "point.topleft.down.to.point.bottomright.curvepath") }
                    .tag(1)
                BadgesScreen()
                    .tabItem { Label("Badges", systemImage: "medal") }
                    .tag(2)
                ExploredScreen()
                    .tabItem { Label("Explored", systemImage: "globe.americas") }
                    .tag(3)
            }
            .onAppear {
                let bar = UITabBarAppearance()
                bar.configureWithOpaqueBackground()
                bar.backgroundColor = UIColor(Theme.ground)
                UITabBar.appearance().standardAppearance = bar
                UITabBar.appearance().scrollEdgeAppearance = bar
            }
        }
    }
}
