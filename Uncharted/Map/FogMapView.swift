import SwiftUI
import MapKit

final class TreasureAnnotation: NSObject, MKAnnotation {
    let treasure: Treasure
    var coordinate: CLLocationCoordinate2D { treasure.coordinate }
    var title: String? { treasure.title }
    init(_ t: Treasure) { treasure = t }
}

/// The map with fog on top. Used on the main screen and, with `cutoffDay`, for replays.
struct FogMapView: UIViewRepresentable {
    var style: FogStyle
    var showsUser = true
    var treasures: [Treasure] = []
    var cutoffDay: Int? = nil
    var hiddenHome: CLLocationCoordinate2D? = nil
    /// Bump to move the map back to your location.
    var recenter = 0
    /// For replays: show this area at the start.
    var initialRegion: MKCoordinateRegion? = nil
    /// Your marker, its effect, and the trail behind you.
    var marker: ShopItem? = nil
    var effect: String = "pulse"
    var companion: ShopItem? = nil
    var trail: String = "gold"
    var trailPoints: [CLLocationCoordinate2D] = []
    var course: Double = -1
    var mapType: MapType = .standard
    var night = false

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.preferredConfiguration = Self.configuration(mapType)
        context.coordinator.mapType = mapType
        map.showsCompass = false
        map.showsScale = false
        map.showsUserLocation = showsUser
        map.isPitchEnabled = false
        map.tintColor = TreasureIcon.accent
        map.overrideUserInterfaceStyle = (style.lightMap && !night) ? .light : .dark
        context.coordinator.night = night
        context.coordinator.install(on: map, style: style, cutoff: cutoffDay, home: hiddenHome)
        if let region = initialRegion {
            map.setRegion(region, animated: false)
        } else if showsUser {
            map.setUserTrackingMode(.follow, animated: false)
        }
        context.coordinator.observe(map)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        if c.style != style || c.night != night {
            c.night = night
            map.overrideUserInterfaceStyle = (style.lightMap && !night) ? .light : .dark
            c.install(on: map, style: style, cutoff: cutoffDay, home: hiddenHome)
        }
        if c.mapType != mapType {
            c.mapType = mapType
            map.preferredConfiguration = Self.configuration(mapType)
        }
        c.marker = marker
        c.effect = effect
        c.companion = companion
        c.updateUserView(on: map, course: course)
        c.syncTrail(trailPoints, style: trail, on: map)
        if c.renderer?.cutoffDay != cutoffDay {
            c.renderer?.cutoffDay = cutoffDay
            c.renderer?.setNeedsDisplay()
        }
        if recenter != c.recenter {
            c.recenter = recenter
            map.setUserTrackingMode(.follow, animated: true)
        }
        c.sync(treasures, on: map)
    }

    static func configuration(_ type: MapType) -> MKMapConfiguration {
        switch type {
        case .satellite:
            return MKImageryMapConfiguration(elevationStyle: .flat)
        case .hybrid:
            let c = MKHybridMapConfiguration(elevationStyle: .flat)
            c.pointOfInterestFilter = .excludingAll
            return c
        case .standard:
            let c = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
            c.pointOfInterestFilter = .excludingAll
            return c
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var mapType: MapType = .standard
        var style: FogStyle?
        var night = false
        var renderer: FogRenderer?
        var recenter = 0
        var marker: ShopItem?
        var effect = "pulse"
        var companion: ShopItem?
        private var shownMarker: String?
        private var shownEffect: String?
        private var shownCompanion: String?
        private var trailLine: MKPolyline?
        private var trailStyle = ""
        private var trailCount = -1
        private var overlay: FogOverlay?
        private var home: CLLocationCoordinate2D?
        private var shown: [String: TreasureAnnotation] = [:]
        private var token: NSObjectProtocol?

        func install(on map: MKMapView, style: FogStyle, cutoff: Int?, home: CLLocationCoordinate2D?) {
            if let o = overlay { map.removeOverlay(o) }
            self.style = style
            self.home = home
            let o = FogOverlay()
            overlay = o
            renderer = FogRenderer(overlay: o, style: style, hiddenHome: home)
            renderer?.cutoffDay = cutoff
            renderer?.night = night
            map.insertOverlay(o, at: 0, level: .aboveLabels)
        }

        /// Redraws the trail when it grows or its look changes. It sits above the fog.
        func syncTrail(_ points: [CLLocationCoordinate2D], style: String, on map: MKMapView) {
            guard points.count != trailCount || style != trailStyle else { return }
            trailCount = points.count
            trailStyle = style
            if let t = trailLine { map.removeOverlay(t) }
            trailLine = nil
            guard points.count >= 2 else { return }
            let line = MKPolyline(coordinates: points, count: points.count)
            trailLine = line
            map.addOverlay(line, level: .aboveLabels)
        }

        func updateUserView(on map: MKMapView, course: Double) {
            guard let view = map.view(for: map.userLocation) as? ExplorerMarkerView else { return }
            if shownMarker != marker?.id || shownEffect != effect || shownCompanion != companion?.id {
                shownMarker = marker?.id
                shownEffect = effect
                shownCompanion = companion?.id
                view.configure(marker: marker, effect: effect, companion: companion)
            }
            view.setNight(night)
            view.point(course: course, mapHeading: map.camera.heading)
        }

        func observe(_ map: MKMapView) {
            token = NotificationCenter.default.addObserver(forName: .fogChanged, object: nil, queue: .main) { [weak self] _ in
                self?.renderer?.setNeedsDisplay()
            }
        }

        deinit {
            if let token { NotificationCenter.default.removeObserver(token) }
        }

        func sync(_ treasures: [Treasure], on map: MKMapView) {
            let ids = Set(treasures.map(\.id))
            for (id, a) in shown where !ids.contains(id) {
                map.removeAnnotation(a)
                shown[id] = nil
            }
            for t in treasures where shown[t.id] == nil {
                let a = TreasureAnnotation(t)
                shown[t.id] = a
                map.addAnnotation(a)
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let r = renderer, overlay === self.overlay { return r }
            if let line = overlay as? MKPolyline { return TrailStyle.renderer(for: line, style: trailStyle) }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                let id = "explorer"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? ExplorerMarkerView)
                    ?? ExplorerMarkerView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.configure(marker: marker, effect: effect, companion: companion)
                shownMarker = marker?.id
                shownEffect = effect
                shownCompanion = companion?.id
                return view
            }
            guard let t = annotation as? TreasureAnnotation else { return nil }
            let id = "treasure"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.image = TreasureIcon.image(for: t.treasure.kind)
            view.canShowCallout = true
            view.displayPriority = .required
            view.zPriority = .max
            return view
        }
    }
}

