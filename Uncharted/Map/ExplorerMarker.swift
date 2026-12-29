import UIKit
import MapKit

/// Your marker on the map, with its effect and pet.
final class ExplorerMarkerView: MKAnnotationView {
    private let icon = CALayer()
    private let effects = CALayer()
    private let pet = CALayer()
    private let lantern = CAGradientLayer()
    private var isNight = false
    private var rotates = false
    private var baseAngle = 0.0
    private var heading = 0.0
    private static let side: CGFloat = 76

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        frame = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
        backgroundColor = .clear
        canShowCallout = false
        displayPriority = .required
        zPriority = .max
        // Night: a warm pool of lantern light around you.
        lantern.type = .radial
        lantern.colors = [UIColor(red: 1, green: 0.84, blue: 0.54, alpha: 0.55).cgColor,
                          UIColor(red: 0.94, green: 0.65, blue: 0.29, alpha: 0.18).cgColor,
                          UIColor(red: 0.94, green: 0.65, blue: 0.29, alpha: 0).cgColor]
        lantern.locations = [0, 0.45, 1]
        lantern.startPoint = CGPoint(x: 0.5, y: 0.5)
        lantern.endPoint = CGPoint(x: 1, y: 1)
        lantern.frame = bounds.insetBy(dx: -82, dy: -82)
        lantern.isHidden = true
        layer.addSublayer(lantern)
        effects.frame = bounds
        layer.addSublayer(effects)
        pet.frame = CGRect(x: 0, y: 0, width: 28, height: 28)
        pet.contentsGravity = .resizeAspect
        pet.contentsScale = UIScreen.main.scale
        layer.addSublayer(pet)
        icon.frame = bounds.insetBy(dx: 17, dy: 17)
        icon.contentsGravity = .resizeAspect
        icon.contentsScale = UIScreen.main.scale
        layer.addSublayer(icon)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func setNight(_ night: Bool) {
        guard night != isNight else { return }
        isNight = night
        lantern.isHidden = !night
        lantern.removeAllAnimations()
        guard night, !UIAccessibility.isReduceMotionEnabled else { return }
        let flicker = CABasicAnimation(keyPath: "opacity")
        flicker.fromValue = 0.85
        flicker.toValue = 1
        flicker.duration = 1.7
        flicker.autoreverses = true
        flicker.repeatCount = .infinity
        flicker.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        lantern.add(flicker, forKey: "flicker")
    }

    func configure(marker: ShopItem?, effect: String, companion: ShopItem? = nil) {
        let m = marker ?? Catalog.markers[0]
        rotates = m.rotates
        baseAngle = m.baseAngle
        icon.contents = MarkerArt.image(for: m, size: 42).cgImage
        if !rotates { icon.setAffineTransform(.identity) }
        effects.sublayers?.forEach { $0.removeFromSuperlayer() }
        effects.removeAllAnimations()
        effects.setAffineTransform(.identity)
        if !UIAccessibility.isReduceMotionEnabled { EffectArt.add(effect, to: effects, size: Self.side) }
        configurePet(companion)
    }

    /// Your pet trails a little behind you and bobs along.
    private func configurePet(_ c: ShopItem?) {
        pet.removeAllAnimations()
        guard let c, let art = c.art else { pet.contents = nil; pet.isHidden = true; return }
        pet.isHidden = false
        pet.contents = art.cgImage
        placePet()
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let bob = CABasicAnimation(keyPath: "transform.translation.y")
        bob.fromValue = -2.5
        bob.toValue = 2.5
        bob.duration = c.value == "ghost" || c.value == "firefly" ? 1.6 : 0.45
        bob.autoreverses = true
        bob.repeatCount = .infinity
        bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pet.add(bob, forKey: "bob")
    }

    /// Behind you, opposite the way you're heading.
    private func placePet() {
        let a = (heading + 180 + 25) * .pi / 180
        let r: CGFloat = 26
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        pet.position = CGPoint(x: Self.side / 2 + r * CGFloat(sin(a)), y: Self.side / 2 - r * CGFloat(cos(a)))
        CATransaction.commit()
    }

