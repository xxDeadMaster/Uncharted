import SwiftUI
import CoreImage

// MARK: - Paper cards

/// A card in the journal: cream paper, an ink border and a small printed shadow.
struct JournalCard: ViewModifier {
    var radius: CGFloat = 10
    var tint: Color? = nil
    var opacity: Double = 1
    func body(content: Content) -> some View {
        let r = min(radius, 12)
        content
            .background {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(Theme.surface.opacity(opacity))
                    .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).fill((tint ?? .clear).opacity(0.14)))
            }
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Theme.line, lineWidth: 1.5))
            .background(RoundedRectangle(cornerRadius: r, style: .continuous).fill(Theme.line).offset(x: 3, y: 3))
    }
}

extension View {
    /// Floating card (used over the map). Same paper look as panels.
    func glassCard(_ radius: CGFloat = 24, opacity: Double = 0.97, interactive: Bool = false, tint: Color? = nil) -> some View {
        modifier(JournalCard(radius: radius, tint: tint, opacity: max(opacity, 0.94)))
    }
    func panel(_ radius: CGFloat = 22) -> some View { modifier(JournalCard(radius: radius)) }
}

/// Kept for layout compatibility; paper cards don't need grouping.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View { content }
}

/// A faint paper grain, drawn once.
enum PaperGrain {
    static let image: CGImage? = {
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return nil }
        let rect = CGRect(x: 0, y: 0, width: 256, height: 256)
        let tinted = noise.cropped(to: rect).applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputAVector": CIVector(x: 0.07, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: 0.42, y: 0.32, z: 0.2, w: 0)])
        return CIContext().createCGImage(tinted, from: rect)
    }()
}

/// The journal page behind every screen: paper with a faint grain.
struct AmbientBackground: View {
    var body: some View {
        ZStack {
            Theme.ground
            if let img = PaperGrain.image {
                Image(decorative: img, scale: 2).resizable(resizingMode: .tile)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel()
    }
}

// MARK: - Type helpers

struct Caps: View {
    let text: String
    var color: Color = Theme.label
    var body: some View {
        Text(text.uppercased()).font(Theme.caps).tracking(1.6).foregroundStyle(color)
    }
}

/// A rubber-stamp label: small capitals in a ruled box, slightly tilted.
struct Stamp: View {
    let text: String
    var color: Color = Theme.accent
    var tilt: Double = -3
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold)).tracking(1)
            .foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color, lineWidth: 1.5))
            .rotationEffect(.degrees(tilt))
    }
}

struct SectionLabel: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Caps(text: text)
            Spacer()
            if let trailing { Text(trailing).font(.system(size: 12)).foregroundStyle(Theme.dim) }
        }
        .padding(.top, 8)
    }
}

/// A big thin number with a small unit beside it.
struct Figure: View {
    let value: String
    var unit: String? = nil
    var size: CGFloat = 26
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(Theme.number(size)).tracking(-size * 0.025)
                .contentTransition(.numericText())
            if let unit { Text(unit).font(.system(size: size * 0.5)).foregroundStyle(Theme.dim) }
        }
        .foregroundStyle(Theme.text)
        .lineLimit(1).minimumScaleFactor(0.6)
    }
}

// MARK: - Progress

struct Bar: View {
    var value: Double
    var color: Color = Theme.accent
    var height: CGFloat = 2
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color)
                    .frame(width: max(value > 0 ? height * 2 : 0, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.8), value: value)
    }
}

struct Ring: View {
    var value: Double
    var lineWidth: CGFloat = 2
    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(1, max(0.001, value)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .animation(.easeOut(duration: 0.9), value: value)
    }
}

// MARK: - Tiles

struct StatTile: View {
    let title: String
    let value: String
    var unit: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caps(text: title)
            Figure(value: value, unit: unit, size: 24)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(18)
        .accessibilityElement(children: .combine)
    }
}

/// A thin gold line icon in a dark circle with a hairline ring.
struct Emblem: View {
    let symbol: String
    var lit = true
    var size: CGFloat = 44
    var tint: Color = Theme.accent
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .regular))
            .foregroundStyle(lit ? tint : Theme.dim.opacity(0.6))
            .frame(width: size, height: size)
            .background(Circle().fill(lit ? tint.opacity(0.14) : Theme.raised))
            .overlay(Circle().strokeBorder(lit ? tint.opacity(0.45) : Theme.hairline, lineWidth: 1))
    }
}

/// Primary button: gold capsule, dark text.
struct GoldButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: 14, weight: .semibold)) }
                Text(title).font(Theme.title(17))
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .goldGlass()
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Main button: rust-red ink block with a printed shadow.
    func goldGlass() -> some View {
        self.background {
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.line, lineWidth: 1.5))
        }
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.line).offset(x: 3, y: 3))
    }

    /// Second button: a paper card.
    func clearGlass() -> some View { modifier(JournalCard(radius: 8)) }
}

