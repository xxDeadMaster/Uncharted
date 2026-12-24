import SwiftUI

struct BadgesScreen: View {
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var hunter = TreasureHunter.shared
    @ObservedObject private var tracker = Tracker.shared
    @State private var summary = PlaceBook.Summary()
    @State private var selected: Badge?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionLabel(text: "Treasures near you")
                    if nearby.isEmpty {
                        Card {
                            Text(tracker.hasAny ? "No treasures within 2 miles right now. Head into the fog to find more."
                                                : "Allow location to see treasures near you.")
                                .font(.system(size: 14)).foregroundStyle(Theme.dim)
                        }
                    }
                    ForEach(nearby) { t in treasureRow(t) }

                    HStack {
                        SectionLabel(text: "Your badges")
                        Text("\(game.state.badges.count) of \(Badge.all.count)")
                            .font(.system(size: 13)).foregroundStyle(Theme.dim)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(Badge.all) { b in badgeTile(b) }
                    }
                    HStack(spacing: 10) {
                        StatTile(title: "Chests", value: "\(game.state.chests)")
                        StatTile(title: "Gems", value: "\(game.state.gems)")
                        StatTile(title: "Landmarks", value: "\(game.state.landmarks)")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Theme.ground)
            .navigationTitle("Badges")
            .onAppear { summary = PlaceBook.shared.summary() }
            .sheet(item: $selected) { b in badgeDetail(b).presentationDetents([.height(320)]) }
        }
    }

    private var nearby: [Treasure] {
        guard let c = tracker.location?.coordinate else { return [] }
        return hunter.nearby
            .filter { $0.coordinate.distance(to: c) < 3300 }
            .sorted { $0.coordinate.distance(to: c) < $1.coordinate.distance(to: c) }
            .prefix(6).map { $0 }
    }

    private func treasureRow(_ t: Treasure) -> some View {
        HStack(spacing: 12) {
            IconTile(symbol: t.kind.symbol, color: t.kind.color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text("\(hunter.distanceText(t, from: tracker.location?.coordinate)) · \(t.kind == .landmark ? "visit to collect" : "hidden in the fog")")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Text("+\(t.xp) XP").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.gold)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func badgeTile(_ b: Badge) -> some View {
        let earned = game.state.badges[b.id] != nil
        let p = b.progress(game, summary)
        return Button { selected = b } label: {
            VStack(spacing: 6) {
                Image(systemName: b.symbol)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(earned ? Color(white: 0.08) : Color(white: 0.5))
                    .frame(width: 48, height: 48)
                    .background(earned ? Color(hue: b.hue, saturation: 0.6, brightness: 0.95) : Theme.track, in: Circle())
                Text(b.title).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(earned ? Theme.text : Theme.dim)
                    .multilineTextAlignment(.center).lineLimit(2)
                if !earned && p.target > 1 {
                    Text("\(Int(min(p.current, p.target)).formatted())/\(Int(p.target).formatted())")
                        .font(.system(size: 11)).foregroundStyle(Theme.dim)
                }
            }
            .padding(.vertical, 12).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .top)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(b.title), \(earned ? "earned" : "not earned yet")")
    }

    private func badgeDetail(_ b: Badge) -> some View {
        let earned = game.state.badges[b.id]
        let p = b.progress(game, summary)
        return VStack(spacing: 14) {
            Image(systemName: b.symbol)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(earned != nil ? Color(white: 0.08) : Color(white: 0.55))
                .frame(width: 84, height: 84)
                .background(earned != nil ? Color(hue: b.hue, saturation: 0.6, brightness: 0.95) : Theme.track, in: Circle())
            Text(b.title).font(Theme.display(24))
            Text(b.detail).font(.system(size: 16)).foregroundStyle(Theme.dim)
            if let d = earned {
                Text("Earned \(d.formatted(date: .abbreviated, time: .omitted))").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.teal)
            } else {
                Bar(value: p.current / max(1, p.target)).frame(maxWidth: 220)
                Text("\(Int(min(p.current, p.target)).formatted()) of \(Int(p.target).formatted())")
                    .font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
    }
}
