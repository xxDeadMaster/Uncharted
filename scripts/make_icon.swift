// Draws Uncharted's app icon (1024x1024 PNG) during the GitHub build.
// "Reveal": a glowing path cuts through the fog and shows the streets underneath.
// Variants: aurora (main icon), parchment, aurora2 (violet), ember — passed as the second argument.
import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let s = CGFloat(size)
let space = CGColorSpaceCreateDeviceRGB()

func makeContext() -> CGContext {
    guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        fatalError("no context")
    }
    return ctx
}

typealias RGB = (CGFloat, CGFloat, CGFloat)
func col(_ v: RGB, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: space, components: [v.0, v.1, v.2, a])! }

struct Palette {
    let bgTop: RGB, bgBottom: RGB      // under the fog
    let streets: RGB                   // street lines
    let fogLight: RGB, fogDark: RGB    // the fog
    let trailA: RGB, trailB: RGB       // glowing path, start → end
    let dot: RGB                       // the marker
}

let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "aurora"
let p: Palette = {
    switch variant {
    case "parchment":
        return Palette(bgTop: (0.93, 0.87, 0.74), bgBottom: (0.80, 0.69, 0.50), streets: (0.55, 0.38, 0.20),
                       fogLight: (0.98, 0.95, 0.88), fogDark: (0.86, 0.79, 0.66),
                       trailA: (0.62, 0.32, 0.12), trailB: (0.45, 0.22, 0.08), dot: (0.30, 0.14, 0.05))
    case "violet":
        return Palette(bgTop: (0.16, 0.10, 0.34), bgBottom: (0.06, 0.04, 0.14), streets: (0.55, 0.45, 0.95),
                       fogLight: (0.24, 0.20, 0.36), fogDark: (0.07, 0.06, 0.12),
                       trailA: (1.0, 0.49, 0.70), trailB: (0.75, 0.52, 0.99), dot: (1.0, 0.94, 0.98))
    case "ember":
        return Palette(bgTop: (0.22, 0.08, 0.05), bgBottom: (0.08, 0.03, 0.02), streets: (0.85, 0.35, 0.12),
                       fogLight: (0.22, 0.18, 0.17), fogDark: (0.06, 0.05, 0.05),
                       trailA: (1.0, 0.70, 0.30), trailB: (1.0, 0.42, 0.15), dot: (1.0, 0.95, 0.85))
    default: // aurora: teal streets, blue→teal trail, deep navy-violet
        return Palette(bgTop: (0.06, 0.17, 0.22), bgBottom: (0.03, 0.08, 0.11), streets: (0.17, 0.55, 0.60),
                       fogLight: (0.20, 0.21, 0.27), fogDark: (0.05, 0.055, 0.08),
                       trailA: (0.43, 0.55, 1.0), trailB: (0.31, 0.85, 0.77), dot: (0.92, 1.0, 0.98))
    }
}()

// The path, in a 200-unit design space (y up), scaled to the icon.
let k = s / 200
func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: (200 - y) * k) }
func trailPath() -> CGPath {
    let path = CGMutablePath()
    path.move(to: pt(26, 186))
    path.addCurve(to: pt(85, 100), control1: pt(60, 140), control2: pt(40, 110))
    path.addCurve(to: pt(152, 40), control1: pt(130, 90), control2: pt(140, 70))
    return path
}

let ctx = makeContext()

