import SwiftUI
import MapKit

/// Makes a tall picture of your map with your stats, ready to post or send.
enum ShareCardMaker {
    enum Zoom: String, CaseIterable, Identifiable {
        case near, city, region
        var id: String { rawValue }
        var label: String {
            switch self {
            case .near: return "Nearby"
            case .city: return "City"
            case .region: return "Region"
            }
        }
        var meters: Double {
            switch self {
            case .near: return 3_000
            case .city: return 22_000
            case .region: return 220_000
            }
        }
    }

    static let size = CGSize(width: 360, height: 640)

    /// The map with your fog painted on top, as a picture.
    static func mapImage(center: CLLocationCoordinate2D, zoom: Zoom, style: FogStyle,
                         done: @escaping (UIImage?) -> Void) {
        mapImage(center: center, widthMeters: zoom.meters, size: size, scale: 3, style: style, done: done)
    }

    static func mapImage(center: CLLocationCoordinate2D, widthMeters: Double, size: CGSize, scale: CGFloat, style: FogStyle,
                         done: @escaping (UIImage?) -> Void) {
        let ppm = MKMapPointsPerMeterAtLatitude(center.latitude)
        let w = widthMeters * ppm
        let h = w * Double(size.height / size.width)
        let c = MKMapPoint(center)
        let rect = MKMapRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)

        let options = MKMapSnapshotter.Options()
        options.mapRect = rect
        options.size = size
        options.scale = scale
        options.traitCollection = UITraitCollection(userInterfaceStyle: style.lightMap ? .light : .dark)
        let config = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        config.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = config

        MKMapSnapshotter(options: options).start(with: .main) { snap, _ in
            guard let snap else { done(nil); return }
            let home: CLLocationCoordinate2D? = {
                let d = UserDefaults.standard
                guard d.bool(forKey: SettingKey.hideHome), d.object(forKey: SettingKey.homeLat) != nil else { return nil }
                return CLLocationCoordinate2D(latitude: d.double(forKey: SettingKey.homeLat), longitude: d.double(forKey: SettingKey.homeLon))
            }()
            let renderer = FogRenderer(overlay: FogOverlay(), style: style, hiddenHome: home)
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                snap.image.draw(at: .zero)
                let cg = ctx.cgContext
                cg.saveGState()
                let zoomScale = Double(size.width) / rect.width
                cg.scaleBy(x: zoomScale, y: zoomScale)
                cg.translateBy(x: -rect.minX, y: -rect.minY)
                renderer.draw(rect, zoomScale: MKZoomScale(zoomScale), in: cg)
                cg.restoreGState()
            }
            done(image)
        }
    }
}

/// The card itself.
struct ShareCardView: View {
    let map: UIImage
    let name: String
    let line: String
    let place: String
    let big: String
    let bigUnit: String
    let caption: String
    let stats: [(String, String)]

