// Draws Uncharted's app icons (1024x1024 PNG) during the GitHub build, in the Field Journal style.
// Second argument picks the design:
//   aurora    → Torn map (main icon): a strip torn through pencil-shaded fog, dotted route and an X
//   parchment → Compass rose
//   violet    → Leather journal
//   ember     → Midnight map (the torn map at night)
import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let s = CGFloat(size)
let space = CGColorSpaceCreateDeviceRGB()
let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "aurora"

guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("no context") }

typealias RGB = (CGFloat, CGFloat, CGFloat)
func col(_ v: RGB, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: space, components: [v.0, v.1, v.2, a])! }

// Design space is 200 units with y pointing down (like the sketches); flip into Core Graphics.
let k = s / 200
func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: (200 - y) * k) }

let ink: RGB = (0.227, 0.165, 0.110)
let rust: RGB = (0.710, 0.314, 0.180)
let paper: RGB = (0.969, 0.941, 0.882)
let shaded: RGB = (0.902, 0.839, 0.706)

// Small repeatable wobble, so edges look torn the same way every build.
var seed: UInt64 = 0x5EED
func wobble() -> CGFloat {
    seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
    return CGFloat(seed % 1000) / 1000 - 0.5
}

func fill(_ c: RGB) { ctx.setFillColor(col(c)); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s)) }

func hatch(_ c: RGB, alpha: CGFloat, spacing: CGFloat = 9, width: CGFloat = 1.6, clip: CGPath? = nil) {
    ctx.saveGState()
    if let clip { ctx.addPath(clip); ctx.clip() }
    ctx.setStrokeColor(col(c, alpha))
    ctx.setLineWidth(width * k)
    var x: CGFloat = -200
    while x < 400 {
        ctx.move(to: pt(x, 200)); ctx.addLine(to: pt(x + 140, 0))
        x += spacing
    }
    ctx.strokePath()
    ctx.restoreGState()
}

/// Points along the route curve.
func routePoints() -> [CGPoint] {
    func bez(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x,
                       y: u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y)
    }
    let a = [CGPoint(x: 30, y: 190), CGPoint(x: 50, y: 140), CGPoint(x: 90, y: 150), CGPoint(x: 100, y: 110)]
    let b = [CGPoint(x: 100, y: 110), CGPoint(x: 110, y: 70), CGPoint(x: 150, y: 70), CGPoint(x: 168, y: 34)]
    var out: [CGPoint] = []
    for i in 0...40 { out.append(bez(a[0], a[1], a[2], a[3], CGFloat(i) / 40)) }
    for i in 1...40 { out.append(bez(b[0], b[1], b[2], b[3], CGFloat(i) / 40)) }
    return out
}

/// The torn strip of paper along the route: both edges get a jagged wobble.
func tornStrip(width: CGFloat) -> CGPath {
    let p = routePoints()
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in p.indices {
        let a = p[max(0, i - 1)], b = p[min(p.count - 1, i + 1)]
        var nx = -(b.y - a.y), ny = b.x - a.x
        let len = max(0.001, sqrt(nx * nx + ny * ny)); nx /= len; ny /= len
        let wl = width / 2 + wobble() * 7, wr = width / 2 + wobble() * 7
        left.append(CGPoint(x: p[i].x + nx * wl, y: p[i].y + ny * wl))
        right.append(CGPoint(x: p[i].x - nx * wr, y: p[i].y - ny * wr))
    }
    // Extend past the corners so the strip runs off the icon.
    let path = CGMutablePath()
    path.move(to: pt(left[0].x - 20, left[0].y + 40))
    for q in left { path.addLine(to: pt(q.x, q.y)) }
    path.addLine(to: pt(left.last!.x + 30, left.last!.y - 40))
    path.addLine(to: pt(right.last!.x + 30, right.last!.y - 40))
    for q in right.reversed() { path.addLine(to: pt(q.x, q.y)) }
    path.addLine(to: pt(right[0].x - 20, right[0].y + 40))
    path.closeSubpath()
    return path
}

