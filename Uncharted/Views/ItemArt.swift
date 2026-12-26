import SwiftUI

/// A small picture of a map design: its colors, its texture feel, and a cleared path through it.
struct MapSwatch: View {
    let style: FogStyle
    var body: some View {
        ZStack {
            LinearGradient(colors: style.swatch, startPoint: .topLeading, endPoint: .bottomTrailing)
            if style == .scanner || style == .neon || style == .blueprint {
                Canvas { ctx, size in
                    var p = Path()
                    let step: CGFloat = style == .neon ? 11 : 9
                    stride(from: 0.0, through: size.width, by: step).forEach { x in p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)) }
                    stride(from: 0.0, through: size.height, by: step).forEach { y in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
                    let line = style == .neon ? Color(red: 0.95, green: 0.2, blue: 0.7).opacity(0.35) : (style == .blueprint ? Color.white.opacity(0.22) : Theme.accent.opacity(0.25))
                    ctx.stroke(p, with: .color(line), lineWidth: 0.5)
                }
            }
            if let tex = texture {
                Image(decorative: tex, scale: 2).resizable(resizingMode: .tile).opacity(0.8)
            }
            // The cleared path.
            Canvas { ctx, size in
                var p = Path()
                p.move(to: CGPoint(x: -4, y: size.height * 0.78))
                p.addCurve(to: CGPoint(x: size.width + 4, y: size.height * 0.22),
                           control1: CGPoint(x: size.width * 0.35, y: size.height * 0.95),
                           control2: CGPoint(x: size.width * 0.55, y: size.height * 0.05))
                ctx.stroke(p, with: .color(clearColor), style: StrokeStyle(lineWidth: max(6, size.height * 0.16), lineCap: .round))
                if let rim = rimColor {
                    ctx.stroke(p, with: .color(rim), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var texture: CGImage? {
        switch style {
        case .clouds: return FogTextures.clouds
        case .treasure: return FogTextures.paper
        case .snow: return FogTextures.snow
        case .ink: return FogTextures.ink
        case .ocean: return FogTextures.ocean
        case .ember: return FogTextures.ember
        case .aurora: return FogTextures.aurora
        case .gilded: return FogTextures.gilded
        case .haunted: return FogTextures.haunted
        case .blossom: return FogTextures.blossom
        case .desert: return FogTextures.desert
        case .jungle: return FogTextures.jungle
        case .starfield: return FogTextures.starfield
        case .blueprint: return nil
        case .scanner, .neon: return nil
        }
    }
    private var clearColor: Color { style.lightMap ? Color(white: 0.96) : Color(red: 0.13, green: 0.14, blue: 0.16) }
    private var rimColor: Color? {
        switch style {
        case .scanner: return Theme.accent.opacity(0.6)
        case .neon: return Color(red: 0.3, green: 0.9, blue: 1)
        case .ember, .haunted: return Color(red: 1, green: 0.45, blue: 0.12)
        case .blueprint: return .white.opacity(0.8)
        default: return nil
        }
    }
}

/// The ring around your profile photo.
struct FrameRing: View {
    let frame: String
    var size: CGFloat
    var body: some View {
        let w = max(3, size * 0.045)
        switch frame {
        case "silver":
            Circle().strokeBorder(AngularGradient(colors: [Color(white: 0.92), Color(white: 0.55), Color(white: 0.95), Color(white: 0.5), Color(white: 0.92)], center: .center), lineWidth: w)
        case "gold":
            Circle().strokeBorder(AngularGradient(colors: Self.goldTones, center: .center), lineWidth: w)
                .shadow(color: Theme.gold.opacity(0.35), radius: size * 0.12)
        case "ember":
            Circle().strokeBorder(AngularGradient(colors: [Color(red: 1, green: 0.6, blue: 0.2), Color(red: 0.75, green: 0.12, blue: 0.05), Color(red: 1, green: 0.45, blue: 0.1), Color(red: 0.55, green: 0.08, blue: 0.04), Color(red: 1, green: 0.6, blue: 0.2)], center: .center), lineWidth: w)
                .shadow(color: Color(red: 1, green: 0.35, blue: 0.1).opacity(0.45), radius: size * 0.12)
        case "aurora":
            Circle().strokeBorder(AngularGradient(colors: [Color(red: 0.25, green: 0.9, blue: 0.75), Color(red: 0.55, green: 0.35, blue: 0.95), Color(red: 1, green: 0.45, blue: 0.7), Color(red: 0.25, green: 0.9, blue: 0.75)], center: .center), lineWidth: w)
                .shadow(color: Color(red: 0.4, green: 0.8, blue: 0.9).opacity(0.4), radius: size * 0.12)
        case "royal":
            ZStack {
                Circle().strokeBorder(Color(red: 0.35, green: 0.15, blue: 0.55), lineWidth: w * 1.8)
                Circle().strokeBorder(AngularGradient(colors: Self.goldTones, center: .center), lineWidth: w).padding(w * 0.4)
            }
            .shadow(color: Theme.gold.opacity(0.4), radius: size * 0.12)
        case "frost":
            Circle().strokeBorder(AngularGradient(colors: [Color(red: 0.9, green: 0.97, blue: 1), Color(red: 0.55, green: 0.80, blue: 0.98), Color(red: 1, green: 1, blue: 1), Color(red: 0.45, green: 0.72, blue: 0.95), Color(red: 0.9, green: 0.97, blue: 1)], center: .center), lineWidth: w)
                .shadow(color: Color(red: 0.6, green: 0.85, blue: 1).opacity(0.5), radius: size * 0.1)
        case "laurel":
            ZStack {
                Circle().strokeBorder(Color(red: 0.25, green: 0.55, blue: 0.33), lineWidth: w * 0.6)
                ForEach(0..<18, id: \.self) { i in
                    Ellipse()
                        .fill(LinearGradient(colors: [Color(red: 0.55, green: 0.85, blue: 0.55), Color(red: 0.22, green: 0.55, blue: 0.30)], startPoint: .top, endPoint: .bottom))
                        .frame(width: w * 1.1, height: w * 2.2)
                        .rotationEffect(.degrees(35))
                        .offset(y: -size / 2 + w * 0.6)
                        .rotationEffect(.degrees(Double(i) * 20))
                }
            }
        case "compass":
            ZStack {
                Circle().strokeBorder(AngularGradient(colors: Self.goldTones, center: .center), lineWidth: w)
                ForEach(0..<24, id: \.self) { i in
                    Capsule().fill(Color(red: 0.25, green: 0.16, blue: 0.06).opacity(0.75))
                        .frame(width: max(1, w * 0.18), height: i % 6 == 0 ? w * 0.9 : w * 0.5)
                        .offset(y: -size / 2 + w / 2)
                        .rotationEffect(.degrees(Double(i) * 15))
                }
            }
            .shadow(color: Theme.gold.opacity(0.3), radius: size * 0.08)
        case "neon":
            ZStack {
                Circle().strokeBorder(Color(red: 1, green: 0.35, blue: 0.75), lineWidth: w * 0.55)
                    .shadow(color: Color(red: 1, green: 0.35, blue: 0.75), radius: size * 0.06)
                Circle().strokeBorder(Color(red: 0.35, green: 0.9, blue: 1), lineWidth: w * 0.45)
                    .padding(w * 0.8)
                    .shadow(color: Color(red: 0.35, green: 0.9, blue: 1), radius: size * 0.06)
            }
        default:
            Circle().strokeBorder(Theme.hairline, lineWidth: 1)
        }
    }
    static let goldTones = [Color(red: 0.96, green: 0.87, blue: 0.65), Color(red: 0.73, green: 0.55, blue: 0.25),
                            Color(red: 0.96, green: 0.87, blue: 0.65), Color(red: 0.54, green: 0.40, blue: 0.15),
                            Color(red: 0.96, green: 0.87, blue: 0.65)]
}

/// Your photo (or initial) inside your frame.
struct AvatarView: View {
    var size: CGFloat = 112
    var frameID: String? = nil
    @ObservedObject private var explorer = Explorer.shared
    var body: some View {
        let frame = frameID ?? explorer.equipped(.frame)?.value ?? "none"
        let inset = frame == "none" ? 0 : size * 0.075
        ZStack {
            FrameRing(frame: frame, size: size)
            Group {
                if let img = explorer.avatar {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    ZStack {
                        Theme.raised
                        Text(String(explorer.displayName.prefix(1)).uppercased())
                            .font(.system(size: size * 0.38, weight: .light)).foregroundStyle(Theme.accent)
                    }
                }
            }
            .clipShape(Circle())
            .padding(inset)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Profile photo")
    }
}

extension ShopItem {
    /// The hand-drawn picture for this item, if it has one.
    var artName: String? {
        switch kind {
        case .marker: return "marker-\(value)"
        case .boost: return "boost-\(value)"
        case .companion: return "companion-\(value)"
        case .effect:
            let names = ["pulse": "sonar", "ripple": "footprints", "sparkles": "stardust", "embers": "lantern", "halo": "ribbon", "compass": "compass"]
            return names[value].map { "effect-\($0)" }
        default: return nil
        }
    }
    var art: UIImage? { artName.flatMap { UIImage(named: $0) } }
}

/// A preview of any Shop item.
struct ItemPreview: View {
    let item: ShopItem
    var size: CGFloat = 64
    var body: some View {
        if let art = item.art {
            Image(uiImage: art).resizable().scaledToFit()
                .frame(width: size * 0.9, height: size * 0.9)
                .frame(width: size, height: size)
        } else {
            preview
        }
    }

    @ViewBuilder private var preview: some View {
        switch item.kind {
        case .map:
            MapSwatch(style: FogStyle(rawValue: item.value) ?? .clouds)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
        case .marker:
            Image(uiImage: MarkerArt.image(for: item, size: size * 0.62))
                .frame(width: size, height: size)
        case .frame:
            ZStack {
                Circle().fill(Theme.raised).padding(size * 0.14)
                FrameRing(frame: item.value, size: size * 0.8).padding(size * 0.1)
            }
        case .trail:
            TrailSample(style: item.value).padding(size * 0.12)
        case .title:
            Text(item.name.uppercased())
                .font(.system(size: max(9, size * 0.14), weight: .semibold)).tracking(1.2)
                .foregroundStyle(Theme.accent)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
                .minimumScaleFactor(0.6)
        case .icon:
            IconSample(name: item.value)
                .frame(width: size * 0.78, height: size * 0.78)
        case .effect, .boost, .companion:
            Image(systemName: item.symbol)
                .font(.system(size: size * 0.38, weight: .light))
                .foregroundStyle(Theme.accent)
                .frame(width: size, height: size)
        }
    }
}

/// A short curve drawn in a trail's style.
struct TrailSample: View {
    let style: String
    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            p.move(to: CGPoint(x: 2, y: size.height * 0.75))
            p.addCurve(to: CGPoint(x: size.width - 2, y: size.height * 0.25),
                       control1: CGPoint(x: size.width * 0.4, y: size.height * 0.95),
                       control2: CGPoint(x: size.width * 0.6, y: size.height * 0.05))
            let shading: GraphicsContext.Shading
            var stroke = StrokeStyle(lineWidth: 3, lineCap: .round)
            switch style {
            case "dotted":
                shading = .color(Theme.accent)
                stroke = StrokeStyle(lineWidth: 3.5, lineCap: .round, dash: [0.1, 8])
            case "comet":
                shading = .linearGradient(Gradient(colors: [Theme.accent.opacity(0), Theme.accent]),
                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
                stroke.lineWidth = 4
            case "ember":
                ctx.addFilter(.shadow(color: Color(red: 1, green: 0.3, blue: 0.05), radius: 5))
                shading = .color(Color(red: 1, green: 0.5, blue: 0.16))
            case "neon":
                ctx.addFilter(.shadow(color: Color(red: 0.2, green: 0.8, blue: 1), radius: 5))
                shading = .color(Color(red: 0.55, green: 0.95, blue: 1))
            case "aurora":
                shading = .linearGradient(Gradient(colors: [Color(red: 0.25, green: 0.9, blue: 0.75), Color(red: 0.55, green: 0.35, blue: 0.95), Color(red: 1, green: 0.45, blue: 0.7)]),
                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
                stroke.lineWidth = 4
            case "footsteps":
                shading = .color(Color(red: 0.89, green: 0.86, blue: 1.0))
                stroke = StrokeStyle(lineWidth: 5, lineCap: .round, dash: [3, 9])
            case "paws":
                shading = .color(Color(red: 0.95, green: 0.72, blue: 0.48))
                stroke = StrokeStyle(lineWidth: 6, lineCap: .round, dash: [0.1, 11])
            case "starlight":
                ctx.addFilter(.shadow(color: Color(red: 0.8, green: 0.85, blue: 1), radius: 4))
                shading = .color(Color(red: 0.95, green: 0.96, blue: 1))
                stroke.lineWidth = 1.5
            case "rainbow":
                shading = .linearGradient(Gradient(colors: [.red, .orange, .yellow, .green, .blue, .purple]),
                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
                stroke.lineWidth = 4
            default:
                shading = .linearGradient(Gradient(colors: [Theme.teal, TravelMode.driving.color, TravelMode.flying.color]),
                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
                stroke.lineWidth = 2.5
            }
            ctx.stroke(p, with: shading, style: stroke)
        }
        .accessibilityHidden(true)
    }
}

/// A miniature of an alternate app icon.
struct IconSample: View {
    let name: String
    var body: some View {
        let colors: [Color]
        let accent: Color
        switch name {
        case "parchment":
            colors = [Color(red: 0.97, green: 0.94, blue: 0.88), Color(red: 0.90, green: 0.84, blue: 0.71)]
            accent = Theme.accent
        case "aurora":
            colors = [Color(red: 0.42, green: 0.275, blue: 0.19), Color(red: 0.31, green: 0.20, blue: 0.13)]
            accent = Color(red: 0.886, green: 0.761, blue: 0.494)
        case "ember":
            colors = [Color(red: 0.11, green: 0.13, blue: 0.22), Color(red: 0.06, green: 0.08, blue: 0.16)]
            accent = Color(red: 0.90, green: 0.52, blue: 0.36)
        default:
            colors = [Color(red: 0.90, green: 0.84, blue: 0.71), Color(red: 0.85, green: 0.77, blue: 0.62)]
            accent = Theme.accent
        }
        return GeometryReader { g in
            ZStack {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                // The Reveal mark: a glowing path ending in a bright point.
                Canvas { ctx, size in
                    let w = size.width
                    var path = Path()
                    path.move(to: CGPoint(x: w * 0.13, y: w * 0.93))
                    path.addCurve(to: CGPoint(x: w * 0.42, y: w * 0.5), control1: CGPoint(x: w * 0.3, y: w * 0.7), control2: CGPoint(x: w * 0.2, y: w * 0.55))
                    path.addCurve(to: CGPoint(x: w * 0.76, y: w * 0.2), control1: CGPoint(x: w * 0.65, y: w * 0.45), control2: CGPoint(x: w * 0.7, y: w * 0.35))
                    ctx.stroke(path, with: .color(accent.opacity(0.35)), style: StrokeStyle(lineWidth: w * 0.16, lineCap: .round))
                    ctx.stroke(path, with: .color(accent), style: StrokeStyle(lineWidth: w * 0.05, lineCap: .round))
                    ctx.fill(Path(ellipseIn: CGRect(x: w * 0.76 - w * 0.07, y: w * 0.2 - w * 0.07, width: w * 0.14, height: w * 0.14)), with: .color(.white))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: g.size.width * 0.22, style: .continuous))
        }
        .accessibilityHidden(true)
    }
}
