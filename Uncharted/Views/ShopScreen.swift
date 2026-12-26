import SwiftUI

/// Spend what you explore: Shards buy markers, map designs, trails, effects, frames, titles, icons and boosts.
struct ShopScreen: View {
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var game = GameStore.shared
    @State private var kind: ItemKind = .marker
    @State private var selected: ShopItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(caps: "Spend what you explore", title: "Shop") {
                    ShardLabel(amount: explorer.state.shards, size: 16)
                        .padding(.horizontal, 14).frame(height: 40)
                        .panel(20)
                }
                chips
                if let f = featured { featuredCard(f) }
                if kind == .boost { activeBoosts }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(gridItems) { tile($0) }
                }
                earnHint
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 110)
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .sheet(item: $selected) { item in
            ItemSheet(item: item)
                .presentationDetents([.height(470)])
                .presentationBackground(Theme.surface)
                .presentationCornerRadius(30)
        }
        .sensoryFeedback(.selection, trigger: kind)
    }

    // MARK: Pieces

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(ItemKind.allCases) { k in
                    let on = k == kind
                    Button { withAnimation(.easeInOut(duration: 0.2)) { kind = k } } label: {
                        Text(k.label)
                            .font(.system(size: 14, weight: on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.ink : Theme.text)
                            .padding(.horizontal, 16).frame(height: 36)
                            .background {
                                if on { Capsule().fill(Theme.accent) }
                                else { Capsule().strokeBorder(Theme.hairline, lineWidth: 1) }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
        .contentMargins(.horizontal, 20, for: .scrollContent)
    }

    /// The best thing you don't have yet in this category.
    private var featured: ShopItem? {
        guard kind != .boost, kind != .title else { return nil }
        return Catalog.items(kind).filter { !explorer.owns($0) && !$0.starter }.max { $0.price < $1.price }
    }

    private var gridItems: [ShopItem] {
        let f = featured?.id
        // Other explorers' starter picks aren't for sale.
        return Catalog.items(kind).filter { $0.id != f && !(explorer.status($0, level: game.level) == .notYours) }
    }

    private func featuredCard(_ item: ShopItem) -> some View {
        Button { selected = item } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    Group {
                        if item.kind == .map {
                            MapSwatch(style: FogStyle(rawValue: item.value) ?? .clouds)
                        } else {
                            ZStack {
                                LinearGradient(colors: [Theme.raised, Theme.ground], startPoint: .top, endPoint: .bottom)
                                ItemPreview(item: item, size: 110)
                            }
                        }
                    }
                    .frame(height: 150)
                    .clipped()
                    Text("FEATURED").font(.system(size: 10, weight: .bold)).tracking(1.2)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Capsule().fill(Theme.accent))
                        .padding(12)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.system(size: 18)).foregroundStyle(Theme.text)
                        Text("\(item.kind.single) · needs Level \(item.level)").font(.system(size: 12)).foregroundStyle(Theme.dim)
                    }
                    Spacer()
                    priceTag(item, prominent: true)
                }
                .padding(16)
            }
            .panel(24)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Featured: \(item.name), \(item.price) Shards")
    }

    private func tile(_ item: ShopItem) -> some View {
        let status = explorer.status(item, level: game.level)
        let locked: Bool = { if case .locked = status { return true }; return false }()
        return Button { selected = item } label: {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.ground.opacity(0.6))
                    ItemPreview(item: item, size: 62)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(item.kind == .map ? 0 : 6)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .opacity(locked ? 0.4 : 1)
                    if locked {
                        Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Theme.dim).padding(8)
                    }
                }
                .frame(height: 84)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(item.name).font(.system(size: 14)).foregroundStyle(locked ? Theme.dim : Theme.text).lineLimit(1)
                    Spacer(minLength: 2)
                    priceTag(item, prominent: false)
                }
            }
            .padding(12)
            .panel(20)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(status == .equipped ? Theme.accent.opacity(0.7) : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.name). \(statusText(status, item))")
    }

    @ViewBuilder private func priceTag(_ item: ShopItem, prominent: Bool) -> some View {
        let status = explorer.status(item, level: game.level)
        switch status {
        case .equipped:
            Text("EQUIPPED").font(.system(size: 10, weight: .semibold)).tracking(1).foregroundStyle(Theme.accent)
        case .owned:
            Text("OWNED").font(.system(size: 10, weight: .semibold)).tracking(1).foregroundStyle(Theme.dim)
        case .locked(let l):
            Text("Level \(l)").font(.system(size: 12)).foregroundStyle(Theme.dim)
        default:
            if prominent {
                HStack(spacing: 5) { ShardMark(size: 11); Text(item.price.formatted()).font(.system(size: 15, weight: .semibold)) }
                    .foregroundStyle(Color(red: 0.12, green: 0.09, blue: 0.03))
                    .padding(.horizontal, 14).frame(height: 38)
                    .background(Capsule().fill(Theme.gold))
            } else {
                HStack(spacing: 3) { ShardMark(size: 9); Text(item.price.formatted()).font(.system(size: 13)) }
                    .foregroundStyle(status == .buy ? Theme.gold : Theme.dim)
            }
        }
    }

    private func statusText(_ s: Explorer.Status, _ item: ShopItem) -> String {
        switch s {
        case .equipped: return "Equipped"
        case .owned: return "Owned"
        case .locked(let l): return "Unlocks at level \(l)"
        case .short(let n): return "\(item.price) Shards, \(n) more needed"
        case .buy: return "\(item.price) Shards"
        case .notYours: return "Not for sale"
        }
    }

    @ViewBuilder private var activeBoosts: some View {
        let s = explorer.state
        if s.freezes > 0 || explorer.doubleActive || explorer.radarActive || explorer.luckyActive {
            VStack(alignment: .leading, spacing: 10) {
                Caps(text: "Active")
                if s.freezes > 0 { boostRow("snowflake", "\(s.freezes) streak freeze\(s.freezes == 1 ? "" : "s") ready", nil) }
                if explorer.doubleActive, let d = s.doubleUntil { boostRow("bolt.fill", "2× Shards", d) }
                if explorer.radarActive, let d = s.radarUntil { boostRow("scope", "Treasure radar", d) }
                if explorer.luckyActive, let d = s.luckyUntil { boostRow("leaf.fill", "Lucky day", d) }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel(20)
        }
    }

    private func boostRow(_ symbol: String, _ title: String, _ until: Date?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 14, weight: .light)).foregroundStyle(Theme.accent).frame(width: 22)
            Text(title).font(.system(size: 14)).foregroundStyle(Theme.text)
            Spacer()
            if let until { Text(until, style: .relative).font(.system(size: 12)).foregroundStyle(Theme.dim).monospacedDigit() }
        }
    }

    private var earnHint: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "figure.walk").font(.system(size: 13, weight: .light)).foregroundStyle(Theme.accent)
            Text("Earn Shards by uncovering new ground (walking pays the most per mile), plus caches, gems, landmarks, the daily bounty, collections, quests and level-ups. Big items take weeks of exploring.")
                .font(.system(size: 12)).foregroundStyle(Theme.dim)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(18)
    }
}

