import SwiftUI
import MapKit
import Photos

struct TripsScreen: View {
    @ObservedObject private var store = TripStore.shared
    @State private var showReplay = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ScreenHeader(caps: "\(store.trips.count) saved", title: "Trips")
                    Text("Every outing is saved here on its own: your route, how far you went, how you travelled and how much new ground you uncovered. A trip ends once you've stayed put for 5 minutes. Tap one to see it on a map with your photos.")
                        .font(.system(size: 13)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    replayCard
                    if let a = store.active {
                        SectionLabel(text: "Now", trailing: "Recording")
                        tripRow(a, live: true).panel()
                    }
                    if store.trips.isEmpty && store.active == nil {
                        EmptyState(symbol: "point.topleft.down.to.point.bottomright.curvepath",
                                   title: "No trips yet",
                                   detail: "Walks, drives and flights are saved here on their own, with the photos you took along the way.")
                    }
                    ForEach(groups) { g in
                        SectionLabel(text: g.title)
                        VStack(spacing: 0) {
                            ForEach(Array(g.trips.enumerated()), id: \.element.id) { i, t in
                                NavigationLink { TripDetail(trip: t) } label: { tripRow(t, live: false) }
                                    .buttonStyle(.plain)
                                if i < g.trips.count - 1 { Divider().overlay(Theme.hairline).padding(.leading, 74) }
                            }
                        }
                        .panel()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 100)
            }
            .scrollIndicators(.hidden)
            .background(AmbientBackground())
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showReplay) { ReplayView() }
        }
    }

    struct TripGroup: Identifiable {
        var id: String { title }
        let title: String
        var trips: [Trip]
    }

    private var groups: [TripGroup] {
        let cal = Calendar.current
        var out: [TripGroup] = []
        for t in store.trips {
            let title: String
            if cal.isDate(t.start, equalTo: Date(), toGranularity: .weekOfYear) { title = "This week" }
            else { title = t.start.formatted(.dateTime.month(.wide).year()) }
            if let i = out.firstIndex(where: { $0.title == title }) { out[i].trips.append(t) }
            else { out.append(TripGroup(title: title, trips: [t])) }
        }
        return out
    }

    private var replayCard: some View {
        Button { showReplay = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "play.fill")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.accent, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("Replay your map").font(.system(size: 16)).foregroundStyle(Theme.text)
                    Text("Watch the fog clear, day by day").font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .light)).foregroundStyle(Theme.dim)
            }
            .padding(16)
            .panel()
        }
        .buttonStyle(.plain)
    }

    private func tripRow(_ t: Trip, live: Bool) -> some View {
        HStack(spacing: 14) {
            Emblem(symbol: t.mainMode.symbol, lit: true, size: 44, tint: live ? t.mainMode.color : t.mainMode.color.opacity(0.85))
            VStack(alignment: .leading, spacing: 3) {
                Text(live ? "\(t.mainMode.label) now" : t.title).font(.system(size: 15)).foregroundStyle(Theme.text).lineLimit(1)
                Text("\(t.start.formatted(.dateTime.month(.abbreviated).day())) · \(Units.distance(t.totalMeters)) · \(duration(t))")
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
            }
            Spacer()
            Text("+\(Units.area(t.newKm2))").font(.system(size: 13, weight: .light)).monospacedDigit().foregroundStyle(t.mainMode.color)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func duration(_ t: Trip) -> String {
        let m = Int(t.end.timeIntervalSince(t.start) / 60)
        return m >= 60 ? "\(m / 60) h \(m % 60) m" : "\(max(1, m)) m"
    }
}

/// One trip: its route on a map, numbers, and the photos you took during it.
struct TripDetail: View {
    let trip: Trip
    @State private var photos: [UIImage] = []
    @State private var photoAccess = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Map(initialPosition: .rect(routeRect)) {
                    MapPolyline(coordinates: trip.coordinates).stroke(trip.mainMode.color, lineWidth: 3)
                    if let s = trip.coordinates.first { Marker("Start", systemImage: "circle.fill", coordinate: s).tint(Theme.dim) }
                    if let e = trip.coordinates.last { Marker("End", systemImage: "flag.checkered", coordinate: e).tint(Theme.accent) }
                }
                .mapStyle(.standard(emphasis: .muted))
                .environment(\.colorScheme, .dark)
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                    StatTile(title: "Distance", value: Units.distance(trip.totalMeters))
                    StatTile(title: "New area", value: Units.area(trip.newKm2))
                    StatTile(title: "Started", value: trip.start.formatted(date: .omitted, time: .shortened))
                    StatTile(title: "Ended", value: trip.end.formatted(date: .omitted, time: .shortened))
                }

                SectionLabel(text: "Photos from this trip")
                photoSection

                Button(role: .destructive) { confirmDelete = true } label: {
                    Text("Delete trip").font(.system(size: 15)).foregroundStyle(Theme.danger).frame(maxWidth: .infinity, minHeight: 44)
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
        .background(AmbientBackground())
        .navigationTitle(trip.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadPhotos() }
        .confirmationDialog("Delete this trip? The fog you cleared stays cleared.", isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Delete trip", role: .destructive) {
                TripStore.shared.delete(trip)
                dismiss()
            }
        }
    }

    @ViewBuilder private var photoSection: some View {
        if photoAccess == .authorized || photoAccess == .limited {
            if photos.isEmpty {
                Text("No photos taken during this trip.").font(.system(size: 14)).foregroundStyle(Theme.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(photos.indices, id: \.self) { i in
                        Image(uiImage: photos[i]).resizable().scaledToFill()
                            .frame(height: 104).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel("Trip photo \(i + 1)")
                    }
                }
            }
        } else {
            Button {
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { s in
                    DispatchQueue.main.async { photoAccess = s; loadPhotos() }
                }
            } label: {
                Label("Show photos from your trips", systemImage: "photo.on.rectangle")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
            }
        }
    }

    private var routeRect: MKMapRect {
        let pts = trip.coordinates.map(MKMapPoint.init)
        guard let first = pts.first else { return MKMapRect.world }
        var r = MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))
        for p in pts { r = r.union(MKMapRect(origin: p, size: MKMapSize(width: 0, height: 0))) }
        let pad = max(r.width, r.height, 3000) * 0.25
        return r.insetBy(dx: -pad, dy: -pad)
    }

    private func loadPhotos() {
        guard photoAccess == .authorized || photoAccess == .limited else { return }
        let opts = PHFetchOptions()
        opts.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate <= %@",
                                     trip.start as NSDate, trip.end.addingTimeInterval(60) as NSDate)
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        opts.fetchLimit = 30
        let assets = PHAsset.fetchAssets(with: .image, options: opts)
        var images: [UIImage] = []
        let manager = PHImageManager.default()
        let req = PHImageRequestOptions()
        req.isSynchronous = false
        req.deliveryMode = .highQualityFormat
        req.isNetworkAccessAllowed = true
        let group = DispatchGroup()
        assets.enumerateObjects { asset, _, _ in
            group.enter()
            manager.requestImage(for: asset, targetSize: CGSize(width: 300, height: 300), contentMode: .aspectFill,
                                 options: req) { img, _ in
                if let img { images.append(img) }
                group.leave()
            }
        }
        group.notify(queue: .main) { photos = images }
    }
}