func route(_ color: RGB) {
    let p = routePoints()
    let path = CGMutablePath()
    path.move(to: pt(p[0].x, p[0].y))
    for q in p.dropFirst() { path.addLine(to: pt(q.x, q.y)) }
    ctx.addPath(path)
    ctx.setStrokeColor(col(color))
    ctx.setLineWidth(5.5 * k)
    ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [11 * k, 8 * k])
    ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])
}

func cross(_ c: RGB, at x: CGFloat, _ y: CGFloat) {
    ctx.setStrokeColor(col(c))
    ctx.setLineWidth(8 * k)
    ctx.setLineCap(.round)
    ctx.move(to: pt(x - 11, y - 11)); ctx.addLine(to: pt(x + 11, y + 11))
    ctx.move(to: pt(x + 11, y - 11)); ctx.addLine(to: pt(x - 11, y + 11))
    ctx.strokePath()
}

func tornMap(night: Bool) {
    let bg: RGB = night ? (0.110, 0.133, 0.220) : shaded
    let strip: RGB = night ? (0.86, 0.84, 0.78) : paper
    fill(bg)
    hatch(night ? (0.85, 0.85, 1.0) : ink, alpha: night ? 0.22 : 0.40)
    let torn = tornStrip(width: 54)
    // A faint shadow under the torn edge, then the paper strip.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: col((0, 0, 0), night ? 0.5 : 0.22))
    ctx.addPath(torn); ctx.setFillColor(col(strip)); ctx.fillPath()
    ctx.restoreGState()
    // Faint old map lines on the strip.
    ctx.saveGState()
    ctx.addPath(torn); ctx.clip()
    ctx.setStrokeColor(col(night ? (0.55, 0.53, 0.50) : (0.79, 0.71, 0.56)))
    ctx.setLineWidth(3 * k)
    for y in stride(from: CGFloat(40), through: 180, by: 46) { ctx.move(to: pt(0, y)); ctx.addLine(to: pt(200, y - 8)) }
    for x in stride(from: CGFloat(30), through: 190, by: 52) { ctx.move(to: pt(x, 0)); ctx.addLine(to: pt(x + 6, 200)) }
    ctx.strokePath()
    ctx.restoreGState()
    route(night ? (0.90, 0.52, 0.36) : rust)
    cross(night ? (0.96, 0.93, 0.86) : ink, at: 165, 30)
}

