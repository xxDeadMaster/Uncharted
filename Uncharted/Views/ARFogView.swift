import SwiftUI
import ARKit
import SceneKit
import CoreLocation
import Photos

/// Hold up your phone: fog drifts over every direction you haven't explored,
/// a compass points to the nearest new ground, and nearby treasure floats where it is.
struct ARFogView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = ARFogModel()
    @State private var flash = false

    var body: some View {
        ZStack {
            if ARWorldTrackingConfiguration.isSupported {
                ARFogContainer(model: model).ignoresSafeArea()
            } else {
                AmbientBackground().ignoresSafeArea()
                EmptyState(symbol: "camera.viewfinder", title: "AR isn't available",
                           detail: "This iPhone can't run the AR fog view.")
                    .padding(24)
            }
            if flash { Color.white.ignoresSafeArea().transition(.opacity) }

            VStack(spacing: 12) {
                HStack {
                    Text("AR FOG VIEW").font(.system(size: 11, weight: .semibold)).tracking(1.6).foregroundStyle(Theme.text)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .glassCard(18)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text)
                            .frame(width: 46, height: 46).glassCard(23, interactive: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                if let note = model.note {
                    Text(note).font(.system(size: 13)).foregroundStyle(Theme.text)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .glassCard(16)
                }
                Spacer()
                compassCard
                HStack(spacing: 10) {
                    Button { snap() } label: {
                        Label("Snap a photo", systemImage: "camera").font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 52)
                            .goldGlass()
                    }
                    .buttonStyle(.plain)
                    Button { dismiss() } label: {
                        Text("Back to map").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .clearGlass()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .preferredColorScheme(.light)
        .onDisappear { model.stop() }
    }

    private var compassCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Theme.surface.opacity(0.85))
                Circle().strokeBorder(Theme.ink, lineWidth: 2)
                Image(systemName: "location.north.fill").font(.system(size: 24))
                    .foregroundStyle(Theme.accent)
                    .rotationEffect(.degrees(model.arrowAngle))
                    .animation(.easeOut(duration: 0.25), value: model.arrowAngle)
            }
            .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("NEAREST NEW GROUND").font(.system(size: 10, weight: .semibold)).tracking(1.4).foregroundStyle(Theme.label)
                Text(model.targetLine).font(Theme.title(22)).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Text(model.hint).font(.system(size: 12)).foregroundStyle(Theme.ink).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(22, tint: Theme.surface)
        .accessibilityElement(children: .combine)
    }

    private func snap() {
        guard let image = model.view?.snapshot() else { return }
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { withAnimation { flash = false } }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { model.note = "Allow Photos access in Settings to save pictures." }
                return
            }
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            DispatchQueue.main.async { model.note = "Saved to Photos" }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { model.note = nil }
        }
    }
}

/// Works out where the fog is around you and keeps the compass pointed.
final class ARFogModel: NSObject, ObservableObject, ARSCNViewDelegate {
    @Published var arrowAngle = 0.0
    @Published var targetLine = "Looking around…"
    @Published var hint = "Turn slowly so the fog can settle."
    @Published var note: String?
    weak var view: ARSCNView?

    private var targetBearing: Double?
    private var placed = false
    private var lastUI = Date.distantPast

