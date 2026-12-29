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
                .preferredColorScheme(.light)
                .tint(Theme.accent)
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background {
                FogStore.shared.save()
                GameStore.shared.save()
                TripStore.shared.save()
                Explorer.shared.save()
                Recap.schedule()
                SharedData.publish(force: true)
            }
            if newPhase == .active {
                AppExpiry.scheduleReminders()
                Tracker.shared.start()
                Tracker.shared.checkTripTimeout()
                PlaceBook.shared.enqueueMissing()
                Explorer.shared.applyFreezes()
                DayNight.shared.update()
                QuestBook.shared.check(force: true)
                Recap.schedule()
                LiveTrip.shared.sync(force: true)
                SharedData.publish(force: true)
            }
        }
    }
}

struct RootView: View {
    @AppStorage(SettingKey.onboarded) private var onboarded = false
    @ObservedObject private var explorer = Explorer.shared
    @State private var tab = 0

    private let tabs: [(symbol: String, label: String)] = [
        ("map", "Map"), ("point.topleft.down.to.point.bottomright.curvepath", "Trips"),
        ("binoculars", "Found"), ("bag", "Shop"), ("person.crop.circle", "Profile")
    ]

    var body: some View {
        if !onboarded {
            OnboardingView { withAnimation(.easeInOut(duration: 0.5)) { onboarded = true } }
        } else {
            tabsView
                .fullScreenCover(isPresented: Binding(get: { !explorer.state.picked }, set: { _ in })) {
                    ExplorerPickCover { }
                }
        }
    }

    @ViewBuilder private var tabsView: some View {
        if #available(iOS 26.0, *) {
            // Apple's Liquid Glass tab bar: floats over the paper, shrinks while you scroll, live status above it.
            TabView(selection: $tab) {
                Tab("Map", systemImage: "map", value: 0) { MapScreen() }
                Tab("Trips", systemImage: "point.topleft.down.to.point.bottomright.curvepath", value: 1) { TripsScreen() }
                Tab("Found", systemImage: "binoculars", value: 2) { FoundScreen() }
                Tab("Shop", systemImage: "bag", value: 3) { ShopScreen() }
                Tab("Profile", systemImage: "person.crop.circle", value: 4) { ProfileScreen() }
            }
            .tint(Theme.accent)
            .tabBarMinimizeBehavior(.onScrollDown)
            .tabViewBottomAccessory {
                AccessoryStrip { tab = 0 }
            }
            .sensoryFeedback(.selection, trigger: tab)
        } else {
            ZStack(alignment: .bottom) {
                AmbientBackground()
                // Every screen stays alive so the map doesn't reload when you switch tabs.
                ZStack {
                    MapScreen().opacity(tab == 0 ? 1 : 0).allowsHitTesting(tab == 0).accessibilityHidden(tab != 0)
                    TripsScreen().opacity(tab == 1 ? 1 : 0).allowsHitTesting(tab == 1).accessibilityHidden(tab != 1)
                    FoundScreen().opacity(tab == 2 ? 1 : 0).allowsHitTesting(tab == 2).accessibilityHidden(tab != 2)
                    ShopScreen().opacity(tab == 3 ? 1 : 0).allowsHitTesting(tab == 3).accessibilityHidden(tab != 3)
                    ProfileScreen().opacity(tab == 4 ? 1 : 0).allowsHitTesting(tab == 4).accessibilityHidden(tab != 4)
                }
                .animation(.easeInOut(duration: 0.2), value: tab)
                FloatingTabBar(selection: $tab, items: tabs)
                    .padding(.bottom, 6)
            }
            .ignoresSafeArea(.keyboard)
        }
    }
}
