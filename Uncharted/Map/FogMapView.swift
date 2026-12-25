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
    var trail: String = "gold"
    var trailPoints: [CLLocationCoordinate2D] = []
    var course: Double = -1
    var mapType: MapType = .standard
    /// The zone you're in, outlined.
    var zone: MKMapRect? = nil
    /// Every zone you've touched, colored by medal (when "Show my zones" is on).
    var allZones: [Zone] = []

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
        map.overrideUserInterfaceStyle = style.lightMap ? .light : .dark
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
        if c.style != style {
            map.overrideUserInterfaceStyle = style.lightMap ? .light : .dark
            c.install(on: map, style: style, cutoff: cutoffDay, home: hiddenHome)
        }
        if c.mapType != mapType {
            c.mapType = mapType
            map.preferredConfiguration = Self.configuration(mapType)
        }
        c.marker = marker
        c.effect = effect
        c.updateUserView(on: map, course: course)
        c.syncTrail(trailPoints, style: trail, on: map)
        c.syncZone(zone, on: map)
        c.syncAllZones(allZones, on: map)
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
        var renderer: FogRenderer?
        var recenter = 0
        var marker: ShopItem?
        var effect = "pulse"
        private var shownMarker: String?
        private var shownEffect: String?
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

        private var zoneShapes: [MKPolygon] = []
        private var zonesKey = ""

        func syncAllZones(_ zones: [Zone], on map: MKMapView) {
            let key = zones.map { "\($0.id):\($0.tier.rawValue)" }.joined(separator: ",")
            guard key != zonesKey else { return }
            zonesKey = key
            map.removeOverlays(zoneShapes)
            zoneShapes = zones.map { z in
                var pts = z.corners.map { MKMapPoint($0) }
                let shape = MKPolygon(points: &pts, count: pts.count)
                shape.title = "tier-\(z.tier.rawValue)"
                return shape
            }
            map.addOverlays(zoneShapes, level: .aboveLabels)
        }

        private var zoneShape: MKPolygon?
        private var zoneRect: MKMapRect?

        func syncZone(_ rect: MKMapRect?, on map: MKMapView) {
            let same: Bool = {
                switch (rect, zoneRect) {
                case (nil, nil): return true
                case let (a?, b?): return a.origin.x == b.origin.x && a.origin.y == b.origin.y && a.size.width == b.size.width
                default: return false
                }
            }()
            guard !same else { return }
            zoneRect = rect
            if let z = zoneShape { map.removeOverlay(z) }
            zoneShape = nil
            guard let r = rect else { return }
            var pts = [MKMapPoint(x: r.minX, y: r.minY), MKMapPoint(x: r.maxX, y: r.minY),
                       MKMapPoint(x: r.maxX, y: r.maxY), MKMapPoint(x: r.minX, y: r.maxY)]
            let shape = MKPolygon(points: &pts, count: 4)
            zoneShape = shape
            map.addOverlay(shape, level: .aboveLabels)
        }

        func updateUserView(on map: MKMapView, course: Double) {
            guard let view = map.view(for: map.userLocation) as? ExplorerMarkerView else { return }
            if shownMarker != marker?.id || shownEffect != effect {
                shownMarker = marker?.id
                shownEffect = effect
                view.configure(marker: marker, effect: effect)
            }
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
            if let zone = overlay as? MKPolygon, let t = zone.title, t.hasPrefix("tier-") {
                let tier = ZoneTier(rawValue: Int(t.dropFirst(5)) ?? 0) ?? .none
                let color = UIColor(tier == .none ? Theme.accent : tier.color)
                let r = MKPolygonRenderer(polygon: zone)
                r.strokeColor = color.withAlphaComponent(0.8)
                r.fillColor = color.withAlphaComponent(tier == .none ? 0.08 : 0.22)
                r.lineWidth = 1
                return r
            }
            if let zone = overlay as? MKPolygon {
                let r = MKPolygonRenderer(polygon: zone)
                r.strokeColor = TreasureIcon.accent.withAlphaComponent(0.75)
                r.fillColor = TreasureIcon.accent.withAlphaComponent(0.04)
                r.lineWidth = 1.5
                r.lineDashPattern = [6, 6]
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                let id = "explorer"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? ExplorerMarkerView)
                    ?? ExplorerMarkerView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.configure(marker: marker, effect: effect)
                shownMarker = marker?.id
                shownEffect = effect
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
    static let gold = UIColor(red: 0.949, green: 0.769, blue: 0.427, alpha: 1)
    static let accent = UIColor(red: 0.545, green: 0.486, blue: 0.965, alpha: 1)
    static let teal = UIColor(red: 0.31, green: 0.85, blue: 0.77, alpha: 1)

    static func image(for kind: Treasure.Kind) -> UIImage {
        let size = CGSize(width: 44, height: 44)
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
