import UIKit
import MapKit

/// Your marker on the map, with its effect playing around it.
final class ExplorerMarkerView: MKAnnotationView {
    private let icon = CALayer()
    private let effects = CALayer()
    private var rotates = false
    private var baseAngle = 0.0
    private static let side: CGFloat = 76

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
        backgroundColor = .clear
        canShowCallout = false
        displayPriority = .required
        zPriority = .max
        effects.frame = bounds
        layer.addSublayer(effects)
        icon.frame = bounds.insetBy(dx: 19, dy: 19)
        icon.contentsGravity = .resizeAspect
        icon.contentsScale = UIScreen.main.scale
        layer.addSublayer(icon)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func configure(marker: ShopItem?, effect: String) {
        let m = marker ?? Catalog.markers[0]
        rotates = m.rotates
        baseAngle = m.baseAngle
        icon.contents = MarkerArt.image(for: m).cgImage
        if !rotates { icon.setAffineTransform(.identity) }
        effects.sublayers?.forEach { $0.removeFromSuperlayer() }
        if !UIAccessibility.isReduceMotionEnabled { EffectArt.add(effect, to: effects, size: Self.side) }
    }

    /// Turns the marker to face the way you're moving.
    func point(course: Double, mapHeading: Double) {
        guard rotates, course >= 0 else { return }
        let angle = (course - mapHeading - baseAngle) * .pi / 180
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        icon.setAffineTransform(CGAffineTransform(rotationAngle: angle))
        CATransaction.commit()
    }
}

/// Draws marker icons: a gold arrow, or a symbol in a dark disc with a gold ring.
enum MarkerArt {
    private static var cache: [String: UIImage] = [:]

    static func image(for item: ShopItem, size: CGFloat = 38) -> UIImage {
        let key = "\(item.id)-\(size)"
        if let img = cache[key] { return img }
        let gold = TreasureIcon.gold
        let img = UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { ctx in
            let rect = CGRect(x: 0, y: 0, width: size, height: size)
            if item.id == "marker.arrow" {
                let p = UIBezierPath()
                p.move(to: CGPoint(x: size / 2, y: size * 0.06))
                p.addLine(to: CGPoint(x: size * 0.86, y: size * 0.92))
                p.addLine(to: CGPoint(x: size / 2, y: size * 0.72))
                p.addLine(to: CGPoint(x: size * 0.14, y: size * 0.92))
                p.close()
                ctx.cgContext.setShadow(offset: .zero, blur: 4, color: UIColor.black.withAlphaComponent(0.6).cgColor)
                gold.setFill()
                p.fill()
                ctx.cgContext.setShadow(offset: .zero, blur: 0, color: nil)
                UIColor(red: 0.06, green: 0.05, blue: 0.03, alpha: 0.9).setStroke()
                p.lineWidth = 1.2
                p.stroke()
                return
            }
            let tint = TreasureIcon.accent
            let disc = rect.insetBy(dx: 2, dy: 2)
            ctx.cgContext.setShadow(offset: .zero, blur: 4, color: UIColor.black.withAlphaComponent(0.6).cgColor)
            UIColor(red: 0.06, green: 0.065, blue: 0.08, alpha: 0.95).setFill()
            UIBezierPath(ovalIn: disc).fill()
            ctx.cgContext.setShadow(offset: .zero, blur: 0, color: nil)
            tint.setStroke()
            let ring = UIBezierPath(ovalIn: disc.insetBy(dx: 0.75, dy: 0.75))
            ring.lineWidth = 1.5
            ring.stroke()
            let cfg = UIImage.SymbolConfiguration(pointSize: size * 0.40, weight: .regular)
            if let sym = UIImage(systemName: item.symbol, withConfiguration: cfg)?
                .withTintColor(tint, renderingMode: .alwaysOriginal) {
                let s = sym.size
                sym.draw(in: CGRect(x: (size - s.width) / 2, y: (size - s.height) / 2, width: s.width, height: s.height))
            }
        }
        cache[key] = img
        return img
    }
}

/// The looping animations around your marker.
enum EffectArt {
    static func add(_ effect: String, to host: CALayer, size: CGFloat) {
        let center = CGPoint(x: size / 2, y: size / 2)
        let gold = TreasureIcon.accent.cgColor
        switch effect {
        case "ripple":
            for i in 0..<3 { host.addSublayer(ring(center: center, color: gold, delay: Double(i) * 0.8, duration: 2.4, to: 2.2)) }
        case "sparkles":
            host.addSublayer(emitter(center: center, color: UIColor(red: 1, green: 0.88, blue: 0.55, alpha: 1),
                                     rate: 7, velocity: 18, lift: 0, size: 3))
            host.addSublayer(ring(center: center, color: gold, delay: 0, duration: 2.4, to: 1.8, alpha: 0.25))
        case "embers":
            host.addSublayer(emitter(center: center, color: UIColor(red: 1, green: 0.45, blue: 0.12, alpha: 1),
                                     rate: 9, velocity: 10, lift: -28, size: 3.5))
        case "halo":
            let glow = CAGradientLayer()
            glow.type = .radial
            glow.colors = [UIColor(red: 0.35, green: 0.95, blue: 0.80, alpha: 0.55).cgColor,
                           UIColor(red: 0.55, green: 0.30, blue: 0.95, alpha: 0.25).cgColor,
                           UIColor.clear.cgColor]
            glow.startPoint = CGPoint(x: 0.5, y: 0.5)
            glow.endPoint = CGPoint(x: 1, y: 1)
            glow.frame = CGRect(x: 0, y: 0, width: size, height: size)
            let breathe = CABasicAnimation(keyPath: "opacity")
            breathe.fromValue = 0.45
            breathe.toValue = 1
            breathe.duration = 1.8
            breathe.autoreverses = true
            breathe.repeatCount = .infinity
            glow.add(breathe, forKey: "breathe")
            let spin = CABasicAnimation(keyPath: "transform.rotation")
            spin.toValue = Double.pi * 2
            spin.duration = 9
            spin.repeatCount = .infinity
            glow.add(spin, forKey: "spin")
            host.addSublayer(glow)
        default: // pulse
            host.addSublayer(ring(center: center, color: gold, delay: 0, duration: 2.2, to: 2.0, alpha: 0.55))
        }
    }