    /// Turns the marker (and effects that care) to face the way you're moving.
    func point(course: Double, mapHeading: Double) {
        guard course >= 0 else { return }
        heading = course - mapHeading
        placePet()
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        if rotates { icon.setAffineTransform(CGAffineTransform(rotationAngle: (heading - baseAngle) * .pi / 180)) }
        // Footprints and the compass ring turn with you.
        effects.setAffineTransform(CGAffineTransform(rotationAngle: heading * .pi / 180))
        CATransaction.commit()
    }
}

/// The looping effects around your marker. Kept slow and quiet on purpose.
enum EffectArt {
    static func add(_ effect: String, to host: CALayer, size: CGFloat) {
        let c = CGPoint(x: size / 2, y: size / 2)
        switch effect {
        case "ripple": footprints(host, c)
        case "sparkles": stardust(host, c)
        case "embers": lantern(host, c)
        case "halo": ribbon(host, c)
        case "compass": compassRing(host, c)
        default: sonar(host, c)
        }
    }

    /// One thin teal ring breathing out every 3 seconds.
    private static func sonar(_ host: CALayer, _ c: CGPoint) {
        let teal = TreasureIcon.teal
        let ring = circle(c, r: 18, stroke: teal.withAlphaComponent(0.9), fill: teal.withAlphaComponent(0.10), width: 1.2)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.9
        grow.toValue = 2.3
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.8
        fade.toValue = 0
        let g = CAAnimationGroup()
        g.animations = [grow, fade]
        g.duration = 3
        g.repeatCount = .infinity
        g.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.7, 0.3, 1)
        ring.opacity = 0
        ring.add(g, forKey: "sonar")
        host.addSublayer(ring)
    }

    /// Four footprints behind you, appearing one after another and fading.
    private static func footprints(_ host: CALayer, _ c: CGPoint) {
        guard let art = footImage() else { return }
        for i in 0..<4 {
            let f = CALayer()
            f.contents = art.cgImage
            f.contentsScale = UIScreen.main.scale
            let side: CGFloat = i % 2 == 0 ? -5 : 5
            f.frame = CGRect(x: 0, y: 0, width: 8, height: 13)
            f.position = CGPoint(x: c.x + side, y: c.y + 26 + CGFloat(3 - i) * 11)
            f.setAffineTransform(CGAffineTransform(rotationAngle: side < 0 ? -0.15 : 0.15))
            f.opacity = 0
            let a = CAKeyframeAnimation(keyPath: "opacity")
            a.values = [0, 0.75, 0.75, 0]
            a.keyTimes = [0, 0.12, 0.55, 1]
            a.duration = 2.4
            a.beginTime = CACurrentMediaTime() + Double(i) * 0.6
            a.repeatCount = .infinity
            f.add(a, forKey: "step")
            host.addSublayer(f)
        }
    }

    private static func footImage() -> UIImage? {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 13)).image { _ in
            let col = UIColor(red: 0.89, green: 0.86, blue: 1.0, alpha: 1)
            col.setFill()
            UIBezierPath(ovalIn: CGRect(x: 1, y: 4, width: 6, height: 9)).fill()
            for (x, y) in [(0.5, 1.5), (3.0, 0.0), (5.5, 1.5)] as [(CGFloat, CGFloat)] {
                UIBezierPath(ovalIn: CGRect(x: x, y: y, width: 2, height: 2)).fill()
            }
        }
    }

    /// Four tiny four-point stars around you, twinkling one at a time while the group slowly turns.
    private static func stardust(_ host: CALayer, _ c: CGPoint) {
        let group = CALayer()
        group.frame = host.bounds
        let spots: [(CGFloat, CGFloat, CGFloat)] = [(-22, -14, 6), (20, -20, 4.5), (24, 14, 5.5), (-16, 22, 4)]
        for (i, s) in spots.enumerated() {
            let star = CAShapeLayer()
            star.path = starPath(r: s.2)
            star.position = CGPoint(x: c.x + s.0, y: c.y + s.1)
            star.fillColor = UIColor(red: 1, green: 0.93, blue: 0.70, alpha: 1).cgColor
            star.shadowColor = UIColor(red: 1, green: 0.85, blue: 0.5, alpha: 1).cgColor
            star.shadowRadius = 3
            star.shadowOpacity = 0.8
            star.shadowOffset = .zero
            let tw = CAKeyframeAnimation(keyPath: "transform.scale")
            tw.values = [0.2, 1, 0.2]
            tw.keyTimes = [0, 0.5, 1]
            tw.duration = 2.2
            tw.beginTime = CACurrentMediaTime() + Double(i) * 0.55
            tw.repeatCount = .infinity
            star.transform = CATransform3DMakeScale(0.2, 0.2, 1)
            star.add(tw, forKey: "twinkle")
            group.addSublayer(star)
        }
        let spin = CABasicAnimation(keyPath: "transform.rotation")
        spin.toValue = Double.pi * 2
        spin.duration = 24
        spin.repeatCount = .infinity
        group.add(spin, forKey: "spin")
        host.addSublayer(group)
    }

    private static func starPath(r: CGFloat) -> CGPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0, y: -r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), controlPoint: .zero)
        p.addQuadCurve(to: CGPoint(x: 0, y: r), controlPoint: .zero)
        p.addQuadCurve(to: CGPoint(x: -r, y: 0), controlPoint: .zero)
        p.addQuadCurve(to: CGPoint(x: 0, y: -r), controlPoint: .zero)
        return p.cgPath
    }

    /// A warm pool of light around you that flickers very gently.
    private static func lantern(_ host: CALayer, _ c: CGPoint) {
        let glow = CAGradientLayer()
        glow.type = .radial
        glow.colors = [UIColor(red: 1, green: 0.88, blue: 0.6, alpha: 0.55).cgColor,
                       UIColor(red: 1, green: 0.70, blue: 0.28, alpha: 0.22).cgColor,
                       UIColor(red: 1, green: 0.70, blue: 0.28, alpha: 0).cgColor]
        glow.locations = [0, 0.45, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        let side: CGFloat = 150
        glow.frame = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
        let flicker = CAKeyframeAnimation(keyPath: "opacity")
        flicker.values = [0.92, 1, 0.86, 0.97, 0.9, 1, 0.92]
        flicker.duration = 3.2
        flicker.repeatCount = .infinity
        flicker.calculationMode = .cubic
        glow.add(flicker, forKey: "flicker")
        host.addSublayer(glow)
    }

    /// A soft teal-violet-pink band slowly circling you.
    private static func ribbon(_ host: CALayer, _ c: CGPoint) {
        let band = CAGradientLayer()
        band.type = .conic
        band.colors = [UIColor(red: 0.31, green: 0.85, blue: 0.77, alpha: 0.9).cgColor,
                       UIColor(red: 0.55, green: 0.49, blue: 0.97, alpha: 0.9).cgColor,
                       UIColor(red: 1.0, green: 0.49, blue: 0.70, alpha: 0.9).cgColor,
                       UIColor(red: 0.31, green: 0.85, blue: 0.77, alpha: 0).cgColor,
                       UIColor(red: 0.31, green: 0.85, blue: 0.77, alpha: 0.9).cgColor]
        band.startPoint = CGPoint(x: 0.5, y: 0.5)
        band.endPoint = CGPoint(x: 0.5, y: 0)
        let side: CGFloat = 70
        band.frame = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
        let mask = CAShapeLayer()
        mask.path = UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: side - 12, height: side - 12)).cgPath
        mask.fillColor = UIColor.clear.cgColor
        mask.strokeColor = UIColor.black.cgColor
        mask.lineWidth = 5
        band.mask = mask
        let spin = CABasicAnimation(keyPath: "transform.rotation")
        spin.toValue = Double.pi * 2
        spin.duration = 7
        spin.repeatCount = .infinity
        band.add(spin, forKey: "spin")
        let soft = CALayer()
        soft.frame = band.frame
        soft.shadowColor = UIColor(red: 0.55, green: 0.49, blue: 0.97, alpha: 1).cgColor
        soft.shadowRadius = 6
        soft.shadowOpacity = 0.7
        soft.shadowOffset = .zero
        soft.shadowPath = UIBezierPath(ovalIn: CGRect(x: 6, y: 6, width: side - 12, height: side - 12)).cgPath
        soft.opacity = 0.5
        host.addSublayer(soft)
        host.addSublayer(band)
    }

    /// A thin ring of compass ticks with a north mark; it turns with you.
    private static func compassRing(_ host: CALayer, _ c: CGPoint) {
        let gold = TreasureIcon.gold
        let r: CGFloat = 30
        let ticks = CAShapeLayer()
        let p = UIBezierPath()
        for i in 0..<24 {
            let a = CGFloat(i) / 24 * .pi * 2
            let len: CGFloat = i % 6 == 0 ? 6 : 3
            p.move(to: CGPoint(x: c.x + sin(a) * r, y: c.y - cos(a) * r))
            p.addLine(to: CGPoint(x: c.x + sin(a) * (r - len), y: c.y - cos(a) * (r - len)))
        }
        ticks.path = p.cgPath
        ticks.strokeColor = gold.withAlphaComponent(0.85).cgColor
        ticks.lineWidth = 1.2
        ticks.lineCap = .round
        host.addSublayer(ticks)
        host.addSublayer(circle(c, r: r + 2, stroke: gold.withAlphaComponent(0.3), fill: .clear, width: 0.8))
        let north = CAShapeLayer()
        let n = UIBezierPath()
        n.move(to: CGPoint(x: c.x, y: c.y - r - 7))
        n.addLine(to: CGPoint(x: c.x + 3.5, y: c.y - r - 1))
        n.addLine(to: CGPoint(x: c.x - 3.5, y: c.y - r - 1))
        n.close()
        north.path = n.cgPath
        north.fillColor = TreasureIcon.teal.cgColor
        host.addSublayer(north)
    }

    private static func circle(_ c: CGPoint, r: CGFloat, stroke: UIColor, fill: UIColor, width: CGFloat) -> CAShapeLayer {
        let l = CAShapeLayer()
        l.path = UIBezierPath(ovalIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)).cgPath
        l.position = c
        l.strokeColor = stroke.cgColor
        l.fillColor = fill.cgColor
        l.lineWidth = width
        return l
    }
}

