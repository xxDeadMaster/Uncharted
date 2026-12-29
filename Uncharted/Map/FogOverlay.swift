import MapKit
import CoreImage

/// Covers the whole world; the renderer paints fog everywhere you haven't been.
final class FogOverlay: NSObject, MKOverlay {
    let coordinate = CLLocationCoordinate2D(latitude: 0, longitude: 0)
    let boundingMapRect = MKMapRect.world
}

/// Paints the fog in one of three looks and cuts holes where you've been.
final class FogRenderer: MKOverlayRenderer {
    let style: FogStyle
    /// Replay: only show what was uncovered up to this day.
    private var _cutoff: Int?
    private var _night = false
    /// Keep this spot fogged (privacy for replays).
    let hiddenHome: CLLocationCoordinate2D?
    private let lock = NSLock()

    var cutoffDay: Int? {
        get { lock.lock(); defer { lock.unlock() }; return _cutoff }
        set { lock.lock(); _cutoff = newValue; lock.unlock() }
    }

    /// After sunset the fog turns to a starry night sky.
    var night: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _night }
        set { lock.lock(); _night = newValue; lock.unlock() }
    }

    init(overlay: MKOverlay, style: FogStyle, hiddenHome: CLLocationCoordinate2D? = nil) {
        self.style = style
        self.hiddenHome = hiddenHome
        super.init(overlay: overlay)
    }

    private struct Shape {
        let rect: MKMapRect
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in ctx: CGContext) {
        let snap = FogStore.shared.snapshot
        let cutoff = cutoffDay
        let pt = 1 / Double(zoomScale)                     // one screen point, in map points
        let r = rect(for: mapRect)

        drawFog(ctx, r, pt: pt)

        // Cells smaller than ~3 screen points are merged into bigger ones when zoomed out.
        let displayZ = max(0, min(Geo.fineZ, Int(floor(28 - log2(3 * pt)))))
        let pad = max(Geo.cellSize(Geo.skyZ), 40 * pt)
        let area = mapRect.insetBy(dx: -pad, dy: -pad)
        let shapes = collectShapes(snap, in: area, displayZ: displayZ, cutoff: cutoff)
        guard !shapes.isEmpty else { return }

        let look = style.look
        switch look.hole {
        case .soft:
            // Soft-edged holes, with an optional glow first.
            if let rim = look.rim {
                ctx.setFillColor(rim)
                for s in shapes { ctx.fillEllipse(in: circle(s.rect, 0.95, jitter: false)) }
            }
            ctx.setBlendMode(.destinationOut)
            let colors = [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray
            guard let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(), colors: colors,
                                        locations: [0, 0.55, 1]) else { return }
            for s in shapes {
                let c = CGPoint(x: s.rect.midX, y: s.rect.midY)
                ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c,
                                       endRadius: s.rect.width * 1.0, options: [])
            }
        case .ragged:
            // Burnt edge, then a ragged hole.
            if let rim = look.rim {
                ctx.setFillColor(rim)
                for s in shapes { ctx.fillEllipse(in: circle(s.rect, 0.82, jitter: true)) }
            }
            ctx.setBlendMode(.clear)
            for s in shapes { ctx.fillEllipse(in: circle(s.rect, 0.74, jitter: true)) }
        case .clean:
            // Glowing rim, then a clean hole.
            if let rim = look.rim {
                ctx.setFillColor(rim)
                for s in shapes { ctx.fillEllipse(in: circle(s.rect, 0.80, jitter: false).insetBy(dx: -1.5 * pt, dy: -1.5 * pt)) }
            }
            ctx.setBlendMode(.clear)
            for s in shapes { ctx.fillEllipse(in: circle(s.rect, 0.74, jitter: false)) }
        }
        ctx.setBlendMode(.normal)

        // Privacy: fog stays over home in replays.
        if let home = hiddenHome {
            let p = MKMapPoint(home)
            let rad = 400 * MKMapPointsPerMeterAtLatitude(home.latitude)
            let hr = MKMapRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2)
            if hr.intersects(mapRect) {
                ctx.saveGState()
                ctx.addEllipse(in: rect(for: hr))
                ctx.clip()
                drawFog(ctx, rect(for: hr), pt: pt)
                ctx.restoreGState()
            }
        }
    }

    /// Uncovered cells in an area, merged so none is smaller than ~3 output pixels. Used by the poster.
    static func uncoveredCells(in area: MKMapRect, mapPointsPerPixel pt: Double) -> [MKMapRect] {
        let r = FogRenderer(overlay: FogOverlay(), style: .clouds)
        let displayZ = max(0, min(Geo.fineZ, Int(floor(28 - log2(3 * pt)))))
        return r.collectShapes(FogStore.shared.snapshot, in: area, displayZ: displayZ, cutoff: nil).map(\.rect)
    }

    private func circle(_ r: MKMapRect, _ k: Double, jitter: Bool) -> CGRect {
        var radius = r.width * k
        if jitter {
            let h = (Int(r.minX / r.width) &* 73_856_093) ^ (Int(r.minY / r.width) &* 19_349_663)
            radius *= 0.92 + Double(abs(h) % 17) / 100
        }
        return CGRect(x: r.midX - radius, y: r.midY - radius, width: radius * 2, height: radius * 2)
    }

    private func collectShapes(_ snap: FogSnapshot, in area: MKMapRect, displayZ: Int, cutoff: Int?) -> [Shape] {
        var shapes: [Shape] = []
        var merged = Set<UInt64>()
        func add(z: Int, x: Int, y: Int) {
            if z > displayZ {
                let shift = z - displayZ
                let k = (UInt64(x >> shift) << 32) | UInt64(y >> shift)
                if merged.insert(k).inserted {
                    shapes.append(Shape(rect: Geo.rect(z: displayZ, x: x >> shift, y: y >> shift)))
                }
            } else {
                shapes.append(Shape(rect: Geo.rect(z: z, x: x, y: y)))
            }
        }
        func ok(_ day: Int32) -> Bool { cutoff == nil || Int(day) <= cutoff! }

        for key in bucketKeys(snap, in: area) {
            guard let b = snap.buckets[key] else { continue }
            let (bx, by) = Geo.bucketXY(key)
            let bucketRect = Geo.rect(z: Geo.skyZ, x: bx, y: by)
            guard bucketRect.intersects(area) else { continue }
            if let d = b.fullDay, ok(d) {
                add(z: Geo.skyZ, x: bx, y: by)
                continue
            }
            for (k, d) in b.road where ok(d) {
                let x = (bx << 5) | (Int(k) >> 5), y = (by << 5) | (Int(k) & 31)
                add(z: Geo.roadZ, x: x, y: y)
            }
            for (k, d) in b.fine where ok(d) {
                let x = (bx << 7) | (Int(k) >> 7), y = (by << 7) | (Int(k) & 127)
                add(z: Geo.fineZ, x: x, y: y)
            }
        }
        return shapes
    }

    private func bucketKeys(_ snap: FogSnapshot, in area: MKMapRect) -> [UInt64] {
        let size = Geo.cellSize(Geo.skyZ - 5)                // parent tiles (~150 km)
        let x0 = Int(max(0, area.minX) / size), x1 = Int(min(Geo.worldPoints - 1, area.maxX) / size)
        let y0 = Int(max(0, area.minY) / size), y1 = Int(min(Geo.worldPoints - 1, area.maxY) / size)
        let count = (x1 - x0 + 1) * (y1 - y0 + 1)
        if count > 2000 { return Array(snap.buckets.keys) }
        var keys: [UInt64] = []
        for x in stride(from: x0, through: x1, by: 1) {
            for y in stride(from: y0, through: y1, by: 1) {
                if let list = snap.index[Geo.bucketKey(x: x, y: y)] { keys.append(contentsOf: list) }
            }
        }
        return keys
    }

    // MARK: The fog itself

    private func drawFog(_ ctx: CGContext, _ r: CGRect, pt: Double) {
        let look = style.look
        ctx.setFillColor(look.base)
        ctx.fill(r)
        if let tex = look.texture { tile(ctx, tex, r, tilePoints: look.tile * pt) }
        if let hatch = look.hatch {
            let step = 7 * pt
            ctx.setStrokeColor(hatch)
            ctx.setLineWidth(pt)
            // Lines x + 0.7y = k·step, so neighbouring tiles line up.
            var k = floor((r.minX + 0.7 * r.minY) / step)
            let last = ceil((r.maxX + 0.7 * r.maxY) / step)
            while k <= last {
                ctx.move(to: CGPoint(x: k * step - 0.7 * r.minY, y: r.minY))
                ctx.addLine(to: CGPoint(x: k * step - 0.7 * r.maxY, y: r.maxY))
                k += 1
            }
            ctx.strokePath()
        }
        if let grid = look.grid {
            let step = look.gridStep * pt
            ctx.setStrokeColor(grid)
            ctx.setLineWidth(pt)
            var x = floor(r.minX / step) * step
            while x <= r.maxX { ctx.move(to: CGPoint(x: x, y: r.minY)); ctx.addLine(to: CGPoint(x: x, y: r.maxY)); x += step }
            var y = floor(r.minY / step) * step
            while y <= r.maxY { ctx.move(to: CGPoint(x: r.minX, y: y)); ctx.addLine(to: CGPoint(x: r.maxX, y: y)); y += step }
            ctx.strokePath()
        }
        if night {
            // Navy wash, then stars. Dark designs need less.
            let light = style.lightMap || style == .clouds
            ctx.setFillColor(CGColor(red: 0.07, green: 0.09, blue: 0.18, alpha: light ? 0.62 : 0.35))
            ctx.fill(r)
            if style != .starfield { tile(ctx, FogTextures.nightStars, r, tilePoints: 260 * pt) }
        }
    }

    private func tile(_ ctx: CGContext, _ image: CGImage?, _ r: CGRect, tilePoints: Double) {
        guard let image else { return }
        let t = tilePoints
        let origin = CGPoint(x: floor(r.minX / t) * t, y: floor(r.minY / t) * t)
        ctx.saveGState()
        ctx.clip(to: r)
        ctx.draw(image, in: CGRect(origin: origin, size: CGSize(width: t, height: t)), byTiling: true)
        ctx.restoreGState()
    }
}

