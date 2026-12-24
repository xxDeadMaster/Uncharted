// Draws Uncharted's app icon (1024x1024 PNG) during the GitHub build:
// a dark globe, half hidden under soft fog, with a glowing teal trail and a gold pin.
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
                    colors: [color(0.09, 0.14, 0.22), color(0.03, 0.05, 0.10)] as CFArray,
                    locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

let center = CGPoint(x: s / 2, y: s / 2)
let r = s * 0.36

// Globe
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
ctx.clip()
let sea = CGGradient(colorsSpace: space,
                     colors: [color(0.14, 0.30, 0.42), color(0.07, 0.15, 0.24)] as CFArray,
                     locations: [0, 1])!
ctx.drawRadialGradient(sea, startCenter: CGPoint(x: center.x - r * 0.3, y: center.y + r * 0.3), startRadius: 0,
                       endCenter: center, endRadius: r, options: [.drawsAfterEndLocation])
// Latitude / longitude lines
ctx.setStrokeColor(color(0.55, 0.80, 0.85, 0.25))
ctx.setLineWidth(6)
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
                         colors: [color(0.86, 0.89, 0.94, a), color(0.70, 0.75, 0.83, a * 0.85), color(0.70, 0.75, 0.83, 0)] as CFArray,
                         locations: [0, 0.6, 1])!
    ctx.drawRadialGradient(fog, startCenter: c, startRadius: 0, endCenter: c, endRadius: r * cr,
                           options: [])
}
ctx.restoreGState()

// Rim
ctx.setStrokeColor(color(0.24, 0.84, 0.77, 0.9))
ctx.setLineWidth(14)
ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))

// Trail (dashed teal) curving up into the fog
ctx.setStrokeColor(color(0.24, 0.84, 0.77))
ctx.setLineWidth(26)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0, lengths: [2, 52])
ctx.move(to: CGPoint(x: center.x - r * 0.75, y: center.y - r * 0.55))
ctx.addCurve(to: CGPoint(x: center.x + r * 0.18, y: center.y + r * 0.12),
             control1: CGPoint(x: center.x - r * 0.2, y: center.y - r * 0.75),
             control2: CGPoint(x: center.x - r * 0.25, y: center.y + r * 0.1))
ctx.strokePath()
ctx.setLineDash(phase: 0, lengths: [])

// Gold pin at the end of the trail
let pin = CGPoint(x: center.x + r * 0.18, y: center.y + r * 0.12)
ctx.setFillColor(color(1.0, 0.76, 0.29, 0.30))
ctx.fillEllipse(in: CGRect(x: pin.x - 64, y: pin.y - 64, width: 128, height: 128))
ctx.setFillColor(color(1.0, 0.76, 0.29))
ctx.fillEllipse(in: CGRect(x: pin.x - 38, y: pin.y - 38, width: 76, height: 76))
ctx.setFillColor(color(1, 1, 1))
ctx.fillEllipse(in: CGRect(x: pin.x - 14, y: pin.y - 14, width: 28, height: 28))

guard let image = ctx.makeImage() else { fatalError("no image") }
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("can't write")
}
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(out.path)")
