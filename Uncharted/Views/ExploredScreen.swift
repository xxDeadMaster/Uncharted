import SwiftUI

struct ExploredScreen: View {
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var fog = FogStore.shared
    @ObservedObject private var places = PlaceBook.shared
    @State private var summary = PlaceBook.Summary()
    @State private var showReplay = false
    @State private var showAllPlaces = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    levelCard
                    uncoveredCard
                    stats
                    Button { showReplay = true } label: {
                        Label("Watch your map uncover", systemImage: "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color(red: 0.02, green: 0.13, blue: 0.11))
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Theme.teal, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    if summary.cities.count > 1 { placesList }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Theme.ground)
            .navigationTitle("Explored")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { SettingsScreen() } label: {
                        Image(systemName: "gearshape.fill").foregroundStyle(Theme.text)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .fullScreenCover(isPresented: $showReplay) { ReplayView() }
            .onAppear { summary = places.summary() }
            .onChange(of: places.places.count) { _, _ in summary = places.summary() }
        }
    }

    private var levelCard: some View {
        Card {
            HStack(spacing: 14) {
                Text("\(game.level)")
                    .font(Theme.display(26))
                    .foregroundStyle(Theme.gold)
                    .frame(width: 64, height: 64)
                    .overlay(Circle().stroke(Theme.gold, lineWidth: 5))
                VStack(alignment: .leading, spacing: 6) {
                    Text(game.title(for: game.level)).font(Theme.display(18))
                    Bar(value: game.levelProgress, color: Theme.gold, height: 7)
                    let next = GameStore.xpFor(level: game.level + 1)
                    Text("\(game.state.xp.formatted()) / \(next.formatted()) XP to Level \(game.level + 1) · \(game.title(for: game.level + 1))")
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
            }
        }
    }

    private var uncoveredCard: some View {
        Card {
            VStack(spacing: 12) {
                SectionLabel(text: "How much you've uncovered")
                if let p = places.current {
                    if let c = summary.cities.first(where: { $0.name == p.city }) { row(c) }
                    if let s = summary.states.first(where: { $0.name == p.state }) { row(s) }
                    if let k = summary.countries.first(where: { $0.name == p.country }) { row(k) }
                } else if summary.countries.isEmpty {
                    Text("Go for a walk or a drive — your cities, states and countries appear here.")
                        .font(.system(size: 14)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                row(summary.world)
            }
        }
    }

    private func row(_ e: PlaceBook.Explored) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(e.name).font(.system(size: 14))
                Spacer()
                Text(e.percent.map(Units.percent) ?? Units.area(e.km2)).font(.system(size: 14, weight: .bold))
            }
            // Tiny percentages still show a sliver so progress is visible.
            Bar(value: e.percent.map { max($0 / 100, $0 > 0 ? 0.006 : 0) } ?? 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var stats: some View {
        let s = game.state
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            StatTile(title: "Area uncovered", value: Units.area(fog.totalKm2))
            StatTile(title: "Cities · States", value: "\(summary.cities.count) · \(summary.states.count)")
            StatTile(title: "Walked · Driven", value: "\(Units.longDistance(s.walkedM).split(separator: " ").first ?? "0") · \(Units.longDistance(s.drivenM))")
            StatTile(title: "Flown", value: Units.longDistance(s.flownM))
            StatTile(title: "Countries", value: "\(summary.countries.count)")
            StatTile(title: "Trips", value: "\(s.trips)")
        }
    }

    private var placesList: some View {
        Card {
            VStack(spacing: 12) {
                SectionLabel(text: "Your cities")
                ForEach(showAllPlaces ? summary.cities : Array(summary.cities.prefix(5))) { row($0) }
                if summary.cities.count > 5 {
                    Button(showAllPlaces ? "Show fewer" : "Show all \(summary.cities.count)") {
                        withAnimation { showAllPlaces.toggle() }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.teal)
                }
            }
        }
    }
}