/// Watch the fog clear over time.
struct ReplayView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingKey.fogStyle) private var styleRaw = FogStyle.clouds.rawValue
    @AppStorage(SettingKey.hideHome) private var hideHome = false
    @State private var range = 0
    @State private var day = 0
    @State private var playing = false
    @State private var days: [Int] = []
    @State private var timer: Timer?

    private var bounds: (Int, Int) {
        let today = Geo.dayNumber()
        let first = days.first ?? today
        switch range {
        case 0: return (max(first, today - 30), today)
        case 1: return (max(first, today - 365), today)
        default: return (first, today)
        }
    }

    private var home: CLLocationCoordinate2D? {
        let d = UserDefaults.standard
        guard hideHome, d.object(forKey: SettingKey.homeLat) != nil else { return nil }
        return CLLocationCoordinate2D(latitude: d.double(forKey: SettingKey.homeLat), longitude: d.double(forKey: SettingKey.homeLon))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            FogMapView(style: FogStyle.shown(styleRaw), showsUser: false, cutoffDay: day,
                       hiddenHome: home, initialRegion: startRegion)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                Picker("Range", selection: $range) {
                    Text("Month").tag(0)
                    Text("Year").tag(1)
                    Text("All time").tag(2)
                }
                .pickerStyle(.segmented)
                HStack(spacing: 14) {
                    Button { playing ? stop() : play() } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 48, height: 48)
                            .background(Theme.accent, in: Circle())
                    }
                    .accessibilityLabel(playing ? "Pause" : "Play")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Geo.date(ofDay: day).formatted(date: .abbreviated, time: .omitted))
                            .font(.system(size: 20, weight: .light)).monospacedDigit().foregroundStyle(Theme.text)
                            .contentTransition(.numericText())
                        Slider(value: Binding(get: { Double(day) }, set: { day = Int($0) }),
                               in: Double(bounds.0)...Double(max(bounds.0 + 1, bounds.1)), step: 1)
                    }
                }
            }
            .padding(18)
            .glassCard(26)
            .padding(16)
        }
        .overlay(alignment: .topLeading) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .light)).foregroundStyle(Theme.text)
                    .frame(width: 44, height: 44).glassCard(22, interactive: true)
            }
            .accessibilityLabel("Close replay")
            .padding(.leading, 16).padding(.top, 8)
        }
        .onAppear {
            days = FogStore.shared.days().sorted()
            day = bounds.0
            play()
        }
        .onChange(of: range) { _, _ in stop(); day = bounds.0; play() }
        .onDisappear { stop() }
    }

    private var startRegion: MKCoordinateRegion {
        if let c = Tracker.shared.location?.coordinate {
            return MKCoordinateRegion(center: c, latitudinalMeters: 12_000, longitudinalMeters: 12_000)
        }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 39, longitude: -96),
                                  span: MKCoordinateSpan(latitudeDelta: 30, longitudeDelta: 30))
    }

    private func play() {
        timer?.invalidate()
        if day >= bounds.1 { day = bounds.0 }
        playing = true
        let total = max(1, bounds.1 - bounds.0)
        let interval = min(0.4, max(0.03, 10.0 / Double(total)))
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            if day >= bounds.1 { stop() } else { day += 1 }
        }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        playing = false
    }
}