/// Map markers: a dark glass disc with a hairline gold ring and a thin gold symbol.
enum TreasureIcon {
    // Field Journal inks for things drawn on the map.
    static let gold = UIColor(red: 0.42, green: 0.32, blue: 0.20, alpha: 1)      // brown ink
    static let accent = UIColor(red: 0.710, green: 0.314, blue: 0.180, alpha: 1) // rust
    static let teal = UIColor(red: 0.243, green: 0.420, blue: 0.282, alpha: 1)   // forest green

    static func image(for kind: Treasure.Kind) -> UIImage {
        let size = CGSize(width: 44, height: 44)
        if let art = UIImage(named: "treasure-\(kind.rawValue)") {
            return UIGraphicsImageRenderer(size: size).image { _ in art.draw(in: CGRect(origin: .zero, size: size)) }
        }
        return UIGraphicsImageRenderer(size: size).image { _ in
            let outer = CGRect(origin: .zero, size: size)
            gold.withAlphaComponent(0.14).setFill()
            UIBezierPath(ovalIn: outer).fill()
            let disc = outer.insetBy(dx: 7, dy: 7)
            UIColor(red: 0.06, green: 0.065, blue: 0.08, alpha: 0.92).setFill()
            UIBezierPath(ovalIn: disc).fill()
            gold.withAlphaComponent(0.8).setStroke()
            let ring = UIBezierPath(ovalIn: disc.insetBy(dx: 0.5, dy: 0.5))
            ring.lineWidth = 1
            ring.stroke()
            let cfg = UIImage.SymbolConfiguration(pointSize: 12, weight: .light)
            if let sym = UIImage(systemName: kind.symbol, withConfiguration: cfg)?
                .withTintColor(gold, renderingMode: .alwaysOriginal) {
                let s = sym.size
                sym.draw(in: CGRect(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2, width: s.width, height: s.height))
            }
        }
    }
}