/// Secondary button: hairline capsule.
struct LineButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: 14, weight: .regular)) }
                Text(title).font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: 50)
            .clearGlass()
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Calm empty state: an emblem, a line of text, an optional action.
struct EmptyState: View {
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing: 12) {
            Emblem(symbol: symbol, lit: false, size: 56)
            Text(title).font(Theme.title(17)).foregroundStyle(Theme.text)
            Text(detail).font(.system(size: 14)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
        }
        .padding(.vertical, 28).padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .panel()
    }
}

extension TravelMode {
    var shortLabel: String {
        switch self {
        case .stationary: return "Still"
        case .walking: return "On foot"
        case .driving: return "Driving"
        case .flying: return "Flying"
        }
    }
}

/// A banner that slides in for level-ups, badges and treasures.
struct CelebrationBanner: View {
    let c: GameStore.Celebration
    var body: some View {
        HStack(spacing: 14) {
            Emblem(symbol: c.symbol, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.title).font(Theme.title(16)).foregroundStyle(Theme.text)
                Text(c.detail).font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(10)
        .rotationEffect(.degrees(-0.6))
    }
}

/// The journal's tab bar: words in serif along the bottom, the current one underlined in rust.
struct FloatingTabBar: View {
    @Binding var selection: Int
    let items: [(symbol: String, label: String)]

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.line).frame(height: 1.5)
            HStack(spacing: 0) {
                ForEach(items.indices, id: \.self) { i in
                    let on = selection == i
                    Button {
                        if selection != i {
                            UISelectionFeedbackGenerator().selectionChanged()
                            selection = i
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Text(items[i].label)
                                .font(.system(size: 15, weight: on ? .semibold : .regular, design: .serif))
                                .foregroundStyle(on ? Theme.accent : Theme.dim)
                            Rectangle().fill(on ? Theme.accent : .clear).frame(height: 2).padding(.horizontal, 6)
                        }
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(items[i].label)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.bottom, 4)
        }
        .background(Theme.raised.opacity(0.75).background(Theme.ground).ignoresSafeArea(edges: .bottom))
    }
}

/// Slim live status: how you're moving inside today's goal ring, today's new area, streak and Shards.
/// On iOS 26 it sits in the tab bar's accessory slot on every tab; before that it floats on the map.
struct StatusStrip: View {
    var compact = false
    var onTap: () -> Void = {}
    @ObservedObject private var tracker = Tracker.shared
    @ObservedObject private var game = GameStore.shared
    @ObservedObject private var explorer = Explorer.shared

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: compact ? 10 : 12) {
                GoalRing(value: explorer.goalFraction, size: compact ? 24 : 28, color: tracker.mode.color) {
                    Image(systemName: explorer.goalFraction >= 1 ? "checkmark" : tracker.mode.symbol)
                        .font(.system(size: compact ? 10 : 11, weight: .regular))
                        .foregroundStyle(tracker.mode == .stationary && explorer.goalFraction < 1 ? Theme.dim : tracker.mode.color)
                }
                if !compact {
                    Text(tracker.hasAny ? tracker.mode.shortLabel : "Location off")
                        .font(.system(size: 14)).foregroundStyle(Theme.text)
                }
                Spacer(minLength: 4)
                Text("+" + Units.area(game.today))
                    .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(Theme.text)
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 16)
                if !compact {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill").font(.system(size: 11, weight: .regular)).foregroundStyle(Theme.streak)
                        Text("\(game.streak)").font(.system(size: 14, weight: .semibold)).monospacedDigit()
                            .foregroundStyle(Theme.text)
                    }
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 16)
                }
                ShardLabel(amount: explorer.state.shards, size: 14)
            }
            .padding(.horizontal, compact ? 12 : 14)
            .frame(height: compact ? 36 : 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.4), value: game.today)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tracker.mode.label). \(Units.area(game.today)) uncovered today, \(Int(explorer.goalFraction * 100)) percent of your goal. \(game.streak)-day streak. \(explorer.state.shards) Shards.")
    }
}

/// A thin gold ring that fills as today's goal is met.
struct GoalRing<Content: View>: View {
    var value: Double
    var size: CGFloat = 28
    var color: Color = Theme.accent
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 2.5)
            Circle().trim(from: 0, to: min(1, max(0.001, value)))
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            content
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.9), value: value)
    }
}

/// The Shard mark and an amount, in gold.
struct ShardLabel: View {
    var amount: Int
    var size: CGFloat = 14
    var body: some View {
        HStack(spacing: 4) {
            ShardMark(size: size * 0.72)
            Text(amount.formatted()).font(.system(size: size, weight: .semibold)).monospacedDigit()
                .contentTransition(.numericText())
        }
        .foregroundStyle(Theme.gold)
        .animation(.easeOut, value: amount)
    }
}

/// The Shard: a small faceted gem.
struct ShardMark: View {
    var size: CGFloat = 10
    var body: some View {
        Image(systemName: "diamond.fill")
            .font(.system(size: size, weight: .regular))
            .accessibilityHidden(true)
    }
}

@available(iOS 26.0, *)
struct AccessoryStrip: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    var onTap: () -> Void
    var body: some View {
        StatusStrip(compact: placement == .inline, onTap: onTap)
    }
}
