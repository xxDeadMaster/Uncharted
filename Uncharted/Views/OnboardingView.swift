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
            SmokeBackdrop().ignoresSafeArea().opacity(0.9)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(0..<4) { i in
                        Capsule().fill(i == page ? Theme.accent : Theme.track).frame(width: i == page ? 22 : 8, height: 3)
                    }
                }
                .animation(.easeInOut, value: page)
                .padding(.top, 12)
                if page == 1 {
                    ExplorerPickView { page = 2 }
                        .padding(.top, 28)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .opacity))
                } else {
                    Spacer()
                    Group {
                        switch page {
                        case 0: intro
                        case 2: permission
                        default: always
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .opacity))
                    Spacer()
                    buttons
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        }
        .animation(.easeInOut(duration: 0.4), value: page)
        .onChange(of: tracker.authorization) { _, s in
            if page == 2 && (s == .authorizedWhenInUse || s == .authorizedAlways) { page = 3 }
            if page == 3 && s == .authorizedAlways { finish() }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 18) {
            Caps(text: "Uncharted", color: Theme.accent)
            Text("The world starts\nin the fog.")
                .font(Theme.title(40)).tracking(-1.2)
                .foregroundStyle(Theme.text)
            Text("Walk, drive or fly and it clears where you go. For good.")
                .font(.system(size: 17)).foregroundStyle(Theme.dim)
            VStack(alignment: .leading, spacing: 16) {
                row("figure.walk", "On foot", "A street-wide path")
                row("car", "By car", "A wider band along the road")
                row("airplane", "In the air", "Miles at a time")
                row("seal", "Along the way", "Caches, badges and levels")
                row("diamond", "Shards", "Spend what you explore in the Shop")
            }
            .padding(.top, 14)
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 18) {
            Emblem(symbol: "location", size: 64)
            Text("Your location\nclears the fog.").font(Theme.title(36)).tracking(-1).foregroundStyle(Theme.text)
            Text("Your map stays on this iPhone. Nothing is uploaded.")
                .font(.system(size: 17)).foregroundStyle(Theme.dim)
        }
    }

    private var always: some View {
        VStack(alignment: .leading, spacing: 18) {
            Emblem(symbol: "moon.stars", size: 64)
            Text("Keep exploring\nwith the app closed.").font(Theme.title(36)).tracking(-1).foregroundStyle(Theme.text)
            Text("Choose \u{201C}Change to Always Allow\u{201D} so walks, drives and flights count even when Uncharted isn't open.")
                .font(.system(size: 17)).foregroundStyle(Theme.dim)
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Emblem(symbol: symbol, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15)).foregroundStyle(Theme.text)
                Text(detail).font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        switch page {
        case 0:
            GoldButton(title: "Begin") { page = 1 }
        case 2:
            GoldButton(title: "Allow location") {
                if tracker.hasAny { page = 3 } else { tracker.requestPermission() }
            }
        default:
            VStack(spacing: 10) {
                GoldButton(title: "Allow Always") {
                    if tracker.hasAlways { finish() } else { tracker.requestPermission() }
                }
                LineButton(title: "Not now") { finish() }
            }
        }
    }

    private func finish() {
        Tracker.shared.start()
        done()
    }
}

/// Slow-drifting smoke behind onboarding (stops when Reduce Motion is on).
/// The welcome page: paper with pencil-shaded fog at the top whose torn edge slowly drifts.
struct SmokeBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            AmbientBackground()
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tl in
                Canvas { ctx, size in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    let base = size.height * 0.46
                    var edge = Path()
                    edge.move(to: .zero)
                    edge.addLine(to: CGPoint(x: 0, y: base))
                    var x: CGFloat = 0
                    while x <= size.width + 8 {
                        let y = base + CGFloat(sin(Double(x) / 37 + t * 0.35) * 14 + sin(Double(x) / 11 + t * 0.2) * 4)
                        edge.addLine(to: CGPoint(x: x, y: y))
                        x += 6
                    }
                    edge.addLine(to: CGPoint(x: size.width, y: 0))
                    edge.closeSubpath()
                    ctx.fill(edge, with: .color(Theme.raised))
                    ctx.clip(to: edge)
                    var hatch = Path()
                    var d: CGFloat = -size.height
                    while d < size.width {
                        hatch.move(to: CGPoint(x: d, y: size.height))
                        hatch.addLine(to: CGPoint(x: d + size.height * 0.7, y: 0))
                        d += 8
                    }
                    ctx.stroke(hatch, with: .color(Theme.line.opacity(0.22)), lineWidth: 1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
