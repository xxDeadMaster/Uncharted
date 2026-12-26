import SwiftUI
import MapKit

/// Medals for how much of a zone you've uncovered.
enum ZoneTier: Int, CaseIterable {
    case none = 0, bronze, silver, gold

    static let ladder: [ZoneTier] = [.bronze, .silver, .gold]

    var threshold: Double {
        switch self {
        case .none: return 0
        case .bronze: return 0.20
        case .silver: return 0.40
        case .gold: return 0.65
        }
    }
    var reward: Int {
        switch self {
        case .none: return 0
        case .bronze: return 150
        case .silver: return 350
        case .gold: return 1000
        }
    }
    var name: String {
        switch self {
        case .none: return "Unclaimed"
        case .bronze: return "Bronze"
        case .silver: return "Silver"
        case .gold: return "Conquered"
        }
    }
    var color: Color {
        switch self {
        case .none: return Theme.dim
        case .bronze: return Color(red: 0.85, green: 0.56, blue: 0.36)
        case .silver: return Color(red: 0.80, green: 0.83, blue: 0.88)
        case .gold: return Theme.gold
        }
    }
    static func of(_ fraction: Double) -> ZoneTier {
        ladder.last { fraction >= $0.threshold } ?? .none
    }
    var next: ZoneTier? { ZoneTier(rawValue: rawValue + 1) }
}

/// A square of the map (about a mile across) you can conquer by uncovering it on the ground.
struct Zone: Identifiable, Equatable {
    let id: String
    let x: Int
    let y: Int
    var name: String
    var fraction: Double
    var tier: ZoneTier { ZoneTier.of(fraction) }
    var rect: MKMapRect { Geo.rect(z: ZoneBook.z, x: x, y: y) }
    var corners: [CLLocationCoordinate2D] {
        let r = rect
        return [MKMapPoint(x: r.minX, y: r.minY), MKMapPoint(x: r.maxX, y: r.minY),
                MKMapPoint(x: r.maxX, y: r.maxY), MKMapPoint(x: r.minX, y: r.maxY)].map(\.coordinate)
    }
}

final class ZoneBook: ObservableObject {
    static let shared = ZoneBook()
    static let z = 14

    struct Record: Codable {
        var name: String?
        var tier: Int = 0
        var fraction: Double = 0
        var x: Int
        var y: Int
    }

    @Published private(set) var records: [String: Record] = [:]
    @Published private(set) var current: Zone?

    private var lastUpdate = Date.distantPast
    private var naming: Set<String> = []
    private let geocoder = CLGeocoder()
    private var saveWork: DispatchWorkItem?
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("zones-v2.json")
    }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let r = try? JSONDecoder().decode([String: Record].self, from: d) {
            records = r
        }
    }

    // MARK: Progress

    /// Called as you move. Works out the zone you're in, how much of it is uncovered, and pays out medals.
    func update(at c: CLLocationCoordinate2D, revealed: Bool) {
        // Zones are for exploring on the ground; flying over one doesn't count.
        guard Tracker.shared.mode != .flying else { return }
        let cell = Geo.cell(MKMapPoint(c), z: Self.z)
        let id = "\(cell.x)-\(cell.y)"
        let moved = current?.id != id
        guard moved || (revealed && Date().timeIntervalSince(lastUpdate) > 15) else { return }
        lastUpdate = Date()

        let f = Self.fraction(x: cell.x, y: cell.y)
        var r = records[id] ?? Record(x: cell.x, y: cell.y)
        r.fraction = f
        let tier = ZoneTier.of(f)
        if tier.rawValue > r.tier {
            var paid = 0
            for t in ZoneTier.ladder where t.rawValue > r.tier && t.rawValue <= tier.rawValue {
                paid += Explorer.shared.award(t.reward)
            }
            r.tier = tier.rawValue
            let name = r.name ?? "this zone"
            GameStore.shared.celebrate(GameStore.Celebration(
                title: tier == .gold ? "\(name) conquered!" : "\(tier.name) in \(name)",
                detail: "\(Int(tier.threshold * 100))% uncovered · +\(paid) Shards",
                symbol: tier == .gold ? "flag.fill" : "medal.fill"))
            GameStore.shared.checkBadges(force: true)
            QuestBook.shared.check(force: true)
        }
        if f > 0 || records[id] != nil { records[id] = r }
        current = Zone(id: id, x: cell.x, y: cell.y, name: r.name ?? "Unnamed zone", fraction: f)
        if r.name == nil { name(id, at: MKMapPointCenter(Geo.rect(z: Self.z, x: cell.x, y: cell.y))) }
        scheduleSave()
    }

    /// How much of a zone is uncovered on the ground, 0…1. A zone (z14) is a quarter of a z13 bucket:
    /// 16×16 road cells or 64×64 fine cells, which never overlap. Area cleared from a plane doesn't count.
    static func fraction(x: Int, y: Int) -> Double {
        let bx = x >> 1, by = y >> 1, zx = x & 1, zy = y & 1
        guard let b = FogStore.shared.buckets[Geo.bucketKey(x: bx, y: by)] else { return 0 }
        var road = 0
        for k in b.road.keys {
            let lx = Int(k) >> 5, ly = Int(k) & 31
            if lx >> 4 == zx && ly >> 4 == zy { road += 1 }
        }
        var fine = 0
        for k in b.fine.keys {
            let lx = Int(k) >> 7, ly = Int(k) & 127
            if lx >> 6 == zx && ly >> 6 == zy { fine += 1 }
        }
        return min(1, Double(road) / 256 + Double(fine) / 4096)
    }

    /// Refreshes every zone's percentage (for the Zones screen).
    func refreshAll() {
        for (id, r) in records {
            records[id]?.fraction = Self.fraction(x: r.x, y: r.y)
        }
    }

    var zones: [Zone] {
        records.map { Zone(id: $0.key, x: $0.value.x, y: $0.value.y, name: $0.value.name ?? "Unnamed zone", fraction: $0.value.fraction) }
            .sorted { $0.fraction > $1.fraction }
    }

    func count(atLeast tier: ZoneTier) -> Int { records.values.filter { $0.tier >= tier.rawValue }.count }

    // MARK: Names

    private func name(_ id: String, at c: CLLocationCoordinate2D) {
        guard !naming.contains(id), !geocoder.isGeocoding else { return }
        naming.insert(id)
        geocoder.reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude)) { marks, _ in
            DispatchQueue.main.async {
                self.naming.remove(id)
                guard let m = marks?.first else { return }
                let name = m.subLocality ?? m.thoroughfare.map { "Around \($0)" } ?? m.locality ?? "Unnamed zone"
                self.records[id]?.name = name
                if self.current?.id == id { self.current?.name = name }
                self.scheduleSave()
            }
        }
    }

    func reset() {
        records = [:]
        current = nil
        save()
    }

    // MARK: Saving

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    func save() {
        if let d = try? JSONEncoder().encode(records) { try? d.write(to: fileURL, options: .atomic) }
    }
}
