import SwiftUI
import PhotosUI
import MapKit

/// The Found tab: everything you've collected. Quests, badges, explored area, and places with photos.
struct FoundScreen: View {
    @ObservedObject private var book = CollectionBook.shared
    @ObservedObject private var tracker = Tracker.shared
    @State private var selected: Selection?
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var fog = FogStore.shared

    struct Selection: Identifiable {
        let setID: String
        let placeID: String
        var id: String { placeID }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(caps: "\(book.totalFound) place\(book.totalFound == 1 ? "" : "s") found", title: "Found")
                    QuestsCard()
                    HStack(spacing: 10) {
                        NavigationLink { BadgesScreen() } label: {
                            progressTile("seal", "Badges", "\(game.state.badges.count) of \(Badge.all.count)")
                        }
                        NavigationLink { ExploredScreen() } label: {
                            progressTile("globe.americas", "Explored", Units.area(fog.totalKm2))
                        }
                    }
                    .buttonStyle(.plain)
                    SectionLabel(text: "Places")
                    if book.sets.isEmpty {
                        EmptyState(symbol: "binoculars", title: book.searching ? "Looking around…" : "No collections yet",
                                   detail: tracker.hasAny ? "Uncharted gathers nearby parks, museums, coffee stops and more into sets to find. It needs an internet connection."
                                                          : "Allow location so Uncharted can find collections near you.")
                    }
                    if let err = book.lastError {
                        Text(err).font(.system(size: 13)).foregroundStyle(Theme.streak)
                    }
                    if !book.searching {
                        LineButton(title: "Look for collections here") { book.searchHere() }
                    } else {
                        HStack(spacing: 8) { ProgressView().tint(Theme.accent); Text("Searching nearby…").font(.system(size: 13)).foregroundStyle(Theme.dim) }
                    }
                    if !book.sets.isEmpty {
                        if !book.recent.isEmpty {
                            SectionLabel(text: "Recently found")
                            ScrollView(.horizontal) {
                                HStack(spacing: 10) {
                                    ForEach(book.recent.prefix(12), id: \.1.id) { pair in
                                        Button { selected = Selection(setID: pair.0.id, placeID: pair.1.id) } label: { foundCard(pair.0, pair.1) }
                                            .buttonStyle(.plain)
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                            .padding(.horizontal, -20)
                            .contentMargins(.horizontal, 20, for: .scrollContent)
                        }
                        SectionLabel(text: "Collections")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                            ForEach(book.sets) { s in
                                NavigationLink { SetDetail(setID: s.id, selected: $selected) } label: { setTile(s) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .background(AmbientBackground())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selected) { sel in
                FoundPlaceView(setID: sel.setID, placeID: sel.placeID)
                    .presentationDetents([.large])
                    .presentationBackground { AmbientBackground() }
                    .presentationCornerRadius(30)
            }
        }
    }

    private func progressTile(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 10) {
            Emblem(symbol: symbol, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Theme.title(15)).foregroundStyle(Theme.text)
                Text(detail).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .panel(16)
        .contentShape(Rectangle())
    }

    private func foundCard(_ s: CollectionBook.PlaceSet, _ p: CollectionBook.Place) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PlacePhoto(place: p, symbol: s.category.symbol)
                .frame(width: 150, height: 100)
                .clipped()
            VStack(alignment: .leading, spacing: 2) {
                Text(p.name).font(.system(size: 13)).foregroundStyle(Theme.text).lineLimit(1)
                Text("Found \(p.found?.formatted(.dateTime.month(.abbreviated).day()) ?? "")").font(.system(size: 11)).foregroundStyle(Theme.dim)
            }
            .padding(10)
        }
        .frame(width: 150)
        .panel(18)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func setTile(_ s: CollectionBook.PlaceSet) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Emblem(symbol: s.category.symbol, lit: true, size: 34)
                Spacer()
                Text("\(s.foundCount) of \(s.places.count)").font(.system(size: 12)).foregroundStyle(Theme.dim).monospacedDigit()
            }
            Text(s.title).font(.system(size: 15)).foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Bar(value: Double(s.foundCount) / Double(max(1, s.places.count)),
                color: s.foundCount == s.places.count ? Theme.gold : Theme.accent)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .panel(20)
        .accessibilityElement(children: .combine)
    }
}

/// A saved photo of a place, or a calm placeholder while it loads.
struct PlacePhoto: View {
    let place: CollectionBook.Place
    let symbol: String
    @ObservedObject private var book = CollectionBook.shared
    var body: some View {
        if let img = book.photo(place) {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Theme.accentDeep, Theme.ground], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: symbol).font(Theme.title(22)).foregroundStyle(Theme.accent.opacity(0.7))
            }
        }
    }
}

