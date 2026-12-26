import SwiftUI
import PhotosUI

/// You: photo, frame, name and title, what you've equipped, and the way into Badges, Explored and Settings.
struct ProfileScreen: View {
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var fog = FogStore.shared
    @State private var photo: PhotosPickerItem?
    @State private var editingName = false
    @State private var nameDraft = ""
    @State private var locker: ItemKind?
    @State private var sharing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Caps(text: "Profile")
                        Spacer()
                        NavigationLink { SettingsScreen() } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .light))
                                .foregroundStyle(Theme.text)
                                .frame(width: 44, height: 44)
                                .panel(22)
                        }
                        .accessibilityLabel("Settings")
                    }
                    .padding(.top, 8)
                    identity
                    statsRow
                    QuestsCard()
                    SectionLabel(text: "Equipped", trailing: "Tap to change")
                    equippedList
                    GoldButton(title: "Share my map", symbol: "square.and.arrow.up") { sharing = true }
                    SectionLabel(text: "Progress")
                    VStack(spacing: 0) {
                        NavigationLink { BadgesScreen() } label: {
                            linkRow("seal", "Badges", "\(game.state.badges.count) of \(Badge.all.count)")
                        }
                        Divider().overlay(Theme.hairline).padding(.leading, 62)
                        NavigationLink { ExploredScreen() } label: {
                            linkRow("globe.americas", "Explored", Units.area(fog.totalKm2))
                        }

                    }
                    .buttonStyle(.plain)
                    .panel()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .background(AmbientBackground())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $locker) { kind in
                LockerSheet(kind: kind)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.surface)
                    .presentationCornerRadius(30)
            }
            .fullScreenCover(isPresented: $sharing) { ShareCardSheet() }
            .alert("Your name", isPresented: $editingName) {
                TextField("Explorer", text: $nameDraft)
                Button("Save") { explorer.setName(nameDraft) }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        await MainActor.run { explorer.setAvatar(img) }
                    }
                }
            }
        }
    }

    private var identity: some View {
        VStack(spacing: 10) {
            PhotosPicker(selection: $photo, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(size: 116)
                    Image(systemName: "camera.fill").font(.system(size: 11))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.accent))
                        .overlay(Circle().strokeBorder(Theme.ground, lineWidth: 2))
                }
            }
            .accessibilityLabel("Change profile photo")
            Button { nameDraft = explorer.state.name; editingName = true } label: {
                HStack(spacing: 6) {
                    Text(explorer.displayName).font(.system(size: 26, weight: .light)).tracking(-0.5)
                    Image(systemName: "pencil").font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                .foregroundStyle(Theme.text)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Name: \(explorer.displayName). Edit")
            Button { locker = .title } label: {
                Text(explorer.titleText(level: game.level).uppercased())
                    .font(.system(size: 11, weight: .semibold)).tracking(1.4)
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Title: \(explorer.titleText(level: game.level)). Change")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private var statsRow: some View {
        let area = Units.area(fog.totalKm2).components(separatedBy: " ")
        return HStack(spacing: 0) {
            stat("\(game.level)", "Level")
            Rectangle().fill(Theme.hairline).frame(width: 1, height: 34)
            stat(area.first ?? "0", "\(area.last ?? "") found")
            Rectangle().fill(Theme.hairline).frame(width: 1, height: 34)
            stat(explorer.state.shards.formatted(), "Shards")
        }
        .padding(.vertical, 14)
        .panel()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(Theme.number(24)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Caps(text: label)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var equippedList: some View {
        let kinds: [ItemKind] = [.map, .marker, .trail, .effect, .companion, .frame, .icon]
        return VStack(spacing: 0) {
            ForEach(Array(kinds.enumerated()), id: \.element) { i, kind in
                Button { locker = kind } label: {
                    HStack(spacing: 12) {
                        Group {
                            if let item = explorer.equipped(kind) { ItemPreview(item: item, size: 38) }
                            else { Color.clear }
                        }
                        .frame(width: 38, height: 38)
                        Text(kind.single).font(.system(size: 15)).foregroundStyle(Theme.text)
                        Spacer()
                        Text(equippedName(kind)).font(.system(size: 14)).foregroundStyle(Theme.dim)
                        Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.dim.opacity(0.6))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if i < kinds.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 66) }
            }
        }
        .panel()
    }

    private func equippedName(_ kind: ItemKind) -> String {
        guard let item = explorer.equipped(kind) else { return "None" }
        return item.starter ? "\(item.name) · starter" : item.name
    }

    private func linkRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Emblem(symbol: symbol, size: 34)
            Text(title).font(.system(size: 15)).foregroundStyle(Theme.text)
            Spacer()
            Text(detail).font(.system(size: 14)).foregroundStyle(Theme.dim)
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.dim.opacity(0.6))
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// Everything you own of one kind, to switch between.
struct LockerSheet: View {
    let kind: ItemKind
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var game = GameStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let owned = Catalog.items(kind).filter(explorer.owns)
        let notYet = Catalog.items(kind).filter { !explorer.owns($0) && !$0.starter }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Capsule().fill(Theme.track).frame(width: 36, height: 4).frame(maxWidth: .infinity).padding(.top, 10)
                Text("Your \(kind.label.lowercased())").font(.system(size: 24, weight: .light)).foregroundStyle(Theme.text)
                if kind == .title {
                    titleRow(nil, owned: true)
                }
                if owned.isEmpty && kind == .title {
                    Text("Buy titles in the Shop to show them under your name.").font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                if kind == .companion {
                    if owned.isEmpty {
                        Text("Pets come from the Shop. One follows your marker around the map.").font(.system(size: 13)).foregroundStyle(Theme.dim)
                    } else {
                        Button { explorer.unequipCompanion(); dismiss() } label: {
                            HStack {
                                Text("No pet").font(.system(size: 15)).foregroundStyle(Theme.text)
                                Spacer()
                                if explorer.equipped(.companion) == nil { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                            }
                            .padding(16).panel(18)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if kind == .title {
                    ForEach(owned) { titleRow($0, owned: true) }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                        ForEach(owned) { item in
                            let on = explorer.isEquipped(item)
                            Button { explorer.equip(item); dismiss() } label: {
                                VStack(spacing: 8) {
                                    ItemPreview(item: item, size: 58)
                                        .frame(width: 70, height: 62)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    Text(item.name).font(.system(size: 12)).foregroundStyle(on ? Theme.accent : Theme.text).lineLimit(1)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .panel(18)
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(on ? Theme.accent.opacity(0.7) : .clear, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                if notYet > 0 {
                    Text("\(notYet) more in the Shop.").font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                if kind == .map || kind == .marker {
                    Text("Your starter \(kind == .map ? "map" : "marker") is yours for good. Others come from the Shop.")
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private func titleRow(_ item: ShopItem?, owned: Bool) -> some View {
        let on = item == nil ? explorer.equipped(.title) == nil : explorer.isEquipped(item!)
        let text = item?.name ?? "\(game.title(for: game.level)) (level title)"
        return Button {
            if let item { explorer.equip(item) } else { explorer.unequipTitle() }
            dismiss()
        } label: {
            HStack {
                Text(text).font(.system(size: 15)).foregroundStyle(Theme.text)
                Spacer()
                if on { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
            }
            .padding(16)
            .panel(18)
        }
        .buttonStyle(.plain)
    }
}
