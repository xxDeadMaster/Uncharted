// Draws Uncharted's app icon (1024x1024 PNG) during the GitHub build:
// Obsidian: a black globe half hidden in smoke, with a fine gold trail and a gold point.
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let s = CGFloat(size)
let space = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("no context")
}

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r, g, b, a])!
}

// Variants: obsidian (default), parchment, aurora, ember.
let variant = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "obsidian"
typealias RGB = (CGFloat, CGFloat, CGFloat)
struct Palette { let bg: (RGB, RGB); let sea: (RGB, RGB); let accent: RGB; let fog: RGB }
let palette: Palette = {
    switch variant {
    case "parchment":
        return Palette(bg: ((0.95, 0.90, 0.80), (0.80, 0.70, 0.54)), sea: ((0.90, 0.84, 0.72), (0.74, 0.63, 0.46)),
                       accent: (0.45, 0.26, 0.10), fog: (0.97, 0.94, 0.86))
    case "aurora":
        return Palette(bg: ((0.08, 0.10, 0.22), (0.02, 0.03, 0.08)), sea: ((0.10, 0.16, 0.30), (0.03, 0.05, 0.12)),
                       accent: (0.35, 0.92, 0.78), fog: (0.40, 0.28, 0.62))
    case "ember":
        return Palette(bg: ((0.12, 0.06, 0.05), (0.03, 0.02, 0.02)), sea: ((0.16, 0.09, 0.07), (0.05, 0.03, 0.03)),
                       accent: (1.0, 0.48, 0.15), fog: (0.40, 0.14, 0.07))
    default:
        return Palette(bg: ((0.085, 0.09, 0.10), (0.015, 0.016, 0.02)), sea: ((0.13, 0.135, 0.15), (0.035, 0.037, 0.045)),
                       accent: (0.91, 0.76, 0.48), fog: (0.36, 0.37, 0.40))
    }
}()
func pc(_ v: RGB, _ a: CGFloat = 1) -> CGColor { color(v.0, v.1, v.2, a) }
let A = palette.accent

// Background: deep navy
let bg = CGGradient(colorsSpace: space,
                    colors: [pc(palette.bg.0), pc(palette.bg.1)] as CFArray,
                    locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

let center = CGPoint(x: s / 2, y: s / 2)
let r = s * 0.36

// Globe
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
ctx.clip()
let sea = CGGradient(colorsSpace: space,
                     colors: [pc(palette.sea.0), pc(palette.sea.1)] as CFArray,
                     locations: [0, 1])!
ctx.drawRadialGradient(sea, startCenter: CGPoint(x: center.x - r * 0.3, y: center.y + r * 0.3), startRadius: 0,
                       endCenter: center, endRadius: r, options: [.drawsAfterEndLocation])
// Latitude / longitude lines
ctx.setStrokeColor(pc(A, 0.16))
ctx.setLineWidth(3)
for f in [-0.6, -0.3, 0.0, 0.3, 0.6] {
    let y = center.y + r * CGFloat(f)
    let half = sqrt(max(0, r * r - (y - center.y) * (y - center.y)))
    ctx.move(to: CGPoint(x: center.x - half, y: y)); ctx.addLine(to: CGPoint(x: center.x + half, y: y))
}
for f in [0.35, 0.7] {
    ctx.addEllipse(in: CGRect(x: center.x - r * CGFloat(f), y: center.y - r, width: r * 2 * CGFloat(f), height: r * 2))
}
ctx.move(to: CGPoint(x: center.x, y: center.y - r)); ctx.addLine(to: CGPoint(x: center.x, y: center.y + r))
ctx.strokePath()

// Fog over the top-right half: soft clouds
for (dx, dy, cr, a) in [(0.25, 0.35, 0.42, 0.95), (0.55, 0.05, 0.40, 0.95), (-0.05, 0.62, 0.36, 0.9),
                        (0.45, 0.55, 0.32, 0.95), (0.75, 0.40, 0.30, 0.9)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
    let c = CGPoint(x: center.x + r * dx, y: center.y + r * dy)
    let fog = CGGradient(colorsSpace: space,
                         colors: [pc(palette.fog, a * 0.9), pc(palette.fog, a * 0.65), pc(palette.fog, 0)] as CFArray,
                         locations: [0, 0.6, 1])!
    ctx.drawRadialGradient(fog, startCenter: c, startRadius: 0, endCenter: c, endRadius: r * cr,
                           options: [])
}
ctx.restoreGState()

// Rim
ctx.setStrokeColor(pc(A, 0.85))
ctx.setLineWidth(5)
ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))

// Trail (dashed teal) curving up into the fog
ctx.setStrokeColor(pc(A))
ctx.setLineWidth(9)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0, lengths: [])
ctx.move(to: CGPoint(x: center.x - r * 0.75, y: center.y - r * 0.55))
ctx.addCurve(to: CGPoint(x: center.x + r * 0.18, y: center.y + r * 0.12),
             control1: CGPoint(x: center.x - r * 0.2, y: center.y - r * 0.75),
             control2: CGPoint(x: center.x - r * 0.25, y: center.y + r * 0.1))
ctx.strokePath()
ctx.setLineDash(phase: 0, lengths: [])

// Gold pin at the end of the trail
let pin = CGPoint(x: center.x + r * 0.18, y: center.y + r * 0.12)
ctx.setFillColor(pc(A, 0.18))
ctx.fillEllipse(in: CGRect(x: pin.x - 70, y: pin.y - 70, width: 140, height: 140))
ctx.setFillColor(pc(A))
ctx.fillEllipse(in: CGRect(x: pin.x - 26, y: pin.y - 26, width: 52, height: 52))

guard let image = ctx.makeImage() else { fatalError("no image") }
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("can't write")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(out.path)")
