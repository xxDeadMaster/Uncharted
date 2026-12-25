import SwiftUI

/// First launch: pick one of three maps and one of three markers. They're yours for good.
struct ExplorerPickView: View {
    var showsHeader = true
    var done: () -> Void
    @State private var map = Catalog.starterMaps[0]
    @State private var marker = Catalog.starterMarkers[0]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Caps(text: "Your explorer", color: Theme.accent)
                    Text("Choose how you\nsee the world.")
                        .font(.system(size: 34, weight: .light)).tracking(-1)
                        .foregroundStyle(Theme.text)
                    Caps(text: "Map").padding(.top, 8)
                    HStack(spacing: 10) {
                        ForEach(Catalog.starterMaps) { item in
                            choice(item, selected: item == map) { map = item }
                        }
                    }
                    Caps(text: "Marker").padding(.top, 8)
                    HStack(spacing: 10) {
                        ForEach(Catalog.starterMarkers) { item in
                            choice(item, selected: item == marker) { marker = item }
                        }
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock").font(.system(size: 13)).foregroundStyle(Theme.accent)
                        Text("Your starter picks are yours for good and can't be swapped for the other two. Unlock more maps and markers in the Shop as you explore.")
                            .font(.system(size: 13)).foregroundStyle(Theme.dim)
                    }
                    .padding(14)
                    .panel(18)
                    .padding(.top, 6)
                }
                .padding(.top, showsHeader ? 0 : 24)
            }
            .scrollIndicators(.hidden)
            GoldButton(title: "Begin with \(map.name) & \(marker.name)") {
                Explorer.shared.pickStarters(map: map.id, marker: marker.id)
                done()
            }
            .padding(.top, 12)
        }
        .sensoryFeedback(.selection, trigger: map)
        .sensoryFeedback(.selection, trigger: marker)
        .onAppear {
            // Existing explorers start with the map style they were already using.
            let raw = UserDefaults.standard.string(forKey: SettingKey.fogStyle) ?? ""
            if let m = Catalog.starterMaps.first(where: { $0.value == raw }) { map = m }
        }
    }

    private func choice(_ item: ShopItem, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Group {
                    if item.kind == .map {
                        MapSwatch(style: FogStyle(rawValue: item.value) ?? .clouds)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        ItemPreview(item: item, size: 56)
                    }
                }
                .frame(height: 84)
                .frame(maxWidth: .infinity)
                Text(item.name).font(.system(size: 13)).foregroundStyle(selected ? Theme.accent : Theme.text).lineLimit(1)
            }
            .padding(8)
            .panel(18)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(selected ? Theme.accent : Theme.hairline.opacity(0), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// For explorers who installed before starter picks existed.
struct ExplorerPickCover: View {
    var done: () -> Void
    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            SmokeBackdrop().ignoresSafeArea().opacity(0.7)
            ExplorerPickView(showsHeader: false, done: done)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
    }
}