/// Seamless textures for the fog, made once from random noise.
enum FogTextures {
    /// Small warm stars for the night sky over any design.
    static let nightStars: CGImage? = {
        let side = 256
        let r = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let img = r.image { c in
            var seed: UInt64 = 0x5EED
            func rnd() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double(seed >> 33) / Double(1 << 31)
            }
            for _ in 0..<46 {
                let x = rnd() * Double(side), y = rnd() * Double(side)
                let s = 0.6 + rnd() * 1.4
                let a = 0.35 + rnd() * 0.6
                c.cgContext.setFillColor(UIColor(red: 1, green: 0.95, blue: 0.82, alpha: a).cgColor)
                c.cgContext.fillEllipse(in: CGRect(x: x, y: y, width: s, height: s))
            }
        }
        return img.cgImage
    }()

    /// Smoke: charcoal wisps.
    /// Smoke: sepia smoke, like a charcoal smudge on old paper.
    static let clouds: CGImage? = make(frequency: 6, colors: (CIColor(red: 0.72, green: 0.64, blue: 0.53, alpha: 0.75),
                                                              CIColor(red: 0.36, green: 0.29, blue: 0.22, alpha: 0.55)))
    /// Parchment: warm paper grain.
    static let paper: CGImage? = make(frequency: 3, colors: (CIColor(red: 0.95, green: 0.91, blue: 0.82, alpha: 0.9),
                                                             CIColor(red: 0.74, green: 0.63, blue: 0.46, alpha: 0.55)))

    static let aurora: CGImage? = make(frequency: 4, colors: (CIColor(red: 0.20, green: 0.78, blue: 0.66, alpha: 0.55),
                                                              CIColor(red: 0.22, green: 0.08, blue: 0.38, alpha: 0.65)))
    static let ink: CGImage? = make(frequency: 5, colors: (CIColor(red: 0.36, green: 0.36, blue: 0.38, alpha: 0.55),
                                                           CIColor(red: 0.92, green: 0.91, blue: 0.88, alpha: 0.2)))
    /// Snow: fine drifts with tiny sparkles, not puffy clouds.
    static let snow: CGImage? = speckled(drift: (CIColor(red: 0.80, green: 0.85, blue: 0.93, alpha: 0.35),
                                                 CIColor(red: 0.36, green: 0.42, blue: 0.53, alpha: 0.35)), frequency: 22)
    static let starfield: CGImage? = speckled(drift: (CIColor(red: 0.30, green: 0.20, blue: 0.55, alpha: 0.45),
                                                      CIColor(red: 0.01, green: 0.02, blue: 0.07, alpha: 0.6)), frequency: 5)
    static let desert: CGImage? = make(frequency: 10, colors: (CIColor(red: 0.98, green: 0.88, blue: 0.68, alpha: 0.8),
                                                               CIColor(red: 0.74, green: 0.52, blue: 0.30, alpha: 0.6)))
    static let jungle: CGImage? = make(frequency: 9, colors: (CIColor(red: 0.30, green: 0.62, blue: 0.34, alpha: 0.6),
                                                              CIColor(red: 0.02, green: 0.10, blue: 0.05, alpha: 0.6)))
    static let ember: CGImage? = make(frequency: 5, colors: (CIColor(red: 0.62, green: 0.16, blue: 0.05, alpha: 0.55),
                                                             CIColor(red: 0.04, green: 0.03, blue: 0.03, alpha: 0.4)))
    static let ocean: CGImage? = make(frequency: 4, colors: (CIColor(red: 0.12, green: 0.36, blue: 0.56, alpha: 0.6),
                                                             CIColor(red: 0.01, green: 0.04, blue: 0.10, alpha: 0.5)))
    static let gilded: CGImage? = make(frequency: 6, colors: (CIColor(red: 1.0, green: 0.90, blue: 0.62, alpha: 0.85),
                                                              CIColor(red: 0.58, green: 0.40, blue: 0.13, alpha: 0.7)))

    static let haunted: CGImage? = make(frequency: 4, colors: (CIColor(red: 0.42, green: 0.20, blue: 0.55, alpha: 0.6),
                                                               CIColor(red: 0.05, green: 0.02, blue: 0.08, alpha: 0.55)))
    static let blossom: CGImage? = make(frequency: 6, colors: (CIColor(red: 1.0, green: 0.93, blue: 0.96, alpha: 0.9),
                                                               CIColor(red: 0.95, green: 0.62, blue: 0.75, alpha: 0.55)))

    private static func speckled(drift: (CIColor, CIColor), frequency: Double) -> CGImage? {
        let size = 256.0
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return nil }
        // Gentle drifts: a light blur of the noise, low contrast, cool tones.
        guard let drifts = make(frequency: frequency, colors: drift) else { return nil }
        // Sparkles: keep only the brightest specks of raw noise.
        // One noise channel (evenly spread 0…1), then a steep curve so only values above ~0.98 light up (~1–2% of pixels).
        let red = CIVector(x: 1, y: 0, z: 0, w: 0)
        let specks = noise.cropped(to: rect)
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": red, "inputGVector": red, "inputBVector": red,
                                                          "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)])
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0, kCIInputBrightnessKey: -0.4867, kCIInputContrastKey: 60])
            .applyingFilter("CIMaskToAlpha")
        let white = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: 0.85)).cropped(to: rect)
        let sparkle = white.applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: specks])
        let combined = sparkle.composited(over: CIImage(cgImage: drifts))
        return CIContext().createCGImage(combined, from: rect)
    }

    /// Blurred random noise, wrapped so the edges match, coloured between two tones.
    private static func make(frequency: Double, colors: (CIColor, CIColor)) -> CGImage? {
        let size = 256.0
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return nil }
        let blur = size / frequency / 3
        // Tile 3x3 then blur and crop the middle, so the texture repeats without seams.
        let base = noise.cropped(to: CGRect(x: 0, y: 0, width: size, height: size))
        var tiled = base
        for dx in -1...1 {
            for dy in -1...1 where !(dx == 0 && dy == 0) {
                tiled = base.transformed(by: CGAffineTransform(translationX: CGFloat(dx) * size, y: CGFloat(dy) * size))
                    .composited(over: tiled)
            }
        }
        let blurred = tiled.applyingGaussianBlur(sigma: blur)
            .cropped(to: CGRect(x: 0, y: 0, width: size, height: size))
        let mono = blurred.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0,
                                                                          kCIInputContrastKey: 3.2])
        let toned = mono.applyingFilter("CIFalseColor", parameters: ["inputColor0": colors.1, "inputColor1": colors.0])
        return CIContext().createCGImage(toned, from: CGRect(x: 0, y: 0, width: size, height: size))
    }
}

