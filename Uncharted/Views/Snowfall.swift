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