    /// Clear ground is fine for the eye; fog sits on directions still unexplored.
    func start() {
        guard ARWorldTrackingConfiguration.isSupported, let v = view else { return }
        let cfg = ARWorldTrackingConfiguration()
        cfg.worldAlignment = .gravityAndHeading          // -Z points north, +X east
        v.session.run(cfg, options: [.resetTracking, .removeExistingAnchors])
        placed = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.build() }
    }

    func stop() { view?.session.pause() }

    /// Fills the scene: fog banks in unexplored directions, treasure markers, and finds the nearest new ground.
    func build() {
        guard let v = view, let here = Tracker.shared.location?.coordinate else {
            hint = "Waiting for your location…"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.build() }
            return
        }
        let root = v.scene.rootNode
        root.childNodes.forEach { $0.removeFromParentNode() }
        let range = SkillBook.shared.arRange
        let fogTex = Self.cloudImage

        // Every 12°, check whether the ground ahead is still fogged.
        for i in 0..<30 {
            let bearing = Double(i) * 12
            let samples = [25.0, 60, 110, 180].map { $0 * range }
            let fogged = samples.filter { !FogStore.shared.isUncovered(here.destination(meters: $0, bearing: bearing)) }.count
            guard fogged >= 2 else { continue }
            let density = Double(fogged) / Double(samples.count)
            for layer in 0..<2 {
                let dist = (layer == 0 ? 9.0 : 15.0) + Double.random(in: -1.5...1.5)
                let b = (bearing + Double.random(in: -5...5)) * .pi / 180
                let plane = SCNPlane(width: CGFloat(7 + layer * 4), height: CGFloat(3.2 + Double(layer) * 1.6))
                let m = SCNMaterial()
                m.diffuse.contents = fogTex
                m.isDoubleSided = true
                m.lightingModel = .constant
                m.writesToDepthBuffer = false
                m.transparency = CGFloat(0.55 + 0.4 * density) * (layer == 0 ? 0.9 : 0.75)
                plane.materials = [m]
                let node = SCNNode(geometry: plane)
                node.position = SCNVector3(Float(sin(b) * dist), Float(Double.random(in: -0.4...0.8)), Float(-cos(b) * dist))
                node.constraints = [SCNBillboardConstraint()]
                node.renderingOrder = 10 - layer
                // A slow drift so it feels alive.
                let drift = SCNAction.sequence([
                    .moveBy(x: CGFloat.random(in: -0.6...0.6), y: 0.15, z: 0, duration: Double.random(in: 4...7)),
                    .moveBy(x: CGFloat.random(in: -0.6...0.6), y: -0.15, z: 0, duration: Double.random(in: 4...7))
                ])
                node.runAction(.repeatForever(drift))
                root.addChildNode(node)
            }
        }

        // Treasure close enough to matter.
        let reach = 600 * range
        for t in TreasureHunter.shared.nearby where t.coordinate.distance(to: here) < reach {
            let d = t.coordinate.distance(to: here)
            let b = here.bearing(to: t.coordinate) * .pi / 180
            let shown = min(22, max(6, d / 12))
            let plane = SCNPlane(width: 1.2, height: 1.2)
            let m = SCNMaterial()
            m.diffuse.contents = TreasureIcon.image(for: t.kind)
            m.lightingModel = .constant
            m.isDoubleSided = true
            plane.materials = [m]
            let node = SCNNode(geometry: plane)
            node.position = SCNVector3(Float(sin(b) * shown), 0.4, Float(-cos(b) * shown))
            node.constraints = [SCNBillboardConstraint()]
            node.renderingOrder = 20
            node.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.25, z: 0, duration: 1.2), .moveBy(x: 0, y: -0.25, z: 0, duration: 1.2)])))
            let label = SCNText(string: Units.distance(d), extrusionDepth: 0)
            label.font = UIFont.systemFont(ofSize: 10, weight: .semibold)
            label.firstMaterial?.diffuse.contents = UIColor(Theme.text)
            label.firstMaterial?.lightingModel = .constant
            let ln = SCNNode(geometry: label)
            let (mn, mx) = ln.boundingBox
            ln.pivot = SCNMatrix4MakeTranslation((mx.x - mn.x) / 2 + mn.x, 0, 0)
            ln.scale = SCNVector3(0.03, 0.03, 0.03)
            ln.position = SCNVector3(0, -0.95, 0)
            node.addChildNode(ln)
            root.addChildNode(node)
        }

        // Nearest new ground: walk outward in rings until a fogged spot turns up.
        var best: (Double, Double)?
        outer: for dist in stride(from: 20.0, through: 1500.0 * range, by: 20) {
            for step in 0..<36 {
                let bearing = Double(step) * 10
                if !FogStore.shared.isUncovered(here.destination(meters: dist, bearing: bearing)) {
                    best = (dist, bearing)
                    break outer
                }
            }
        }
        if let (d, b) = best {
            targetBearing = b
            targetLine = "\(Units.distance(d)) · \(Self.compassWord(b))"
            let treasureOnWay = TreasureHunter.shared.nearby.contains {
                abs(Self.angleDiff(here.bearing(to: $0.coordinate), b)) < 25 && $0.coordinate.distance(to: here) < d + 300
            }
            hint = treasureOnWay ? "Follow the arrow. There's treasure that way too." : "Follow the arrow into the fog."
        } else {
            targetBearing = nil
            targetLine = "All clear nearby"
            hint = "You've explored everything around here. Try a new neighborhood."
        }
        placed = true
    }

    // Keep the compass arrow pointing at the target as you turn.
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let frame = view?.session.currentFrame, let target = targetBearing else { return }
        let f = -frame.camera.transform.columns.2
        let heading = atan2(Double(f.x), Double(-f.z)) * 180 / .pi
        guard Date().timeIntervalSince(lastUI) > 0.08 else { return }
        lastUI = Date()
        let angle = Self.angleDiff(target, heading)
        DispatchQueue.main.async { self.arrowAngle = angle }
    }

    static func angleDiff(_ a: Double, _ b: Double) -> Double {
        var d = (a - b).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    static func compassWord(_ b: Double) -> String {
        let words = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
        return words[Int(((b + 22.5).truncatingRemainder(dividingBy: 360)) / 45) % 8]
    }

    /// A soft cream cloud with fuzzy edges, drawn once.
    static let cloudImage: UIImage = {
        let size = CGSize(width: 256, height: 128)
        return UIGraphicsImageRenderer(size: size).image { c in
            let ctx = c.cgContext
            var seed: UInt64 = 42
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat(seed >> 33) / CGFloat(1 << 31)
            }
            let colors = [UIColor(red: 0.96, green: 0.93, blue: 0.86, alpha: 0.55).cgColor,
                          UIColor(red: 0.96, green: 0.93, blue: 0.86, alpha: 0).cgColor] as CFArray
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            for _ in 0..<22 {
                let p = CGPoint(x: 40 + rnd() * 176, y: 40 + rnd() * 48)
                let r = 22 + rnd() * 30
                ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
            }
        }
    }()
}

struct ARFogContainer: UIViewRepresentable {
    let model: ARFogModel

    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView()
        v.delegate = model
        v.automaticallyUpdatesLighting = false
        v.rendersContinuously = true
        model.view = v
        DispatchQueue.main.async { model.start() }
        return v
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

extension CLLocationCoordinate2D {
    /// The point this many meters away in a compass direction.
    func destination(meters: Double, bearing: Double) -> CLLocationCoordinate2D {
        let r = 6_371_000.0
        let d = meters / r
        let b = bearing * .pi / 180
        let lat1 = latitude * .pi / 180, lon1 = longitude * .pi / 180
        let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(b))
        let lon2 = lon1 + atan2(sin(b) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))
        return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon2 * 180 / .pi)
    }

    /// Compass bearing to another point, 0–360°.
    func bearing(to o: CLLocationCoordinate2D) -> Double {
        let lat1 = latitude * .pi / 180, lat2 = o.latitude * .pi / 180
        let dLon = (o.longitude - longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }
}