/// Every place in one set: found ones with photos, the rest still to find.
struct SetDetail: View {
    let setID: String
    @Binding var selected: FoundScreen.Selection?
    @ObservedObject private var book = CollectionBook.shared
    @ObservedObject private var tracker = Tracker.shared

    var body: some View {
        ScrollView {
            if let s = book.sets.first(where: { $0.id == setID }) {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(caps: "\(s.foundCount) of \(s.places.count) found", title: s.title)
                    HStack(spacing: 8) {
                        ForEach(Array(s.tiers.enumerated()), id: \.offset) { i, t in
                            let got = i < s.paidTiers
                            VStack(spacing: 4) {
                                Image(systemName: got ? "star.fill" : "star").foregroundStyle(got ? Theme.gold : Theme.dim)
                                Text(t.count == s.places.count ? "All \(t.count)" : "\(t.count)").font(.system(size: 12)).foregroundStyle(Theme.text)
                                HStack(spacing: 2) { ShardMark(size: 7); Text("\(t.reward)").font(.system(size: 11)) }
                                    .foregroundStyle(got ? Theme.dim : Theme.gold)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .panel(16)
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(s.places.enumerated()), id: \.element.id) { i, p in
                            Button {
                                if p.found != nil { selected = FoundScreen.Selection(setID: s.id, placeID: p.id) }
                            } label: { row(s, p) }
                            .buttonStyle(.plain)
                            if i < s.places.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 76) }
                        }
                    }
                    .panel()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(AmbientBackground())
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    private func row(_ s: CollectionBook.PlaceSet, _ p: CollectionBook.Place) -> some View {
        HStack(spacing: 12) {
            Group {
                if p.found != nil {
                    PlacePhoto(place: p, symbol: s.category.symbol)
                } else {
                    ZStack {
                        Theme.raised
                        Image(systemName: "questionmark").font(.system(size: 14, weight: .light)).foregroundStyle(Theme.dim)
                    }
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name).font(.system(size: 15)).foregroundStyle(p.found != nil ? Theme.text : Theme.dim).lineLimit(1)
                if let d = p.found {
                    Text("Found \(d.formatted(date: .abbreviated, time: .omitted))").font(.system(size: 12)).foregroundStyle(Theme.teal)
                } else if let here = tracker.location?.coordinate {
                    Text("\(Units.distance(p.coordinate.distance(to: here))) away").font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
            }
            Spacer()
            if p.found != nil { Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Theme.dim.opacity(0.6)) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// One found place: its photo, when you found it, and the set's rewards.
struct FoundPlaceView: View {
    let setID: String
    let placeID: String
    @ObservedObject private var book = CollectionBook.shared
    @State private var pick: PhotosPickerItem?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let s = book.sets.first(where: { $0.id == setID }), let p = s.places.first(where: { $0.id == placeID }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        PlacePhoto(place: p, symbol: s.category.symbol)
                            .frame(height: 320).frame(maxWidth: .infinity).clipped()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text)
                                .frame(width: 36, height: 36).glassCard(18)
                        }
                        .padding(16)
                        .accessibilityLabel("Close")
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        Caps(text: "\(s.title) · \(s.foundCount) of \(s.places.count)", color: Theme.teal)
                        Text(p.name).font(Theme.title(28)).tracking(-0.6).foregroundStyle(Theme.text)
                        if let d = p.found {
                            let how = TravelMode(rawValue: p.mode ?? "")?.shortLabel.lowercased() ?? "on foot"
                            Text("Found \(d.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())) · \(how)")
                                .font(.system(size: 13)).foregroundStyle(Theme.dim)
                        }
                        HStack(spacing: 10) {
                            StatTile(title: "XP", value: "+150")
                            StatTile(title: "Shards", value: "+40")
                        }
                        PhotosPicker(selection: $pick, matching: .images) {
                            HStack(spacing: 8) {
                                Image(systemName: "photo").font(.system(size: 14))
                                Text("Use my own photo instead").font(.system(size: 15, weight: .medium))
                            }
                            .foregroundStyle(Theme.text)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .clearGlass()
                        }
                        .buttonStyle(.plain)
                        Text("The picture is Apple's street-level view of the place (or a satellite view), saved on this iPhone when you found it.")
                            .font(.system(size: 12)).foregroundStyle(Theme.dim)
                    }
                    .padding(22)
                }
            }
            .ignoresSafeArea(edges: .top)
            .onChange(of: pick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        await MainActor.run { book.setPhoto(img, for: p) }
                    }
                }
            }
        }
    }
}
