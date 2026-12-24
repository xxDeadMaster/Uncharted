import SwiftUI
import CoreLocation

/// First launch: what the app does, then location permission (While Using, then Always).
struct OnboardingView: View {
    var done: () -> Void
    @ObservedObject private var tracker = Tracker.shared
    @State private var page = 0

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                Group {
                    switch page {
                    case 0: intro
                    case 1: permission
                    default: always
                    }
                }
                .transition(.opacity)
                Spacer()
                button
            }
            .padding(24)
        }
        .animation(.easeInOut, value: page)
        .onChange(of: tracker.authorization) { _, s in
            if page == 1 && (s == .authorizedWhenInUse || s == .authorizedAlways) { page = 2 }
            if page == 2 && s == .authorizedAlways { finish() }
        }
    }

    private var intro: some View {
        VStack(spacing: 18) {
            Image(systemName: "cloud.fog.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.teal)
            Text("The world starts uncharted")
                .font(Theme.display(30))
                .multilineTextAlignment(.center)
            Text("Everything is covered in fog. Walk, drive or fly and it clears where you go — for good.")
                .font(.system(size: 17))
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 12) {
                row("figure.walk", "Walking clears a street-wide path")
                row("car.fill", "Driving clears a wider band")
                row("airplane", "Flying clears miles at a time")
                row("shippingbox.fill", "Find treasures, earn badges, level up")
            }
            .padding(.top, 8)
        }
    }

    private var permission: some View {
        VStack(spacing: 18) {
            Image(systemName: "location.circle.fill").font(.system(size: 64)).foregroundStyle(Theme.teal)
            Text("Allow your location").font(Theme.display(28))
            Text("Uncharted needs your location to clear the fog. Your map stays on this iPhone and is never uploaded.")
                .font(.system(size: 17)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
        }
    }

    private var always: some View {
        VStack(spacing: 18) {
            Image(systemName: "moon.stars.fill").font(.system(size: 60)).foregroundStyle(Theme.gold)
            Text("Keep exploring with the app closed").font(Theme.display(26)).multilineTextAlignment(.center)
            Text("Choose \u{201C}Change to Always Allow\u{201D} so walks, drives and flights count even when Uncharted isn't open. You can change this any time in Settings.")
                .font(.system(size: 17)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
        }
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.teal).frame(width: 28)
            Text(text).font(.system(size: 16))
        }
    }

    @ViewBuilder private var button: some View {
        switch page {
        case 0:
            primary("Get started") { page = 1 }
        case 1:
            primary("Allow location") {
                if tracker.hasAny { page = 2 } else { tracker.requestPermission() }
            }
        default:
            VStack(spacing: 12) {
                primary("Allow Always") {
                    if tracker.hasAlways { finish() } else { tracker.requestPermission() }
                }
                Button("Not now") { finish() }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                    .frame(height: 44)
            }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color(red: 0.02, green: 0.13, blue: 0.11))
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.teal, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func finish() {
        Tracker.shared.start()
        done()
    }
}
