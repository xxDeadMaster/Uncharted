import SwiftUI

/// Snowflakes drifting down over the map. Stops when Reduce Motion is on.
struct Snowfall: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var count = 90

    private struct Flake {
        let x: Double, speed: Double, sway: Double, phase: Double, size: Double, alpha: Double, offset: Double
    }

    private let flakes: [Flake] = {
        var seed: UInt64 = 0x5EED_F1A4E
        func r() -> Double {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Double(seed % 10_000) / 10_000
        }
        return (0..<140).map { _ in
            let depth = r()                                    // near flakes are bigger, faster, brighter
            return Flake(x: r(), speed: 22 + depth * 55, sway: 6 + r() * 16, phase: r() * 6.28,
                         size: 1.2 + depth * 2.8, alpha: 0.35 + depth * 0.55, offset: r())
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let h = size.height + 20
                for f in flakes.prefix(count) {
                    let y = (f.offset * h + t * f.speed).truncatingRemainder(dividingBy: h) - 10
                    let x = f.x * size.width + sin(t * 0.8 + f.phase) * f.sway
                    let rect = CGRect(x: x - f.size / 2, y: y - f.size / 2, width: f.size, height: f.size)
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(f.alpha)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Rain streaks over the map (heavier, with flashes, in a storm).
struct Rainfall: View {
    var storm = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Drop { let x: Double, speed: Double, length: Double, alpha: Double, offset: Double }
    private let drops: [Drop] = {
        var seed: UInt64 = 0xBADD_CAFE
        func r() -> Double { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Double(seed % 10_000) / 10_000 }
        return (0..<160).map { _ in
            let d = r()
            return Drop(x: r(), speed: 520 + d * 420, length: 10 + d * 16, alpha: 0.18 + d * 0.35, offset: r())
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let h = size.height + 40
                for d in drops.prefix(storm ? 160 : 110) {
                    let y = (d.offset * h + t * d.speed).truncatingRemainder(dividingBy: h) - 20
                    let x = d.x * (size.width + 60) - 30 - (y / size.height) * 30
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x - d.length * 0.18, y: y + d.length))
                    ctx.stroke(p, with: .color(Color(red: 0.75, green: 0.83, blue: 1.0).opacity(d.alpha)), lineWidth: 1)
                }
                // Now and then, lightning.
                if storm && Int(t * 10) % 97 < 2 {
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.12)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Slow-drifting mist over the map on foggy days.
struct Mist: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                guard let img = FogTextures.clouds.map({ Image(decorative: $0, scale: 1) }) else { return }
                let t = tl.date.timeIntervalSinceReferenceDate
                let side = max(size.width, size.height) * 1.3
                let dx = CGFloat((t * 8).truncatingRemainder(dividingBy: Double(side)))
                ctx.opacity = 0.22
                for i in -1...1 {
                    ctx.draw(img, in: CGRect(x: CGFloat(i) * side - dx, y: -size.height * 0.1, width: side, height: side))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