    private static func ring(center: CGPoint, color: CGColor, delay: Double, duration: Double, to scale: CGFloat, alpha: Float = 0.6) -> CALayer {
        let r: CGFloat = 16
        let l = CAShapeLayer()
        l.path = UIBezierPath(ovalIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)).cgPath
        l.position = center
        l.fillColor = UIColor.clear.cgColor
        l.strokeColor = color
        l.lineWidth = 1.5
        l.opacity = 0
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 1
        grow.toValue = scale
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = alpha
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = duration
        group.repeatCount = .infinity
        group.beginTime = CACurrentMediaTime() + delay
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        l.add(group, forKey: "ring")
        return l
    }

    private static func emitter(center: CGPoint, color: UIColor, rate: Float, velocity: CGFloat, lift: CGFloat, size: CGFloat) -> CALayer {
        let e = CAEmitterLayer()
        e.emitterPosition = center
        e.emitterShape = .circle
        e.emitterSize = CGSize(width: 22, height: 22)
        e.renderMode = .additive
        let cell = CAEmitterCell()
        cell.contents = dot(size: size, color: color).cgImage
        cell.birthRate = rate
        cell.lifetime = 1.4
        cell.velocity = velocity
        cell.velocityRange = velocity * 0.5
        cell.emissionRange = .pi * 2
        cell.yAcceleration = lift
        cell.alphaSpeed = -0.7
        cell.scale = 1
        cell.scaleRange = 0.4
        cell.scaleSpeed = -0.3
        e.emitterCells = [cell]
        return e
    }

    private static func dot(size: CGFloat, color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size * 2, height: size * 2)).image { _ in
            color.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: size * 2, height: size * 2)).fill()
        }
    }
}

/// How the trail behind you is drawn.
enum TrailStyle {
    static func renderer(for line: MKPolyline, style: String) -> MKOverlayRenderer {
        let gold = TreasureIcon.accent
        switch style {
        case "dotted":
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = gold
            r.lineWidth = 3.5
            r.lineCap = .round
            r.lineDashPattern = [0.1, 9]
            return r
        case "comet":
            let r = MKGradientPolylineRenderer(polyline: line)
            r.setColors([gold.withAlphaComponent(0), gold.withAlphaComponent(0.5), gold], locations: [0, 0.6, 1])
            r.lineWidth = 4
            r.lineCap = .round
            return r
        case "ember":
            let r = GlowLineRenderer(polyline: line)
            r.strokeColor = UIColor(red: 1, green: 0.50, blue: 0.16, alpha: 1)
            r.glow = UIColor(red: 1, green: 0.30, blue: 0.05, alpha: 0.9)
            r.lineWidth = 3
            r.lineCap = .round
            return r
        case "neon":
            let r = GlowLineRenderer(polyline: line)
            r.strokeColor = UIColor(red: 0.55, green: 0.95, blue: 1, alpha: 1)
            r.glow = UIColor(red: 0.20, green: 0.80, blue: 1, alpha: 0.95)
            r.lineWidth = 2.5
            r.lineCap = .round
            return r
        case "aurora":
            let r = MKGradientPolylineRenderer(polyline: line)
            r.setColors([UIColor(red: 0.25, green: 0.90, blue: 0.75, alpha: 1),
                         UIColor(red: 0.55, green: 0.35, blue: 0.95, alpha: 1),
                         UIColor(red: 1.0, green: 0.45, blue: 0.70, alpha: 1)], locations: [0, 0.5, 1])
            r.lineWidth = 4
            r.lineCap = .round
            return r
        default:
            // Travel line: the color of how you're getting around.
            let r = MKPolylineRenderer(polyline: line)
            let mode = TravelMode(rawValue: String(style.dropFirst(5))) ?? .walking
            r.strokeColor = UIColor(mode.color).withAlphaComponent(0.95)
            r.lineWidth = 2.5
            r.lineCap = .round
            r.lineJoin = .round
            return r
        }
    }
}

/// A line with a soft glow around it.
final class GlowLineRenderer: MKPolylineRenderer {
    var glow: UIColor = .white
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        context.saveGState()
        context.setShadow(offset: .zero, blur: 10, color: glow.cgColor)
        super.draw(mapRect, zoomScale: zoomScale, in: context)
        context.restoreGState()
    }
}
