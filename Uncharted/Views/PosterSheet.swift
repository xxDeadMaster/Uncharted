import SwiftUI
import MapKit
import Photos

/// Profile › Share › Map poster: your explored area as an antique map, ready for a wallpaper or a print.
struct PosterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var options = Poster.Options()
    @State private var preview: UIImage?
    @State private var working = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        ZStack {
            AmbientBackground().ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Caps(text: "Profile › Share")
                        Text("Map poster").font(Theme.title(28)).foregroundStyle(Theme.text)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text)
                            .frame(width: 46, height: 46).glassCard(23, interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }

                ZStack {
                    if let preview {
                        Image(uiImage: preview).resizable().scaledToFit()
                            .shadow(color: Theme.line.opacity(0.35), radius: 14, y: 8)
                            .rotationEffect(.degrees(-1))
                    }
                    if working { ProgressView().tint(Theme.accent) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Poster preview")

                chips("Style", Poster.Style.allCases, selection: $options.style)
                chips("Size", Poster.Size.allCases, selection: $options.size)
                chips("Area", Poster.Area.allCases, selection: $options.area)

                if let message {
                    Text(message).font(.system(size: 13)).foregroundStyle(Theme.accentDeep)
                }
                Button { save() } label: {
                    HStack(spacing: 8) {
                        if saving { ProgressView().tint(.white) }
                        Text(saving ? "Drawing your poster…" : "Save to Photos")
                    }
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .goldGlass()
                }
                .buttonStyle(.plain)
                .disabled(saving)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .preferredColorScheme(.light)
        .task(id: options) { await refresh() }
    }

    private func chips<T: Hashable & Identifiable & CaseIterable & PosterLabel>(_ title: String, _ all: [T], selection: Binding<T>) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Caps(text: title)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(all) { v in
                        let on = selection.wrappedValue == v
                        Button { selection.wrappedValue = v } label: {
                            Text(v.label).font(.system(size: 13, weight: on ? .semibold : .regular))
                                .foregroundStyle(on ? Theme.accentDeep : Theme.text)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .background(Capsule().fill(on ? Theme.accent.opacity(0.16) : Theme.surface.opacity(0.6)))
                                .overlay(Capsule().strokeBorder(on ? Theme.accent.opacity(0.55) : Theme.line.opacity(0.3), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func refresh() async {
        working = true
        message = nil
        let img = await Poster.render(options, maxSide: 900)
        guard !Task.isCancelled else { return }
        preview = img
        working = false
        if img == nil { message = "Nothing explored in that area yet." }
    }

    private func save() {
        saving = true
        Task {
            let img = await Poster.render(options, maxSide: nil)
            await MainActor.run {
                guard let img else { saving = false; message = "Couldn't draw the poster."; return }
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    DispatchQueue.main.async {
                        saving = false
                        guard status == .authorized || status == .limited else {
                            message = "Allow Photos access in Settings to save your poster."
                            return
                        }
                        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        message = "Saved to Photos"
                    }
                }
            }
        }
    }
}

protocol PosterLabel { var label: String { get } }

/// Draws the poster: a muted map, fog with pencil shading, holes where you've been, a border, compass rose and title box.
enum Poster {
    enum Style: String, CaseIterable, Identifiable, PosterLabel {
        case antique, night, blueprint, ink
        var id: String { rawValue }
        var label: String {
            switch self {
            case .antique: return "Antique"
            case .night: return "Night sky"
            case .blueprint: return "Blueprint"
            case .ink: return "Ink only"
            }
        }
    }
    enum Size: String, CaseIterable, Identifiable, PosterLabel {
        case wallpaper, square, print
        var id: String { rawValue }
        var label: String {
            switch self {
            case .wallpaper: return "Wallpaper"
            case .square: return "Square"
            case .print: return "Print 18×24"
            }
        }
        var pixels: CGSize {
            switch self {
            case .wallpaper: return CGSize(width: 1290, height: 2796)
            case .square: return CGSize(width: 2400, height: 2400)
            case .print: return CGSize(width: 3600, height: 4800)
            }
        }
    }
    enum Area: String, CaseIterable, Identifiable, PosterLabel {
        case city, everything, trip
        var id: String { rawValue }
        var label: String {
            switch self {
            case .city: return "My city"
            case .everything: return "Everything"
            case .trip: return "Last trip"
            }
        }
    }
    struct Options: Hashable {
        var style = Style.antique
        var size = Size.wallpaper
        var area = Area.city
    }

    private struct Palette {
        let paper: UIColor?        // nil: use the paper texture
        let ink: UIColor
        let fog: UIColor
        let hatch: UIColor
        let rim: UIColor
        let water: UIColor
    }

    private static func palette(_ s: Style) -> Palette {
        switch s {
        case .antique:
            return Palette(paper: nil, ink: UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 1),
                           fog: UIColor(red: 0.90, green: 0.84, blue: 0.71, alpha: 0.93), hatch: UIColor(red: 0.35, green: 0.25, blue: 0.19, alpha: 0.45),
                           rim: UIColor(red: 0.42, green: 0.30, blue: 0.20, alpha: 0.5), water: .clear)
        case .night:
            return Palette(paper: UIColor(red: 0.07, green: 0.09, blue: 0.17, alpha: 1), ink: UIColor(red: 0.96, green: 0.91, blue: 0.80, alpha: 1),
                           fog: UIColor(red: 0.08, green: 0.10, blue: 0.20, alpha: 0.94), hatch: UIColor(red: 0.96, green: 0.91, blue: 0.80, alpha: 0.10),
                           rim: UIColor(red: 0.94, green: 0.70, blue: 0.38, alpha: 0.55), water: .clear)
        case .blueprint:
            return Palette(paper: UIColor(red: 0.09, green: 0.25, blue: 0.52, alpha: 1), ink: .white,
                           fog: UIColor(red: 0.10, green: 0.27, blue: 0.55, alpha: 0.92), hatch: UIColor(white: 1, alpha: 0.14),
                           rim: UIColor(white: 1, alpha: 0.6), water: .clear)
        case .ink:
            return Palette(paper: nil, ink: UIColor(red: 0.12, green: 0.09, blue: 0.07, alpha: 1),
                           fog: UIColor(red: 0.95, green: 0.91, blue: 0.83, alpha: 0.0), hatch: UIColor(red: 0.12, green: 0.09, blue: 0.07, alpha: 0.55),
                           rim: UIColor(red: 0.12, green: 0.09, blue: 0.07, alpha: 0.9), water: .clear)
        }
    }

    /// The map area to show, fitted to an aspect ratio. Nil when nothing is explored there.
    private static func region(_ area: Area, aspect: Double) -> MKMapRect? {
        var rect = MKMapRect.null
        switch area {
        case .city:
            guard let c = Tracker.shared.location?.coordinate ?? TripStore.shared.trips.first?.coordinates.last else { return nil }
            let p = MKMapPoint(c)
            let k = 9000 * MKMapPointsPerMeterAtLatitude(c.latitude)
            let box = MKMapRect(x: p.x - k, y: p.y - k, width: 2 * k, height: 2 * k)
            for cell in FogRenderer.uncoveredCells(in: box, mapPointsPerPixel: 2 * k / 400) { rect = rect.union(cell) }
            if rect.isNull { rect = box.insetBy(dx: k * 0.7, dy: k * 0.7) }
        case .everything:
            for cell in FogRenderer.uncoveredCells(in: .world, mapPointsPerPixel: MKMapRect.world.width / 2000) { rect = rect.union(cell) }
        case .trip:
            guard let t = TripStore.shared.trips.first else { return nil }
            for c in t.coordinates {
                let p = MKMapPoint(c)
                rect = rect.union(MKMapRect(x: p.x, y: p.y, width: 1, height: 1))
            }
        }
        guard !rect.isNull, rect.width > 0 || rect.height > 0 else { return nil }
        // Pad, keep a sensible minimum, then match the aspect ratio.
        let minSide = 1500 * MKMapPointsPerMeterAtLatitude(rect.origin.coordinate.latitude)
        var w = max(rect.width * 1.25, minSide), h = max(rect.height * 1.25, minSide)
        if w / h > aspect { h = w / aspect } else { w = h * aspect }
        w = min(w, MKMapRect.world.width)
        h = min(h, MKMapRect.world.height)
        return MKMapRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
    }

    static func render(_ o: Options, maxSide: CGFloat?) async -> UIImage? {
        var size = o.size.pixels
        if let maxSide {
            let k = maxSide / max(size.width, size.height)
            size = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        }
        let u = size.width / 100                         // one layout unit
        let border = 6 * u
        let titleH = 16 * u
        let mapFrame = CGRect(x: border, y: border, width: size.width - 2 * border, height: size.height - 2 * border - titleH)
        guard let area = await MainActor.run(body: { region(o.area, aspect: mapFrame.width / mapFrame.height) }) else { return nil }

        // A muted street map underneath (none for Ink only).
        var base: UIImage?
        if o.style != .ink {
            let opts = MKMapSnapshotter.Options()
            opts.mapRect = area
            opts.size = mapFrame.size
            let cfg = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
            cfg.pointOfInterestFilter = .excludingAll
            cfg.showsTraffic = false
            opts.preferredConfiguration = cfg
            opts.traitCollection = UITraitCollection(traitsFrom: [
                UITraitCollection(userInterfaceStyle: o.style == .night ? .dark : .light),
                UITraitCollection(displayScale: 1)
            ])
            base = try? await MKMapSnapshotter(options: opts).start().image
            if let b = base { base = tint(b, style: o.style) }
        }
        let cells = FogRenderer.uncoveredCells(in: area, mapPointsPerPixel: area.width / mapFrame.width)
        let pal = palette(o.style)
        let name = Explorer.shared.state.name.trimmingCharacters(in: .whitespaces)
        let placeName = await MainActor.run { PlaceBook.shared.current.map { $0.city } }
        let areaText = Units.area(FogStore.shared.totalKm2)

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: size, format: fmt).image { c in
            let ctx = c.cgContext
            let full = CGRect(origin: .zero, size: size)
            // Paper.
            if let paper = pal.paper {
                paper.setFill(); ctx.fill(full)
            } else if let tex = UIImage(named: "Paper") {
                drawFill(tex, in: full)
            }
            ctx.saveGState()
            ctx.clip(to: mapFrame)
            if let base {
                base.draw(in: mapFrame, blendMode: o.style == .antique ? .multiply : .normal, alpha: o.style == .antique ? 0.85 : 0.9)
            }
            // Fog layer with holes, drawn separately so holes only cut the fog.
            let fog = UIGraphicsImageRenderer(size: mapFrame.size, format: fmt).image { fc in
                let f = fc.cgContext
                let r = CGRect(origin: .zero, size: mapFrame.size)
                pal.fog.setFill(); f.fill(r)
                // Pencil hatching.
                f.setStrokeColor(pal.hatch.cgColor)
                f.setLineWidth(max(1, u * 0.12))
                let step = u * 1.1
                var x = -r.height
                while x < r.width { f.move(to: CGPoint(x: x, y: r.height)); f.addLine(to: CGPoint(x: x + r.height * 0.7, y: 0)); x += step }
                f.strokePath()
                if o.style == .night { stars(f, r, u: u) }
                if o.style == .blueprint { grid(f, r, step: u * 4) }
                func px(_ m: MKMapRect, _ k: Double) -> CGRect {
                    let sx = r.width / area.width, sy = r.height / area.height
                    let cx = (m.midX - area.minX) * sx, cy = (m.midY - area.minY) * sy
                    let rad = max(m.width * sx * k, 0.8)
                    return CGRect(x: cx - rad, y: cy - rad, width: rad * 2, height: rad * 2)
                }
                f.setFillColor(pal.rim.cgColor)
                for m in cells { f.fillEllipse(in: px(m, 0.86)) }
                f.setBlendMode(.clear)
                for m in cells { f.fillEllipse(in: px(m, 0.76)) }
                f.setBlendMode(.normal)
            }
            fog.draw(in: mapFrame)
            ctx.restoreGState()

            // Double border.
            pal.ink.setStroke()
            ctx.setLineWidth(u * 0.45)
            ctx.stroke(CGRect(x: border - u * 1.2, y: border - u * 1.2,
                              width: size.width - 2 * border + u * 2.4, height: size.height - 2 * border + u * 2.4))
            ctx.setLineWidth(u * 0.18)
            ctx.stroke(mapFrame)

            // Compass rose, top right.
            compass(ctx, center: CGPoint(x: mapFrame.maxX - 10 * u, y: mapFrame.minY + 11 * u), r: 6 * u, ink: pal.ink, accent: o.style == .blueprint ? .white : UIColor(red: 0.71, green: 0.31, blue: 0.18, alpha: 1))

            // "here be fog", bottom left of the map.
            let note = NSAttributedString(string: "here be fog", attributes: [
                .font: serif(2.6 * u, italic: true), .foregroundColor: pal.ink.withAlphaComponent(0.8)])
            note.draw(at: CGPoint(x: mapFrame.minX + 3 * u, y: mapFrame.maxY - 6 * u))

            // Title box.
            let box = CGRect(x: border + 6 * u, y: mapFrame.maxY + 3.5 * u, width: size.width - 2 * border - 12 * u, height: titleH - 5 * u)
            (pal.paper ?? UIColor(red: 0.97, green: 0.93, blue: 0.84, alpha: 1)).setFill()
            ctx.fill(box)
            ctx.setLineWidth(u * 0.25)
            ctx.stroke(box)
            ctx.stroke(box.insetBy(dx: u * 0.8, dy: u * 0.8))
            let para = NSMutableParagraphStyle(); para.alignment = .center
            let title = NSAttributedString(string: "The Explorations of \(name.isEmpty ? "an Explorer" : name)", attributes: [
                .font: serif(4.6 * u, italic: false), .foregroundColor: pal.ink, .paragraphStyle: para])
            let year = Calendar.current.component(.year, from: Date())
            var parts: [String] = []
            if o.area == .city, let p = placeName { parts.append(p) }
            if o.area == .trip, let t = TripStore.shared.trips.first { parts.append(t.title) }
            parts.append(String(year))
            parts.append("\(areaText) charted")
            let sub = NSAttributedString(string: parts.joined(separator: " · "), attributes: [
                .font: serif(2.8 * u, italic: true), .foregroundColor: pal.ink.withAlphaComponent(0.8), .paragraphStyle: para])
            title.draw(in: CGRect(x: box.minX, y: box.minY + box.height * 0.18, width: box.width, height: 6 * u))
            sub.draw(in: CGRect(x: box.minX, y: box.minY + box.height * 0.18 + 6.2 * u, width: box.width, height: 4 * u))
        }
    }

    private static func serif(_ size: CGFloat, italic: Bool) -> UIFont {
        var d = UIFont.systemFont(ofSize: size, weight: italic ? .regular : .semibold).fontDescriptor
        d = d.withDesign(.serif) ?? d
        if italic, let i = d.withSymbolicTraits(.traitItalic) { d = i }
        return UIFont(descriptor: d, size: size)
    }

    private static func drawFill(_ img: UIImage, in r: CGRect) {
        let s = max(r.width / img.size.width, r.height / img.size.height)
        let w = img.size.width * s, h = img.size.height * s
        img.draw(in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
    }

    /// Sepia for Antique, a cool line drawing for Blueprint; Night stays as the dark map.
    private static func tint(_ img: UIImage, style: Style) -> UIImage {
        guard let ci = CIImage(image: img) else { return img }
        var out = ci
        switch style {
        case .antique:
            out = ci.applyingFilter("CIPhotoEffectMono").applyingFilter("CISepiaTone", parameters: [kCIInputIntensityKey: 0.85])
                .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.15])
        case .blueprint:
            out = ci.applyingFilter("CIPhotoEffectMono").applyingFilter("CIColorInvert")
                .applyingFilter("CIColorMonochrome", parameters: [kCIInputColorKey: CIColor(red: 0.55, green: 0.75, blue: 1.0), kCIInputIntensityKey: 1.0])
        default: return img
        }
        let context = CIContext()
        guard let cg = context.createCGImage(out, from: ci.extent) else { return img }
        return UIImage(cgImage: cg)
    }

    private static func stars(_ ctx: CGContext, _ r: CGRect, u: CGFloat) {
        var seed: UInt64 = 7
        func rnd() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 33) / CGFloat(1 << 31)
        }
        for _ in 0..<Int(r.width * r.height / (u * u) / 6) {
            let s = (0.15 + rnd() * 0.35) * u
            ctx.setFillColor(UIColor(red: 1, green: 0.95, blue: 0.82, alpha: 0.4 + rnd() * 0.5).cgColor)
            ctx.fillEllipse(in: CGRect(x: rnd() * r.width, y: rnd() * r.height, width: s, height: s))
        }
    }

    private static func grid(_ ctx: CGContext, _ r: CGRect, step: CGFloat) {
        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.16).cgColor)
        ctx.setLineWidth(max(1, step * 0.03))
        var x: CGFloat = 0
        while x <= r.width { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: r.height)); x += step }
        var y: CGFloat = 0
        while y <= r.height { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: r.width, y: y)); y += step }
        ctx.strokePath()
    }

    private static func compass(_ ctx: CGContext, center c: CGPoint, r: CGFloat, ink: UIColor, accent: UIColor) {
        ctx.saveGState()
        ink.setStroke()
        ctx.setLineWidth(r * 0.05)
        ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        ctx.strokeEllipse(in: CGRect(x: c.x - r * 0.82, y: c.y - r * 0.82, width: 1.64 * r, height: 1.64 * r))
        func point(_ a: CGFloat, _ len: CGFloat, _ w: CGFloat, fill: UIColor) {
            let tip = CGPoint(x: c.x + sin(a) * len, y: c.y - cos(a) * len)
            let l = CGPoint(x: c.x + sin(a - .pi / 2) * w, y: c.y - cos(a - .pi / 2) * w)
            let rr = CGPoint(x: c.x + sin(a + .pi / 2) * w, y: c.y - cos(a + .pi / 2) * w)
            ctx.beginPath(); ctx.move(to: tip); ctx.addLine(to: l); ctx.addLine(to: c); ctx.closePath()
            fill.setFill(); ctx.fillPath()
            ctx.beginPath(); ctx.move(to: tip); ctx.addLine(to: rr); ctx.addLine(to: c); ctx.closePath()
            ink.setFill(); ctx.fillPath()
            ctx.beginPath(); ctx.move(to: tip); ctx.addLine(to: l); ctx.addLine(to: c); ctx.addLine(to: rr); ctx.closePath()
            ctx.strokePath()
        }
        for i in 0..<4 { point(CGFloat(i) * .pi / 2 + .pi / 4, r * 0.7, r * 0.12, fill: .clear) }
        point(0, r * 1.25, r * 0.2, fill: accent)
        for i in 1..<4 { point(CGFloat(i) * .pi / 2, r * 1.05, r * 0.18, fill: .clear) }
        let n = NSAttributedString(string: "N", attributes: [.font: serif(r * 0.45, italic: false), .foregroundColor: ink])
        let ns = n.size()
        n.draw(at: CGPoint(x: c.x - ns.width / 2, y: c.y - r * 1.25 - ns.height - r * 0.05))
        ctx.restoreGState()
    }
}
