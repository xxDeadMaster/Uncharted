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
    @State private var cityLine: (name: String, percent: Double?, sub: String) = ("Finding your place…", nil, "")
    @State private var banner: GameStore.Celebration?

    private var style: FogStyle { FogStyle(rawValue: styleRaw) ?? .clouds }

    var body: some View {
        ZStack {
            FogMapView(style: style, treasures: hunter.nearby, recenter: recenter)
                .ignoresSafeArea(edges: .top)

            VStack(spacing: 10) {
                header
                if let banner {
                    CelebrationBanner(c: banner)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                HStack {
                    Spacer()
                    VStack(spacing: 10) {
                        roundButton("location.fill", label: "Center on me") { recenter += 1 }
                        roundButton("square.stack.3d.up.fill", label: "Change fog style") { nextStyle() }
                    }
                }
                Spacer()
                if !tracker.hasAny { permissionNote }
                if let t = closestTreasure { treasureChip(t) }
                modePill
                todayCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(Theme.ground)
        .onAppear { refreshCity() }
        .onChange(of: fog.revision) { _, _ in throttledCity() }
        .onChange(of: places.current) { _, _ in refreshCity() }
        .onChange(of: game.celebration) { _, c in
            guard let c else { return }
            withAnimation(.spring) { banner = c }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                if banner?.id == c.id { withAnimation { banner = nil } }
            }
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(cityLine.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(white: 0.78))
                        .lineLimit(1)
                    Spacer()
                    Text(cityLine.percent.map(Units.percent) ?? Units.area(fog.totalKm2))
                        .font(Theme.display(22))
                }
                Bar(value: (cityLine.percent ?? 0) / 100)
                Text(cityLine.sub.isEmpty ? "Uncovered so far" : cityLine.sub)
                    .font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Theme.overlay, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(spacing: 6) {
                Text("LEVEL").font(.system(size: 11, weight: .bold)).tracking(0.6).foregroundStyle(Theme.gold)
                Text("\(game.level)").font(Theme.display(26))
                Bar(value: game.levelProgress, color: Theme.gold, height: 5)
            }
            .padding(10)
            .frame(width: 78)
            .frame(maxHeight: .infinity)
            .background(Theme.overlay, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Level \(game.level)")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 46, height: 46)
                .background(Theme.overlay, in: Circle())
        }
        .accessibilityLabel(label)
    }

    private var closestTreasure: Treasure? {
        guard let c = tracker.location?.coordinate else { return nil }
        return hunter.nearby.min { $0.coordinate.distance(to: c) < $1.coordinate.distance(to: c) }
    }

    private func treasureChip(_ t: Treasure) -> some View {
        HStack(spacing: 8) {
            Image(systemName: t.kind.symbol).font(.system(size: 13, weight: .bold))
            Text("\(t.title) · \(hunter.distanceText(t, from: tracker.location?.coordinate))")
                .font(.system(size: 13, weight: .bold)).lineLimit(1)
        }
        .foregroundStyle(Color(red: 0.1, green: 0.07, blue: 0.02))
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(t.kind.color, in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var modePill: some View {
        let m = tracker.mode
        let text: String
        switch m {
        case .stationary: text = "Standing still · move to clear fog"
        case .walking: text = "Walking · clearing \(Units.distance(m.revealRadius)) around you"
        case .driving: text = "Driving · clearing \(Units.distance(m.revealRadius)) around you"
        case .flying: text = "Flying · clearing \(Units.distance(m.revealRadius)) around you"
        }
        return HStack(spacing: 8) {
            Image(systemName: m.symbol).font(.system(size: 14, weight: .bold))
            Text(text).font(.system(size: 13, weight: .bold)).lineLimit(1)
        }
        .foregroundStyle(m == .stationary ? Theme.text : Color(red: 0.02, green: 0.13, blue: 0.11))
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(m == .stationary ? AnyShapeStyle(Theme.overlay) : AnyShapeStyle(Theme.teal), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var todayCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today").font(.system(size: 12)).foregroundStyle(Theme.dim)
                Text("+\(Units.area(game.today)) new").font(Theme.display(20))
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                Text(game.streak == 1 ? "1-day streak" : "\(game.streak)-day streak")
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Theme.gold)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color(red: 0.16, green: 0.13, blue: 0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(Theme.overlay, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var permissionNote: some View {
        Button { tracker.requestPermission() } label: {
            HStack(spacing: 10) {
                Image(systemName: "location.slash.fill")
                Text("Allow location to start clearing the fog").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .foregroundStyle(Theme.text)
            .padding(14)
            .background(Color(red: 0.45, green: 0.15, blue: 0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    // MARK: Actions

    private func nextStyle() {
        let all = FogStyle.allCases
        let i = all.firstIndex(of: style) ?? 0
        styleRaw = all[(i + 1) % all.count].rawValue
    }

    @State private var lastCityRefresh = Date.distantPast

    private func throttledCity() {
        guard Date().timeIntervalSince(lastCityRefresh) > 10 else { return }
        refreshCity()
    }

    private func refreshCity() {
        lastCityRefresh = Date()
        guard let p = places.current else {
            cityLine = (tracker.hasAny ? "Finding your place…" : "Uncharted", nil, "")
            return
        }
        let s = places.summary()
        let city = s.cities.first { $0.name == p.city }
        let state = s.states.first { $0.name == p.state }
        var sub: [String] = []
        if let st = state, let pct = st.percent { sub.append("\(st.name) \(Units.percent(pct))") }
        if let w = s.world.percent { sub.append("World \(Units.percent(w))") }
        cityLine = (p.city, city?.percent, sub.joined(separator: " · "))
    }
}
