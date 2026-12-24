import SwiftUI
import MapKit

struct MapScreen: View {
    @ObservedObject private var tracker = Tracker.shared
    @ObservedObject private var fog = FogStore.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var places = PlaceBook.shared
    @ObservedObject private var hunter = TreasureHunter.shared
    @AppStorage(SettingKey.fogStyle) private var styleRaw = FogStyle.clouds.rawValue
    @State private var recenter = 0
    @State private var place = "Uncharted"
    @State private var percent: Double?
    @State private var regionLine = ""
    @State private var banner: GameStore.Celebration?
    @State private var lastCityRefresh = Date.distantPast
    @State private var showStyles = false

    private var style: FogStyle { FogStyle(rawValue: styleRaw) ?? .clouds }

    var body: some View {
        ZStack(alignment: .top) {
            FogMapView(style: style, treasures: hunter.nearby, recenter: recenter)
                .ignoresSafeArea()

            // Soft dark fades so text stays readable over any map.
            VStack(spacing: 0) {
                LinearGradient(colors: [Theme.ground.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom).frame(height: 220)
                Spacer()
                LinearGradient(colors: [.clear, Theme.ground.opacity(0.8)], startPoint: .top, endPoint: .bottom).frame(height: 260)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 14) {
                header
                if let banner {
                    CelebrationBanner(c: banner)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                bottomCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 84)
        }
        .onAppear { refreshCity() }
        .onChange(of: fog.revision) { _, _ in
            if Date().timeIntervalSince(lastCityRefresh) > 8 { refreshCity() }
        }
        .onChange(of: places.current) { _, _ in refreshCity() }
        .onChange(of: game.celebration) { _, c in
            guard let c else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { banner = c }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
                if banner?.id == c.id { withAnimation(.easeInOut) { banner = nil } }
            }
        }
        .confirmationDialog("Fog style", isPresented: $showStyles, titleVisibility: .visible) {
            ForEach(FogStyle.allCases) { s in
                Button(s == style ? "\(s.label) ✓" : s.label) { styleRaw = s.rawValue }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Caps(text: place, color: Theme.dim)
                if let p = percent {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(Units.percent(p).replacingOccurrences(of: "%", with: ""))
                            .font(Theme.number(46)).tracking(-1.5)
                            .contentTransition(.numericText())
                        Text("%").font(.system(size: 22, weight: .light)).foregroundStyle(Theme.dim)
                    }
                } else {
                    Figure(value: Units.area(fog.totalKm2).components(separatedBy: " ").first ?? "0",
                           unit: Units.area(fog.totalKm2).components(separatedBy: " ").last, size: 46)
                }
                Text(regionLine.isEmpty ? "Level \(game.level) · \(game.title(for: game.level))" : regionLine)
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            .foregroundStyle(Theme.text)
            .accessibilityElement(children: .combine)
            Spacer()
            VStack(spacing: 10) {
                roundButton("location", label: "Center on me") { recenter += 1 }
                roundButton("square.3.layers.3d", label: "Fog style") { showStyles = true }
            }
        }
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(Theme.text)
                .frame(width: 46, height: 46)
                .glass(23)
        }
        .accessibilityLabel(label)
    }

    // MARK: Bottom card

    private var bottomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !tracker.hasAny {
                Text("Allow location to start clearing the fog.").font(.system(size: 15)).foregroundStyle(Theme.text)
                GoldButton(title: "Allow location", symbol: "location.fill") { tracker.requestPermission() }
            } else {
                HStack(spacing: 8) {
                    Circle().fill(tracker.mode == .stationary ? Theme.dim : Theme.gold).frame(width: 6, height: 6)
                    Text(statusText).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1)
                    Spacer()
                    if let t = closestTreasure {
                        HStack(spacing: 5) {
                            Image(systemName: t.kind.symbol).font(.system(size: 11, weight: .regular))
                            Text(hunter.distanceText(t, from: tracker.location?.coordinate)).font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.gold)
                        .accessibilityLabel("Nearest \(t.title), \(hunter.distanceText(t, from: tracker.location?.coordinate))")
                    }
                }
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Caps(text: "Today")
                        Figure(value: number(Units.area(game.today)), unit: unit(Units.area(game.today)) + " new", size: 28)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Caps(text: "Streak")
                        Figure(value: "\(game.streak)", unit: game.streak == 1 ? "day" : "days", size: 28)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Bar(value: game.levelProgress)
                    HStack {
                        Text("Level \(game.level)").font(.system(size: 11)).foregroundStyle(Theme.dim)
                        Spacer()
                        Text("\(GameStore.xpFor(level: game.level + 1) - game.state.xp) XP to \(game.level + 1)")
                            .font(.system(size: 11)).foregroundStyle(Theme.dim).monospacedDigit()
                    }
                }
            }
        }
        .padding(18)
        .glass(26)
        .animation(.easeOut(duration: 0.4), value: game.state.xp)
    }

    private var statusText: String {
        switch tracker.mode {
        case .stationary: return "Still · move to clear the fog"
        default: return "\(tracker.mode.label) · clearing \(Units.distance(tracker.mode.revealRadius))"
        }
    }

    private func number(_ s: String) -> String { s.components(separatedBy: " ").first ?? s }
    private func unit(_ s: String) -> String { s.components(separatedBy: " ").last ?? "" }

    private var closestTreasure: Treasure? {
        guard let c = tracker.location?.coordinate else { return nil }
        return hunter.nearby.min { $0.coordinate.distance(to: c) < $1.coordinate.distance(to: c) }
    }

    private func refreshCity() {
        lastCityRefresh = Date()
        guard let p = places.current else {
            place = tracker.hasAny ? "Locating" : "Uncharted"
            percent = nil
            regionLine = ""
            return
        }
        let s = places.summary()
        place = p.state.isEmpty ? p.city : "\(p.city), \(p.state)"
        withAnimation { percent = s.cities.first { $0.name == p.city }?.percent }
        var parts: [String] = ["explored"]
        parts.append("Level \(game.level) \(game.title(for: game.level))")
        regionLine = parts.joined(separator: " · ")
    }
}
