import SwiftUI

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct Bar: View {
    var value: Double
    var color: Color = Theme.teal
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(color)
                    .frame(width: max(value > 0 ? height : 0, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .bold))
            .tracking(0.4)
            .foregroundStyle(Theme.dim)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(Theme.dim)
            Text(value).font(Theme.display(20)).foregroundStyle(Theme.text)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct IconTile: View {
    let symbol: String
    let color: Color
    var foreground: Color = Color(white: 0.08)
    var size: CGFloat = 44
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(color, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

extension Treasure.Kind {
    var color: Color {
        switch self {
        case .chest: return Theme.gold
        case .gem: return Color(red: 0.62, green: 0.45, blue: 1)
        case .landmark: return Color(red: 0.29, green: 0.55, blue: 0.95)
        }
    }
}

extension TravelMode {
    var color: Color {
        switch self {
        case .flying: return Color(red: 0.18, green: 0.31, blue: 0.49)
        case .driving: return Color(red: 0.29, green: 0.23, blue: 0.12)
        default: return Color(red: 0.12, green: 0.29, blue: 0.27)
        }
    }
    var tint: Color {
        switch self {
        case .flying: return Color(red: 0.81, green: 0.89, blue: 1)
        case .driving: return Color(red: 1, green: 0.85, blue: 0.54)
        default: return Color(red: 0.61, green: 0.95, blue: 0.90)
        }
    }
}

/// A banner that slides in for level-ups, badges and treasures.
struct CelebrationBanner: View {
    let c: GameStore.Celebration
    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: c.symbol, color: Theme.gold, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.title).font(.system(size: 15, weight: .bold))
                Text(c.detail).font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.overlay, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.gold.opacity(0.6), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
    }
}