// 1. The world underneath: gradient and streets.
let bg = CGGradient(colorsSpace: space, colors: [col(p.bgTop), col(p.bgBottom)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
ctx.setStrokeColor(col(p.streets, 0.9))
ctx.setLineCap(.round)
for (w, coords) in [(26.0, [(0.0, 62.0, 200.0, 50.0), (0.0, 124.0, 200.0, 116.0), (0.0, 172.0, 200.0, 168.0)]),
                    (20.0, [(48.0, 0.0, 56.0, 200.0), (112.0, 0.0, 106.0, 200.0), (166.0, 0.0, 170.0, 200.0)])] as [(CGFloat, [(CGFloat, CGFloat, CGFloat, CGFloat)])] {
    ctx.setLineWidth(w)
    for c in coords { ctx.move(to: pt(c.0, c.1)); ctx.addLine(to: pt(c.2, c.3)) }
    ctx.strokePath()
}

// 2. The fog: soft noise, with the path cut out of it.
let fogCtx = makeContext()
let ci = CIContext()
if let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
    let blurred = noise.cropped(to: CGRect(x: 0, y: 0, width: 400, height: 400))
        .applyingGaussianBlur(sigma: 9)
        .cropped(to: CGRect(x: 20, y: 20, width: 360, height: 360))
        .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0, kCIInputContrastKey: 3.0])
        .applyingFilter("CIFalseColor", parameters: ["inputColor0": CIColor(red: p.fogDark.0, green: p.fogDark.1, blue: p.fogDark.2),
                                                     "inputColor1": CIColor(red: p.fogLight.0, green: p.fogLight.1, blue: p.fogLight.2)])
    if let img = ci.createCGImage(blurred, from: CGRect(x: 20, y: 20, width: 360, height: 360)) {
        fogCtx.interpolationQuality = .high
        fogCtx.draw(img, in: CGRect(x: 0, y: 0, width: s, height: s))
    }
} else {
    fogCtx.setFillColor(col(p.fogDark))
    fogCtx.fill(CGRect(x: 0, y: 0, width: s, height: s))
}
// Soft-edged cut: wide faint strokes, then narrower solid ones.
fogCtx.setBlendMode(.destinationOut)
fogCtx.setLineCap(.round)
fogCtx.setLineJoin(.round)
for (w, a) in [(250.0, 0.12), (225.0, 0.18), (200.0, 0.25), (180.0, 0.4), (160.0, 0.6), (140.0, 1.0)] as [(CGFloat, CGFloat)] {
    fogCtx.addPath(trailPath())
    fogCtx.setLineWidth(w)
    fogCtx.setStrokeColor(col((0, 0, 0), a))
    fogCtx.strokePath()
}
if let fog = fogCtx.makeImage() { ctx.draw(fog, in: CGRect(x: 0, y: 0, width: s, height: s)) }

// 3. The glowing path: a wide blurred glow, then a crisp gradient line.
func strokeGradient(width: CGFloat, alpha: CGFloat) {
    ctx.saveGState()
    ctx.addPath(trailPath())
    ctx.setLineWidth(width)
    ctx.setLineCap(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let g = CGGradient(colorsSpace: space, colors: [col(p.trailA, alpha), col(p.trailB, alpha)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: pt(26, 186), end: pt(152, 40), options: [])
    ctx.restoreGState()
}
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 60, color: col(p.trailB, 0.9))
strokeGradient(width: 34, alpha: 0.45)
ctx.restoreGState()
strokeGradient(width: 18, alpha: 1)

// 4. The marker at the end of the path.
let end = pt(152, 40)
let halo = CGGradient(colorsSpace: space, colors: [col(p.trailB, 0.55), col(p.trailB, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(halo, startCenter: end, startRadius: 0, endCenter: end, endRadius: 120, options: [])
ctx.setShadow(offset: .zero, blur: 30, color: col(p.trailB, 1))
ctx.setFillColor(col(p.dot))
ctx.fillEllipse(in: CGRect(x: end.x - 40, y: end.y - 40, width: 80, height: 80))

// Save (opaque, as iOS wants).
guard let image = ctx.makeImage() else { fatalError("no image") }
let opaque = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                       bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
opaque.draw(image, in: CGRect(x: 0, y: 0, width: s, height: s))
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
guard let flat = opaque.makeImage(),
      let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("can't write")
}
CGImageDestinationAddImage(dest, flat, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(out.path)")
