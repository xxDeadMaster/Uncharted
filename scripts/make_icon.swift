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

// Background: deep navy
let bg = CGGradient(colorsSpace: space,
                    colors: [color(0.085, 0.09, 0.10), color(0.015, 0.016, 0.02)] as CFArray,
                    locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

let center = CGPoint(x: s / 2, y: s / 2)
let r = s * 0.36

// Globe
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
ctx.clip()
let sea = CGGradient(colorsSpace: space,
                     colors: [color(0.13, 0.135, 0.15), color(0.035, 0.037, 0.045)] as CFArray,
                     locations: [0, 1])!
ctx.drawRadialGradient(sea, startCenter: CGPoint(x: center.x - r * 0.3, y: center.y + r * 0.3), startRadius: 0,
                       endCenter: center, endRadius: r, options: [.drawsAfterEndLocation])
// Latitude / longitude lines
ctx.setStrokeColor(color(0.91, 0.76, 0.48, 0.16))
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
                         colors: [color(0.36, 0.37, 0.40, a * 0.9), color(0.22, 0.23, 0.25, a * 0.7), color(0.22, 0.23, 0.25, 0)] as CFArray,
                         locations: [0, 0.6, 1])!
    ctx.drawRadialGradient(fog, startCenter: c, startRadius: 0, endCenter: c, endRadius: r * cr,
                           options: [])
}
ctx.restoreGState()

// Rim
ctx.setStrokeColor(color(0.91, 0.76, 0.48, 0.85))
ctx.setLineWidth(5)
ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))

// Trail (dashed teal) curving up into the fog
ctx.setStrokeColor(color(0.91, 0.76, 0.48))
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
ctx.setFillColor(color(0.91, 0.76, 0.48, 0.18))
ctx.fillEllipse(in: CGRect(x: pin.x - 70, y: pin.y - 70, width: 140, height: 140))
ctx.setFillColor(color(0.91, 0.76, 0.48))
ctx.fillEllipse(in: CGRect(x: pin.x - 26, y: pin.y - 26, width: 52, height: 52))

guard let image = ctx.makeImage() else { fatalError("no image") }
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("can't write")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(out.path)")
