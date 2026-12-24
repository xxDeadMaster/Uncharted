import SwiftUI

struct BadgesScreen: View {
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var hunter = TreasureHunter.shared
    @ObservedObject private var tracker = Tracker.shared
    @State private var summary = PlaceBook.Summary()
    @State private var selected: Badge?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ScreenHeader(caps: "\(game.state.badges.count) of \(Badge.all.count) earned", title: "Badges")

                SectionLabel(text: "Nearby")
                if nearby.isEmpty {
                    EmptyState(symbol: "sparkle.magnifyingglass",
                               title: tracker.hasAny ? "Nothing close by" : "Location is off",
                               detail: tracker.hasAny ? "Caches and gems hide in the fog. Head somewhere new to find them."
                                                      : "Allow location to see treasures near you.")
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(nearby.enumerated()), id: \.element.id) { i, t in
                            treasureRow(t)
                            if i < nearby.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 74) }
                        }
                    }
                    .panel()
                }

                SectionLabel(text: "Collection")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Badge.all) { b in badgeTile(b) }
                }
                HStack(spacing: 10) {
                    StatTile(title: "Caches", value: "\(game.state.chests)")
                    StatTile(title: "Gems", value: "\(game.state.gems)")
                    StatTile(title: "Sights", value: "\(game.state.landmarks)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .onAppear { summary = PlaceBook.shared.summary() }
        .sheet(item: $selected) { b in
            badgeDetail(b)
                .presentationDetents([.height(340)])
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(28)
        }
    }

    private var nearby: [Treasure] {
        guard let c = tracker.location?.coordinate else { return [] }
        return hunter.nearby
            .filter { $0.coordinate.distance(to: c) < 3300 }
            .sorted { $0.coordinate.distance(to: c) < $1.coordinate.distance(to: c) }
            .prefix(6).map { $0 }
    }

    private func kindName(_ k: Treasure.Kind) -> String {
        switch k {
        case .chest: return "Cache"
        case .gem: return "Rare gem"
        case .landmark: return "Landmark"
        }
    }

    private func treasureRow(_ t: Treasure) -> some View {
        HStack(spacing: 14) {
            Emblem(symbol: t.kind.symbol, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(t.kind == .landmark ? t.title : kindName(t.kind)).font(.system(size: 15)).foregroundStyle(Theme.text).lineLimit(1)
                Text("\(hunter.distanceText(t, from: tracker.location?.coordinate)) · \(t.kind == .landmark ? "visit to collect" : "hidden in the fog")")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Text("+\(t.xp)").font(.system(size: 14, weight: .light)).monospacedDigit().foregroundStyle(Theme.gold)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func badgeTile(_ b: Badge) -> some View {
        let earned = game.state.badges[b.id] != nil
        let p = b.progress(game, summary)
        return Button { selected = b } label: {
            VStack(spacing: 8) {
                ZStack {
                    if !earned && p.target > 1 {
                        Ring(value: p.current / max(1, p.target), lineWidth: 1.5).frame(width: 54, height: 54)
                    }
                    Emblem(symbol: b.symbol, lit: earned, size: 46)
                }
                .frame(height: 56)
                Text(b.title).font(.system(size: 12)).foregroundStyle(earned ? Theme.text : Theme.dim)
                    .multilineTextAlignment(.center).lineLimit(2)
            }
            .padding(.vertical, 14).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .top)
            .panel(18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(b.title), \(earned ? "earned" : "not earned yet")")
    }

    private func badgeDetail(_ b: Badge) -> some View {
        let earned = game.state.badges[b.id]
        let p = b.progress(game, summary)
        return VStack(spacing: 14) {
            Emblem(symbol: b.symbol, lit: earned != nil, size: 84)
            Text(b.title).font(.system(size: 26, weight: .light)).foregroundStyle(Theme.text)
            Text(b.detail).font(.system(size: 15)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
            if let d = earned {
                Caps(text: "Earned \(d.formatted(date: .abbreviated, time: .omitted))", color: Theme.gold)
            } else {
                Bar(value: p.current / max(1, p.target)).frame(maxWidth: 220)
                Text("\(Int(min(p.current, p.target)).formatted()) of \(Int(p.target).formatted())")
                    .font(.system(size: 13)).foregroundStyle(Theme.dim).monospacedDigit()
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