/// Details for one item, with Buy or Equip.
struct ItemSheet: View {
    let item: ShopItem
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var game = GameStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var bought = 0

    var body: some View {
        let status = explorer.status(item, level: game.level)
        VStack(spacing: 16) {
            Capsule().fill(Theme.track).frame(width: 36, height: 4).padding(.top, 10)
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.ground)
                if item.kind == .map {
                    MapSwatch(style: FogStyle(rawValue: item.value) ?? .clouds)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    ItemPreview(item: item, size: 120)
                }
            }
            .frame(height: 170)
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            VStack(spacing: 6) {
                Caps(text: item.kind.single)
                Text(item.name).font(.system(size: 26, weight: .light)).foregroundStyle(Theme.text)
                Text(item.detail).font(.system(size: 14)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                if item.kind == .map, let e = SeasonEvent.current {
                    Text("Shows after the \(e.name) event ends on \(e.endText).")
                        .font(.system(size: 12)).foregroundStyle(Theme.teal).multilineTextAlignment(.center)
                }
            }
            Spacer(minLength: 0)
            action(status)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .sensoryFeedback(.success, trigger: bought)
    }

    @ViewBuilder private func action(_ status: Explorer.Status) -> some View {
        switch status {
        case .equipped:
            if item.kind == .title {
                LineButton(title: "Show my level title instead") { explorer.unequipTitle(); dismiss() }
            } else if item.kind == .companion {
                LineButton(title: "Leave at home") { explorer.unequipCompanion(); dismiss() }
            } else {
                Label("Equipped", systemImage: "checkmark").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.accent).frame(maxWidth: .infinity, minHeight: 52)
            }
        case .owned:
            GoldButton(title: "Equip") { explorer.equip(item); bought += 1; dismiss() }
        case .buy:
            GoldButton(title: "Buy for \(item.price.formatted()) Shards", symbol: "diamond.fill") {
                if explorer.buy(item, level: game.level) {
                    bought += 1
                    if item.kind != .boost { dismiss() }
                }
            }
        case .short(let n):
            VStack(spacing: 6) {
                Text("\(n.formatted()) more Shards needed").font(.system(size: 15)).foregroundStyle(Theme.text)
                Text("Head somewhere new. Walking earns the most.").font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        case .locked(let l):
            VStack(spacing: 6) {
                Label("Unlocks at Level \(l)", systemImage: "lock").font(.system(size: 15)).foregroundStyle(Theme.text)
                Text("You're Level \(game.level). Keep exploring to level up.").font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        case .notYours:
            Text("Another explorer's starter").font(.system(size: 15)).foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity, minHeight: 52)
        }
    }
}
