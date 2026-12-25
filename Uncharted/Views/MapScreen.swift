import SwiftUI
import MapKit

struct MapScreen: View {
    @ObservedObject private var tracker = Tracker.shared
    @ObservedObject private var fog = FogStore.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var places = PlaceBook.shared
    @ObservedObject private var hunter = TreasureHunter.shared
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var trips = TripStore.shared
    @ObservedObject private var zones = ZoneBook.shared
    @ObservedObject private var weather = WeatherWatch.shared
    @State private var showZones = false
    @AppStorage(SettingKey.showZones) private var showAllZones = false
    // Time machine
    @State private var timeMachine = false
    @State private var tmDay = 0.0
    @State private var tmFirst = 0
    @State private var playing = false
    @AppStorage(SettingKey.fogStyle) private var styleRaw = FogStyle.clouds.rawValue
    @State private var recenter = 0
    @State private var place = "Uncharted"
    @State private var percent: Double?
    @State private var regionLine = ""
    @State private var banner: GameStore.Celebration?
    @State private var lastCityRefresh = Date.distantPast
    @State private var showStyles = false
    @AppStorage(SettingKey.mapType) private var mapTypeRaw = MapType.standard.rawValue

    private var style: FogStyle { FogStyle.shown(styleRaw) }

    var body: some View {
        ZStack(alignment: .top) {
            FogMapView(style: style, treasures: timeMachine ? [] : hunter.nearby,
                       cutoffDay: timeMachine ? Int(tmDay) : nil, recenter: recenter,
                       marker: explorer.equipped(.marker),
                       effect: explorer.equipped(.effect)?.value ?? "pulse",
                       trail: trailStyle,
                       trailPoints: trailPoints,
                       course: tracker.location?.course ?? -1,
                       mapType: MapType(rawValue: mapTypeRaw) ?? .standard,
                       zone: zones.current?.rect,
                       allZones: showAllZones ? zones.zones : [])
                .ignoresSafeArea()

            if style == .snow || weather.condition == .snow {
                Snowfall().ignoresSafeArea()
            }
            if weather.condition == .rain || weather.condition == .storm {
                Rainfall(storm: weather.condition == .storm).ignoresSafeArea()
            }
            if weather.condition == .fog {
                Mist().ignoresSafeArea()
            }

            // Soft dark fades so text stays readable over any map.
            VStack(spacing: 0) {
                LinearGradient(colors: [Theme.ground.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom).frame(height: 220)
                Spacer()
                LinearGradient(colors: [.clear, Theme.ground.opacity(0.8)], startPoint: .top, endPoint: .bottom).frame(height: 260)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 14) {
                if timeMachine { tmHeader } else { header }
                if let banner, !timeMachine {
                    CelebrationBanner(c: banner)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                if timeMachine {
                    tmPanel
                } else if !tracker.hasAny {
                    permissionCard
                } else if AppExpiry.endingSoon {
                    expiryCard
                }
                if !Self.nativeTabs {
                    // Before iOS 26 the live status floats here, above the custom tab bar.
                    StatusStrip().glassCard(22)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, Self.nativeTabs ? 8 : 84)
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
        .sheet(isPresented: $showZones) {
            ZonesView(showsClose: true)
                .presentationDetents([.large])
                .presentationBackground(Theme.ground)
                .presentationCornerRadius(30)
        }
        .confirmationDialog("Your maps", isPresented: $showStyles, titleVisibility: .visible) {
            ForEach(explorer.ownedMaps) { s in
                Button(s == style ? "\(s.label) ✓" : s.label) {
                    if let item = Catalog.item("map." + s.rawValue) { explorer.equip(item) }
                    styleRaw = s.rawValue
                }
            }
        } message: {
            Text("Unlock more map designs in the Shop.")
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
                if let t = closestTreasure {
                    HStack(spacing: 6) {
                        Image(systemName: t.kind.symbol).font(.system(size: 11, weight: .light))
                        Text("\(t.kind == .landmark ? t.title : t.kind.name) · \(hunter.distanceText(t, from: tracker.location?.coordinate))")
                            .font(.system(size: 12)).lineLimit(1)
                    }
                    .foregroundStyle(Theme.gold)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .glassCard(14)
                    .padding(.top, 8)
                }
                if let z = zones.current {
                    Button { showZones = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: z.tier == .none ? "square.dashed" : "medal.fill")
                                .font(.system(size: 11, weight: .light))
                                .foregroundStyle(z.tier == .none ? Theme.accent : z.tier.color)
                            Text("\(z.name) · \(Int((z.fraction * 100).rounded()))%")
                                .font(.system(size: 12)).lineLimit(1)
                                .foregroundStyle(Theme.text)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .glassCard(14)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .accessibilityLabel("Zone \(z.name), \(Int(z.fraction * 100)) percent uncovered. Show zones")
                }
                if let w = weather.condition, weather.bonusActive {
                    HStack(spacing: 6) {
                        Image(systemName: w.symbol).font(.system(size: 11, weight: .light)).foregroundStyle(w.tint)
                        Text("\(w.name) event · 2× Shards").font(.system(size: 12)).foregroundStyle(Theme.text)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .glassCard(14, tint: w.tint.opacity(0.18))
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                }
                if let e = SeasonEvent.current {
                    HStack(spacing: 6) {
                        Image(systemName: e.symbol).font(.system(size: 11, weight: .light)).foregroundStyle(Theme.teal)
                        Text("\(e.name) event · until \(e.endText)").font(.system(size: 12)).foregroundStyle(Theme.text)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .glassCard(14)
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                }
            }
            .foregroundStyle(Theme.text)
            .accessibilityElement(children: .combine)
            Spacer()
            GlassGroup(spacing: 10) {
                VStack(spacing: 10) {
                    roundButton("location", label: "Center on me") { recenter += 1 }
                    mapTypeMenu
                    roundButton("clock.arrow.circlepath", label: "Time machine") { openTimeMachine() }
                }
            }
        }
    }

    // MARK: Time machine

    private var today: Int { Geo.dayNumber() }

    private func openTimeMachine() {
        let first = FogStore.shared.days().min() ?? today
        tmFirst = min(first, today - 1)
        tmDay = Double(today)
        withAnimation(.easeInOut(duration: 0.3)) { timeMachine = true }
    }

    private func closeTimeMachine() {
        playing = false
        withAnimation(.easeInOut(duration: 0.3)) { timeMachine = false }
    }

    private func areaBy(_ day: Int) -> Double {
        game.state.dayKm2.filter { $0.key <= day }.values.reduce(0, +)
    }

    private var tmHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Caps(text: "Time machine", color: Theme.teal)
                Text(Geo.date(ofDay: Int(tmDay)).formatted(.dateTime.month(.abbreviated).day().year()))
                    .font(Theme.number(40)).tracking(-1.2).foregroundStyle(Theme.text)
                    .contentTransition(.numericText())
                Text("\(Units.area(areaBy(Int(tmDay)))) uncovered by then · \(Units.area(areaBy(today))) now")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }

    private var tmPanel: some View {
        VStack(spacing: 12) {
            Slider(value: $tmDay, in: Double(tmFirst)...Double(today), step: 1) {
                Text("Date")
            }
            .tint(Theme.accent)
            .onChange(of: tmDay) { _, _ in if !playing { UISelectionFeedbackGenerator().selectionChanged() } }
            HStack {
                Text("First day · \(Geo.date(ofDay: tmFirst).formatted(.dateTime.month(.abbreviated).day()))")
                Spacer()
                Text("Today")
            }
            .font(.system(size: 11)).foregroundStyle(Theme.dim)
            HStack(spacing: 10) {
                GoldButton(title: playing ? "Pause" : "Play", symbol: playing ? "pause.fill" : "play.fill") { togglePlay() }
                LineButton(title: "Back to now") { closeTimeMachine() }
            }
        }
        .padding(16)
        .glassCard(24)
    }

    private func togglePlay() {
        if playing { playing = false; return }
        if tmDay >= Double(today) { tmDay = Double(tmFirst) }
        playing = true
        let span = max(1.0, Double(today - tmFirst))
        let step = max(1.0, (span / 120).rounded())          // about 5 seconds for the whole history
        Task { @MainActor in
            while playing && tmDay < Double(today) {
                try? await Task.sleep(nanoseconds: 40_000_000)
                tmDay = min(Double(today), tmDay + step)
            }
            playing = false
        }
    }

    /// Standard, Satellite or Hybrid under the fog, like Apple Maps.
    private var mapTypeMenu: some View {
        Menu {
            Picker("Map type", selection: $mapTypeRaw) {
                ForEach(MapType.allCases) { t in
                    Label(t.label, systemImage: t.symbol).tag(t.rawValue)
                }
            }
            Divider()
            Toggle(isOn: $showAllZones) { Label("Show my zones", systemImage: "square.grid.3x3") }
            if let e = SeasonEvent.current {
                Label("\(e.name) event until \(e.endText)", systemImage: e.symbol)
            } else {
                Button { showStyles = true } label: { Label("Fog design…", systemImage: "cloud") }
            }
        } label: {
            Image(systemName: (MapType(rawValue: mapTypeRaw) ?? .standard).symbol)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(Theme.text)
                .frame(width: 46, height: 46)
                .contentShape(Circle())
                .glassCard(23, interactive: true)
        }
        .accessibilityLabel("Map type")
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(Theme.text)
                .frame(width: 46, height: 46)
                .contentShape(Circle())
                .glassCard(23, interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    static var nativeTabs: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    // MARK: Cards

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Allow location to start clearing the fog.").font(.system(size: 15)).foregroundStyle(Theme.text)
            GoldButton(title: "Allow location", symbol: "location.fill") { tracker.requestPermission() }
        }
        .padding(18)
        .glassCard(26)
    }

    private var expiryCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "hourglass").font(.system(size: 16, weight: .light)).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(AppExpiry.expired ? "Sideload has ended" : "Reinstall soon").font(.system(size: 15)).foregroundStyle(Theme.text)
                Text("Uncharted stops opening \(AppExpiry.untilText ?? "soon"). Your map is kept.")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .glassCard(22, tint: Theme.accent.opacity(0.15))
    }

    /// The equipped trail; the free one takes the color of how you're travelling.
    private var trailStyle: String {
        let v = explorer.equipped(.trail)?.value ?? "gold"
        guard v == "gold" else { return v }
        let mode = tracker.mode == .stationary ? (trips.active?.mainMode ?? .walking) : tracker.mode
        return "mode-" + mode.rawValue
    }

    /// The trip you're on, ending where you are now.
    private var trailPoints: [CLLocationCoordinate2D] {
        guard let t = trips.active else { return [] }
        var pts = t.coordinates
        if let here = tracker.location?.coordinate, tracker.mode != .stationary { pts.append(here) }
        return pts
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