/// Draws marker icons: a gold arrow, or a symbol in a dark disc with a gold ring.
enum MarkerArt {
    private static var cache: [String: UIImage] = [:]

    static func image(for item: ShopItem, size: CGFloat = 38) -> UIImage {
        let key = "\(item.id)-\(size)"
        if let img = cache[key] { return img }
        if let art = item.art {
            let img = UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { ctx in
                ctx.cgContext.setShadow(offset: CGSize(width: 0, height: 1), blur: 4, color: UIColor.black.withAlphaComponent(0.55).cgColor)
                art.draw(in: CGRect(x: 0, y: 0, width: size, height: size))
            }
            cache[key] = img
            return img
        }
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
        case "footsteps":
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = UIColor(red: 0.89, green: 0.86, blue: 1.0, alpha: 0.9)
            r.lineWidth = 5
            r.lineCap = .round
            r.lineDashPattern = [3, 11]
            return r
        case "paws":
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = UIColor(red: 0.95, green: 0.72, blue: 0.48, alpha: 0.95)
            r.lineWidth = 6
            r.lineCap = .round
            r.lineDashPattern = [0.1, 14]
            return r
        case "starlight":
            let r = GlowLineRenderer(polyline: line)
            r.strokeColor = UIColor(red: 0.95, green: 0.96, blue: 1.0, alpha: 1)
            r.glow = UIColor(red: 0.80, green: 0.85, blue: 1.0, alpha: 0.9)
            r.lineWidth = 1.5
            r.lineCap = .round
            return r
        case "rainbow":
            let r = MKGradientPolylineRenderer(polyline: line)
            r.setColors([UIColor(red: 1.0, green: 0.36, blue: 0.36, alpha: 1), UIColor(red: 1.0, green: 0.62, blue: 0.26, alpha: 1),
                         UIColor(red: 1.0, green: 0.86, blue: 0.30, alpha: 1), UIColor(red: 0.35, green: 0.85, blue: 0.54, alpha: 1),
                         UIColor(red: 0.37, green: 0.66, blue: 1.0, alpha: 1), UIColor(red: 0.61, green: 0.43, blue: 1.0, alpha: 1)],
                        locations: [0, 0.2, 0.4, 0.6, 0.8, 1])
            r.lineWidth = 4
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
