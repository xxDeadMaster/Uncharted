import SwiftUI

// MARK: - Glass

/// Glass panel: Apple's Liquid Glass on iOS 26, smoked glass with a hairline edge before that.
struct GlassPanel: ViewModifier {
    var radius: CGFloat = 24
    var opacity: Double = 0.62
    var interactive = false
    var tint: Color? = nil

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(glass, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            content
                .background {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill((tint ?? Theme.surface).opacity(tint == nil ? opacity : 0.9)))
                }
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var g = Glass.regular
        if let tint { g = g.tint(tint) }
        if interactive { g = g.interactive() }
        return g
    }
}

/// Panel for list screens: glass on iOS 26 (over the ambient backdrop), solid before that.
struct Panel: ViewModifier {
    var radius: CGFloat = 22
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            content
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        }
    }
}

extension View {
    func glassCard(_ radius: CGFloat = 24, opacity: Double = 0.62, interactive: Bool = false, tint: Color? = nil) -> some View {
        modifier(GlassPanel(radius: radius, opacity: opacity, interactive: interactive, tint: tint))
    }
    func panel(_ radius: CGFloat = 22) -> some View { modifier(Panel(radius: radius)) }
}

/// Groups glass shapes so they blend into each other on iOS 26.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content
    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

/// Dark backdrop with drifting smoke and a faint gold glow, so glass panels have something to refract.
struct AmbientBackground: View {
    var body: some View {
        ZStack {
            Theme.ground
            if let img = FogTextures.clouds {
                Image(decorative: img, scale: 1)
                    .resizable(resizingMode: .tile)
                    .opacity(0.35)
            }
            RadialGradient(colors: [Theme.accent.opacity(0.10), .clear], center: .topTrailing, startRadius: 0, endRadius: 420)
            LinearGradient(colors: [.clear, Theme.ground.opacity(0.85)], startPoint: .top, endPoint: .bottom)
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
    var color: Color = Theme.dim
    var body: some View {
        Text(text.uppercased()).font(Theme.caps).tracking(1.4).foregroundStyle(color)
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
            .font(.system(size: size * 0.38, weight: .light))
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
                Text(title).font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .goldGlass()
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// Gold capsule: tinted Liquid Glass on iOS 26, solid gold before.
    @ViewBuilder func goldGlass() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(Theme.accent).interactive(), in: Capsule())
        } else {
            self.background(Theme.accent, in: Capsule())
        }
    }

    /// Clear capsule: Liquid Glass on iOS 26, hairline outline before.
    @ViewBuilder func clearGlass() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            self.background(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
        }
    }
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
                Text(c.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                Text(c.detail).font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(22, opacity: 0.75)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.accent.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
    }
}

/// Floating glass tab bar (icons only, labels for VoiceOver).
struct FloatingTabBar: View {
    @Binding var selection: Int
    let items: [(symbol: String, label: String)]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                let on = selection == i
                Button {
                    if selection != i {
                        UISelectionFeedbackGenerator().selectionChanged()
                        selection = i
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: items[i].symbol)
                            .font(.system(size: 19, weight: on ? .regular : .light))
                            .foregroundStyle(on ? Theme.accent : Theme.dim)
                        Circle().fill(on ? Theme.accent : .clear).frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(items[i].label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .frame(width: 280, height: 62)
        .glassCard(31, opacity: 0.72)
        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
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
                    .font(.system(size: 14, weight: .light)).monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(Theme.text)
                Rectangle().fill(Theme.hairline).frame(width: 1, height: 16)
                if !compact {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill").font(.system(size: 11, weight: .regular)).foregroundStyle(Theme.streak)
                        Text("\(game.streak)").font(.system(size: 14, weight: .light)).monospacedDigit()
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
            Text(amount.formatted()).font(.system(size: size, weight: .light)).monospacedDigit()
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
