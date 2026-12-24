import SwiftUI

/// Big screen title used on every tab.
struct ScreenHeader<Trailing: View>: View {
    let caps: String
    let title: String
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Caps(text: caps)
                Text(title).font(.system(size: 34, weight: .light)).tracking(-0.8).foregroundStyle(Theme.text)
            }
            Spacer()
            trailing
        }
        .padding(.top, 12)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(caps: String, title: String) {
        self.caps = caps
        self.title = title
        self.trailing = EmptyView()
    }
}

struct ExploredScreen: View {
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var fog = FogStore.shared
    @ObservedObject private var places = PlaceBook.shared
    @State private var summary = PlaceBook.Summary()
    @State private var showReplay = false
    @State private var showAllPlaces = false
    @State private var lastSummary = Date.distantPast

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ScreenHeader(caps: "Your world", title: "Explored") {
                        NavigationLink { SettingsScreen() } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .light))
                                .foregroundStyle(Theme.text)
                                .frame(width: 44, height: 44)
                                .panel(22)
                        }
                        .accessibilityLabel("Settings")
                    }
                    levelCard
                    uncoveredCard
                    stats
                    LineButton(title: "Watch your map uncover", symbol: "play") { showReplay = true }
                    if summary.cities.count > 1 { placesList }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .background(AmbientBackground())
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showReplay) { ReplayView() }
            .onAppear { summary = places.summary() }
            .onChange(of: places.places.count) { _, _ in summary = places.summary() }
            .onChange(of: fog.revision) { _, _ in
                guard Date().timeIntervalSince(lastSummary) > 15 else { return }
                lastSummary = Date()
                summary = places.summary()
            }
        }
    }

    private var levelCard: some View {
        Card {
            HStack(spacing: 18) {
                ZStack {
                    Ring(value: game.levelProgress, lineWidth: 2)
                    Text("\(game.level)").font(Theme.number(28)).foregroundStyle(Theme.text)
                }
                .frame(width: 68, height: 68)
                VStack(alignment: .leading, spacing: 6) {
                    Text(game.title(for: game.level)).font(Theme.title(20)).foregroundStyle(Theme.text)
                    let next = GameStore.xpFor(level: game.level + 1)
                    Text("\(game.state.xp.formatted()) of \(next.formatted()) XP")
                        .font(.system(size: 13)).foregroundStyle(Theme.dim).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("Next: \(game.title(for: game.level + 1))").font(.system(size: 12)).foregroundStyle(Theme.gold)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var uncoveredCard: some View {
        Card {
            VStack(spacing: 16) {
                HStack { Caps(text: "Uncovered"); Spacer() }
                if let p = places.current {
                    if let c = summary.cities.first(where: { $0.name == p.city }) { row(c) }
                    if let s = summary.states.first(where: { $0.name == p.state }) { row(s) }
                    if let k = summary.countries.first(where: { $0.name == p.country }) { row(k) }
                } else if summary.countries.isEmpty {
                    Text("Go for a walk or a drive. Your cities, states and countries will appear here.")
                        .font(.system(size: 14)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                row(summary.world)
            }
        }
    }

    private func row(_ e: PlaceBook.Explored) -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(e.name).font(.system(size: 15)).foregroundStyle(Theme.text)
                Spacer()
                Text(e.percent.map(Units.percent) ?? Units.area(e.km2))
                    .font(.system(size: 15, weight: .light)).monospacedDigit().foregroundStyle(Theme.text)
            }
            // Tiny percentages still show a sliver so progress is visible.
            Bar(value: e.percent.map { max($0 / 100, $0 > 0 ? 0.008 : 0) } ?? 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var stats: some View {
        let s = game.state
        let metric = Units.metric
        let walked = metric ? s.walkedM / 1000 : s.walkedM / 1609.344
        let driven = metric ? s.drivenM / 1000 : s.drivenM / 1609.344
        let flown = metric ? s.flownM / 1000 : s.flownM / 1609.344
        let u = metric ? "km" : "mi"
        let area = Units.area(fog.totalKm2).components(separatedBy: " ")
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            StatTile(title: "Area", value: area.first ?? "0", unit: area.last)
            StatTile(title: "Places", value: "\(summary.cities.count)", unit: summary.cities.count == 1 ? "city" : "cities")
            StatTile(title: "Walked", value: whole(walked), unit: u)
            StatTile(title: "Driven", value: whole(driven), unit: u)
            StatTile(title: "Flown", value: whole(flown), unit: u)
            StatTile(title: "Countries", value: "\(summary.countries.count)", unit: "· \(summary.states.count) states")
        }
    }

    private func whole(_ v: Double) -> String { v < 10 ? String(format: "%.1f", v) : Int(v.rounded()).formatted() }

    private var placesList: some View {
        Card {
            VStack(spacing: 16) {
                HStack { Caps(text: "Your cities"); Spacer() }
                ForEach(showAllPlaces ? summary.cities : Array(summary.cities.prefix(5))) { row($0) }
                if summary.cities.count > 5 {
                    Button(showAllPlaces ? "Show fewer" : "Show all \(summary.cities.count)") {
                        withAnimation { showAllPlaces.toggle() }
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.gold)
                }
            }
        }
    }
}
