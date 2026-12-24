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

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        let config = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        config.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = config
        map.showsCompass = false
        map.showsScale = false
        map.showsUserLocation = showsUser
        map.isPitchEnabled = false
        map.overrideUserInterfaceStyle = style == .treasure ? .light : .dark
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
            map.overrideUserInterfaceStyle = style == .treasure ? .light : .dark
            c.install(on: map, style: style, cutoff: cutoffDay, home: hiddenHome)
        }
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

    final class Coordinator: NSObject, MKMapViewDelegate {
        var style: FogStyle?
        var renderer: FogRenderer?
        var recenter = 0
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
            map.addOverlay(o, level: .aboveLabels)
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
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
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

/// Little rounded badges for chests, gems and landmarks on the map.
enum TreasureIcon {
    static func image(for kind: Treasure.Kind) -> UIImage {
        let size = CGSize(width: 40, height: 40)
        let color: UIColor
        switch kind {
        case .chest: color = UIColor(red: 1, green: 0.76, blue: 0.29, alpha: 1)
        case .gem: color = UIColor(red: 0.62, green: 0.45, blue: 1, alpha: 1)
        case .landmark: color = UIColor(red: 0.29, green: 0.55, blue: 0.95, alpha: 1)
        }
        return UIGraphicsImageRenderer(size: size).image { _ in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)
            color.withAlphaComponent(0.3).setFill()
            UIBezierPath(roundedRect: r.insetBy(dx: -3, dy: -3), cornerRadius: 14).fill()
            color.setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 11).fill()
            let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
            if let sym = UIImage(systemName: kind.symbol, withConfiguration: cfg)?
                .withTintColor(UIColor(white: 0.08, alpha: 1), renderingMode: .alwaysOriginal) {
                let s = sym.size
                sym.draw(in: CGRect(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2, width: s.width, height: s.height))
            }
        }
    }
}