/// How each map design paints its fog and cuts its holes.
struct FogLook {
    enum Hole { case soft, ragged, clean }
    var base: CGColor
    var texture: CGImage?
    var tile: Double = 420
    var grid: CGColor?
    var gridStep: Double = 24
    /// Diagonal pencil shading.
    var hatch: CGColor?
    var hole: Hole
    var rim: CGColor?
}

extension FogStyle {
    var look: FogLook {
        func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
        switch self {
        case .clouds:
            return FogLook(base: c(0.55, 0.47, 0.38), texture: FogTextures.clouds, hole: .soft)
        case .treasure:
            return FogLook(base: c(0.902, 0.839, 0.706), texture: FogTextures.paper, tile: 260, hatch: c(0.42, 0.30, 0.20, 0.30),
                           hole: .ragged, rim: c(0.42, 0.30, 0.20, 0.35))
        case .scanner:
            return FogLook(base: c(0.86, 0.79, 0.65), grid: c(0.36, 0.26, 0.17, 0.28), hole: .clean, rim: c(0.36, 0.26, 0.17, 0.45))
        case .snow:
            return FogLook(base: c(0.47, 0.53, 0.63), texture: FogTextures.snow, tile: 200, hole: .soft, rim: c(0.85, 0.92, 1.0, 0.10))
        case .ink:
            return FogLook(base: c(0.91, 0.90, 0.87), texture: FogTextures.ink, tile: 360, hole: .ragged, rim: c(0.18, 0.18, 0.20, 0.55))
        case .ocean:
            return FogLook(base: c(0.03, 0.08, 0.16), texture: FogTextures.ocean, tile: 460, hole: .soft, rim: c(0.35, 0.80, 0.95, 0.10))
        case .ember:
            return FogLook(base: c(0.05, 0.035, 0.035), texture: FogTextures.ember, tile: 380, hole: .clean, rim: c(1.0, 0.45, 0.12, 0.55))
        case .aurora:
            return FogLook(base: c(0.05, 0.05, 0.12), texture: FogTextures.aurora, tile: 520, hole: .soft, rim: c(0.35, 0.95, 0.80, 0.12))
        case .neon:
            return FogLook(base: c(0.03, 0.025, 0.06), grid: c(0.95, 0.20, 0.70, 0.18), gridStep: 30, hole: .clean, rim: c(0.25, 0.90, 1.0, 0.55))
        case .gilded:
            return FogLook(base: c(0.80, 0.62, 0.28), texture: FogTextures.gilded, tile: 300, hole: .ragged, rim: c(0.35, 0.22, 0.05, 0.7))
        case .haunted:
            return FogLook(base: c(0.08, 0.04, 0.11), texture: FogTextures.haunted, tile: 440, hole: .clean, rim: c(1.0, 0.55, 0.10, 0.55))
        case .blossom:
            return FogLook(base: c(0.98, 0.86, 0.90), texture: FogTextures.blossom, tile: 320, hole: .soft, rim: c(0.95, 0.45, 0.62, 0.12))
        case .desert:
            return FogLook(base: c(0.88, 0.72, 0.50), texture: FogTextures.desert, tile: 260, hole: .soft, rim: c(0.55, 0.36, 0.18, 0.12))
        case .jungle:
            return FogLook(base: c(0.05, 0.16, 0.09), texture: FogTextures.jungle, tile: 300, hole: .ragged, rim: c(0.02, 0.07, 0.03, 0.8))
        case .blueprint:
            return FogLook(base: c(0.09, 0.27, 0.56), grid: c(1, 1, 1, 0.14), gridStep: 20, hole: .clean, rim: c(1, 1, 1, 0.55))
        case .starfield:
            return FogLook(base: c(0.02, 0.025, 0.07), texture: FogTextures.starfield, tile: 240, hole: .soft, rim: c(0.65, 0.55, 1.0, 0.14))
        }
    }
}
