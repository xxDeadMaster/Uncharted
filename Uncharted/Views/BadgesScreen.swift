import SwiftUI

struct BadgesScreen: View {
    @ObservedObject private var game = GameStore.shared
    @State private var summary = PlaceBook.Summary()
    @State private var selected: Badge?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ScreenHeader(caps: "\(game.state.badges.count) of \(Badge.all.count) earned", title: "Badges")

                SectionLabel(text: "Collection")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Badge.all) { b in badgeTile(b) }
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    StatTile(title: "Caches", value: "\(game.state.chests)")
                    StatTile(title: "Gems", value: "\(game.state.gems)")
                    StatTile(title: "Sights", value: "\(game.state.landmarks)")
                    StatTile(title: "Moonstones", value: "\(game.state.moonstones ?? 0)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { summary = PlaceBook.shared.summary() }
        .sheet(item: $selected) { b in
            badgeDetail(b)
                .presentationDetents([.height(340)])
                .presentationBackground { AmbientBackground() }
                .presentationCornerRadius(28)
        }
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
            Text(b.title).font(Theme.title(26)).foregroundStyle(Theme.text)
            Text(b.detail).font(.system(size: 15)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
            if let d = earned {
                Caps(text: "Earned \(d.formatted(date: .abbreviated, time: .omitted))", color: Theme.accent)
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