    var body: some View {
        ZStack {
            Image(uiImage: map).resizable().scaledToFill()
            LinearGradient(stops: [.init(color: Theme.ground.opacity(0.85), location: 0),
                                   .init(color: .clear, location: 0.16),
                                   .init(color: .clear, location: 0.48),
                                   .init(color: Theme.ground.opacity(0.92), location: 0.68),
                                   .init(color: Theme.ground, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("UNCHARTED").font(.system(size: 12, weight: .semibold)).tracking(3)
                    Spacer()
                    Text(Date().formatted(.dateTime.month(.wide).year())).font(.system(size: 11))
                        .foregroundStyle(Color(red: 0.85, green: 0.84, blue: 0.81))
                }
                Spacer()
                HStack(spacing: 12) {
                    AvatarView(size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(.system(size: 15))
                        Text(line.uppercased()).font(.system(size: 11, weight: .medium)).tracking(1.2).foregroundStyle(Theme.accent)
                    }
                }
                .padding(.bottom, 14)
                Text(place.uppercased()).font(.system(size: 11, weight: .medium)).tracking(1.6).foregroundStyle(Theme.dim)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(big).font(.system(size: 64, weight: .ultraLight)).tracking(-2.5)
                    Text(bigUnit).font(.system(size: 28, weight: .light)).foregroundStyle(Theme.dim)
                }
                .lineLimit(1).minimumScaleFactor(0.5)
                Text(caption).font(.system(size: 13)).foregroundStyle(Theme.dim)
                Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1).padding(.vertical, 14)
                HStack(alignment: .top) {
                    ForEach(stats.indices, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stats[i].0).font(.system(size: 20, weight: .light)).monospacedDigit()
                            Text(stats[i].1.uppercased()).font(.system(size: 10, weight: .medium)).tracking(1.2).foregroundStyle(Theme.dim)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .foregroundStyle(Theme.text)
            .padding(24)
        }
        .frame(width: ShareCardMaker.size.width, height: ShareCardMaker.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }
}

/// Preview, zoom choice and the share button.
struct ShareCardSheet: View {
    @ObservedObject private var explorer = Explorer.shared
    @ObservedObject private var game = GameStore.shared
    @AppStorage(SettingKey.fogStyle) private var styleRaw = FogStyle.clouds.rawValue
    @State private var zoom: ShareCardMaker.Zoom = .near
    @State private var card: UIImage?
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Share your map").font(.system(size: 20, weight: .light)).foregroundStyle(Theme.text)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.text)
                        .frame(width: 36, height: 36).panel(18)
                }
                .accessibilityLabel("Close")
            }
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.raised)
                if let card {
                    Image(uiImage: card).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .transition(.opacity)
                } else if failed {
                    Text("Turn on location to make your card.").font(.system(size: 14)).foregroundStyle(Theme.dim)
                } else {
                    ProgressView().tint(Theme.accent)
                }
            }
            .aspectRatio(ShareCardMaker.size.width / ShareCardMaker.size.height, contentMode: .fit)
            .frame(maxHeight: .infinity)
            Picker("Zoom", selection: $zoom) {
                ForEach(ShareCardMaker.Zoom.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            if let card {
                let image = Image(uiImage: card)
                ShareLink(item: image, preview: SharePreview("My Uncharted map", image: image)) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 14, weight: .semibold))
                        Text("Share").font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .goldGlass()
                }
            } else {
                Color.clear.frame(height: 52)
            }
        }
        .padding(20)
        .background(Theme.surface.ignoresSafeArea())
        .onAppear(perform: make)
        .onChange(of: zoom) { _, _ in make() }
    }

    private func make() {
        guard let center = Tracker.shared.location?.coordinate ?? lastTripPoint else { failed = true; return }
        withAnimation { card = nil }
        let style = FogStyle.shown(styleRaw)
        let chosen = zoom
        ShareCardMaker.mapImage(center: center, zoom: chosen, style: style) { map in
            Task { @MainActor in finish(map, chosen) }
        }
    }

    @MainActor private func finish(_ map: UIImage?, _ chosen: ShareCardMaker.Zoom) {
        do {
            guard chosen == zoom else { return }
            guard let map else { failed = true; return }
            let summary = PlaceBook.shared.summary()
            let current = PlaceBook.shared.current
            var place = "My world"
            var big = Units.area(FogStore.shared.totalKm2)
            var caption = "uncovered so far"
            var unit = ""
            if let p = current, let c = summary.cities.first(where: { $0.name == p.city }), let pct = c.percent {
                place = p.state.isEmpty ? p.city : "\(p.city), \(p.state)"
                big = Units.percent(pct).replacingOccurrences(of: "%", with: "")
                unit = "%"
                caption = "of the city uncovered"
            } else {
                let parts = big.components(separatedBy: " ")
                big = parts.first ?? big
                unit = parts.count > 1 ? parts[1] : ""
            }
            let area = Units.area(FogStore.shared.totalKm2).components(separatedBy: " ")
            let view = ShareCardView(map: map, name: explorer.displayName,
                                     line: "Level \(game.level) · \(explorer.titleText(level: game.level))",
                                     place: place, big: big, bigUnit: unit, caption: caption,
                                     stats: [(area.first ?? "0", "\(area.last ?? "") found"),
                                             ("\(summary.cities.count)", summary.cities.count == 1 ? "city" : "cities"),
                                             ("\(game.streak)", "day streak")])
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            withAnimation(.easeInOut(duration: 0.3)) { card = renderer.uiImage }
        }
    }

    private var lastTripPoint: CLLocationCoordinate2D? {
        TripStore.shared.trips.first?.coordinates.last
    }
}