func compassRose() {
    fill((0.949, 0.914, 0.839))
    let c = pt(100, 96)
    ctx.setStrokeColor(col(ink))
    ctx.setLineWidth(3.2 * k)
    ctx.strokeEllipse(in: CGRect(x: c.x - 74 * k, y: c.y - 74 * k, width: 148 * k, height: 148 * k))
    ctx.setLineWidth(1.6 * k)
    ctx.setLineDash(phase: 0, lengths: [2 * k, 5 * k])
    ctx.strokeEllipse(in: CGRect(x: c.x - 64 * k, y: c.y - 64 * k, width: 128 * k, height: 128 * k))
    ctx.setLineDash(phase: 0, lengths: [])
    // Eight-point star.
    let star = CGMutablePath()
    for i in 0..<16 {
        let r: CGFloat = i % 4 == 0 ? 60 : (i % 2 == 0 ? 30 : 11)
        let a = CGFloat(i) * .pi / 8
        let p = CGPoint(x: c.x + sin(a) * r * k, y: c.y + cos(a) * r * k)
        i == 0 ? star.move(to: p) : star.addLine(to: p)
    }
    star.closeSubpath()
    ctx.addPath(star); ctx.setFillColor(col(shaded)); ctx.fillPath()
    ctx.addPath(star); ctx.setStrokeColor(col(ink)); ctx.setLineWidth(3 * k); ctx.setLineJoin(.round); ctx.strokePath()
    // Needles: rust north, ink south.
    let north = CGMutablePath(); north.move(to: pt(100, 36)); north.addLine(to: pt(111, 96)); north.addLine(to: pt(89, 96)); north.closeSubpath()
    let south = CGMutablePath(); south.move(to: pt(100, 156)); south.addLine(to: pt(111, 96)); south.addLine(to: pt(89, 96)); south.closeSubpath()
    ctx.addPath(north); ctx.setFillColor(col(rust)); ctx.fillPath()
    ctx.addPath(south); ctx.setFillColor(col(ink)); ctx.fillPath()
    ctx.setFillColor(col(paper))
    ctx.fillEllipse(in: CGRect(x: c.x - 6 * k, y: c.y - 6 * k, width: 12 * k, height: 12 * k))
    // Fog creeping in at the bottom.
    let fog = CGMutablePath()
    fog.move(to: pt(0, 200)); fog.addLine(to: pt(0, 158))
    var x: CGFloat = 0
    while x <= 200 { fog.addLine(to: pt(x, 158 + sin(x / 16) * 6 + wobble() * 3)); x += 5 }
    fog.addLine(to: pt(200, 200)); fog.closeSubpath()
    ctx.addPath(fog); ctx.setFillColor(col(shaded)); ctx.fillPath()
    hatch(ink, alpha: 0.4, clip: fog)
    ctx.addPath(fog); ctx.setStrokeColor(col(ink)); ctx.setLineWidth(2 * k); ctx.strokePath()
}

func leatherJournal() {
    let leather: RGB = (0.42, 0.275, 0.188), dark: RGB = (0.31, 0.196, 0.133), goldInk: RGB = (0.886, 0.761, 0.494)
    fill(leather)
    hatch(dark, alpha: 0.35, spacing: 6, width: 1.2)
    ctx.setFillColor(col(dark))
    ctx.fill(CGRect(x: 150 * k, y: 0, width: 16 * k, height: s))
    ctx.setStrokeColor(col(goldInk, 0.85))
    ctx.setLineWidth(2.5 * k)
    ctx.setLineDash(phase: 0, lengths: [4 * k, 4 * k])
    ctx.stroke(CGRect(x: 18 * k, y: 18 * k, width: 164 * k, height: 164 * k))
    ctx.setLineDash(phase: 0, lengths: [])
    let c = pt(88, 100)
    ctx.setLineWidth(4.5 * k)
    ctx.strokeEllipse(in: CGRect(x: c.x - 44 * k, y: c.y - 44 * k, width: 88 * k, height: 88 * k))
    let star = CGMutablePath()
    for i in 0..<8 {
        let r: CGFloat = i % 2 == 0 ? 40 : 9
        let a = CGFloat(i) * .pi / 4
        let p = CGPoint(x: c.x + sin(a) * r * k, y: c.y + cos(a) * r * k)
        i == 0 ? star.move(to: p) : star.addLine(to: p)
    }
    star.closeSubpath()
    ctx.addPath(star); ctx.setFillColor(col(goldInk)); ctx.fillPath()
}

switch variant {
case "parchment": compassRose()
case "violet": leatherJournal()
case "ember": tornMap(night: true)
default: tornMap(night: false)
}

// Paper grain over everything.
if let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
    let grain = noise.cropped(to: CGRect(x: 0, y: 0, width: s, height: s))
        .applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0.09, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: 0.35, y: 0.25, z: 0.15, w: 0)])
    if let img = CIContext().createCGImage(grain, from: CGRect(x: 0, y: 0, width: s, height: s)) {
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: s, height: s))
    }
}

guard let image = ctx.makeImage() else { fatalError("no image") }
let opaque = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                       bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
opaque.draw(image, in: CGRect(x: 0, y: 0, width: s, height: s))
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
guard let flat = opaque.makeImage(),
      let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("can't write") }
CGImageDestinationAddImage(dest, flat, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(out.path)")
