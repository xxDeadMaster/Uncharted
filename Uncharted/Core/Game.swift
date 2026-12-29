import Foundation
import MapKit

/// XP, levels, distances, streaks, treasures and badges. Saved on the phone.
final class GameStore: ObservableObject {
    static let shared = GameStore()

    struct State: Codable {
        var xp = 0
        var walkedM = 0.0
        var drivenM = 0.0
        var flownM = 0.0
        var dayKm2: [Int: Double] = [:]
        var collected: [String: Date] = [:]
        var chests = 0
        var gems = 0
        var landmarks = 0
        var badges: [String: Date] = [:]
        var nightOwl = false
        var earlyBird = false
        var trips = 0
        var moonstones: Int?
    }

    @Published private(set) var state = State()
    /// The latest thing worth celebrating (shown as a banner on the map).
    @Published var celebration: Celebration?

    struct Celebration: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let detail: String
        let symbol: String
    }

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("game.json")
    }
    private var saveWork: DispatchWorkItem?

    private init() {
        if let d = try? Data(contentsOf: fileURL), let s = try? JSONDecoder().decode(State.self, from: d) {
            state = s
        }
    }

    // MARK: Recording

    func record(_ r: RevealResult, at date: Date = Date(), imported: Bool = false) {
        guard !r.isEmpty else { return }
        let gained = Int((Double(r.fine * 2 + r.road * 3 + r.sky * 10) * SkillBook.shared.xpBoost).rounded())
        let before = level
        state.xp += gained
        state.dayKm2[Geo.dayNumber(date), default: 0] += r.newKm2
        let hour = Calendar.current.component(.hour, from: date)
        if hour < 4 { state.nightOwl = true }
        if hour >= 4 && hour < 6 { state.earlyBird = true }
        Explorer.shared.earn(from: r, cap: imported ? 2000 : nil)
        if level > before {
            let got = Explorer.shared.award(30 * level)
            celebrate(Celebration(title: "Level \(level)!", detail: "You're now a \(title(for: level)) · +\(got) Shards", symbol: "star.fill"))
        }
        checkBadges()
        Recap.scheduleSoon()
        SharedData.publish()
        QuestBook.shared.check()
        scheduleSave()
    }

    func addDistance(_ meters: Double, mode: TravelMode) {
        switch mode {
        case .walking: state.walkedM += meters
        case .driving: state.drivenM += meters
        case .flying: state.flownM += meters
        case .stationary: return
        }
        scheduleSave()
    }

    /// XP from things outside the fog (collections), with the usual level-up payout.
    func addXP(_ n: Int) {
        let before = level
        state.xp += n
        if level > before {
            let got = Explorer.shared.award(30 * level)
            celebrate(Celebration(title: "Level \(level)!", detail: "You're now a \(title(for: level)) · +\(got) Shards", symbol: "star.fill"))
        }
        scheduleSave()
    }

    func tripFinished() {
        state.trips += 1
        scheduleSave()
    }

    func isCollected(_ id: String) -> Bool { state.collected[id] != nil }

    func collect(_ t: Treasure) {
        guard state.collected[t.id] == nil else { return }
        state.collected[t.id] = Date()
        state.xp += t.xp
        switch t.kind {
        case .chest: state.chests += 1
        case .gem: state.gems += 1
        case .landmark: state.landmarks += 1
        case .bounty: Explorer.shared.claimBounty()
        case .moonstone: state.moonstones = (state.moonstones ?? 0) + 1
        }
        let got = Explorer.shared.award(t.kind.shards * (t.kind == .chest ? SkillBook.shared.chestShards : 1))
        celebrate(Celebration(title: "\(t.title) found!", detail: "+\(t.xp) XP · +\(got) Shards", symbol: t.kind.symbol))
        QuestBook.shared.check(force: true)
        checkBadges(force: true)
        scheduleSave()
    }

    func celebrate(_ c: Celebration) {
        DispatchQueue.main.async { self.celebration = c }
    }

    // MARK: Levels

    static let titles = ["Newcomer", "Wanderer", "Scout", "Rambler", "Explorer", "Voyager", "Pathfinder",
                         "Trailblazer", "Navigator", "Cartographer", "Pioneer", "Globetrotter", "Legend"]

    /// Total XP needed to reach a level.
    static func xpFor(level: Int) -> Int { 250 * level * (level - 1) }

    var level: Int {
        var l = 1
        while Self.xpFor(level: l + 1) <= state.xp { l += 1 }
        return l
    }

    func title(for level: Int) -> String { Self.titles[min(Self.titles.count - 1, max(0, level - 1))] }

    /// 0…1 progress toward the next level.
    var levelProgress: Double {
        let lo = Self.xpFor(level: level), hi = Self.xpFor(level: level + 1)
        return Double(state.xp - lo) / Double(max(1, hi - lo))
    }

    // MARK: Streaks

    var today: Double { state.dayKm2[Geo.dayNumber()] ?? 0 }

    /// Days in a row with something new uncovered (today can still be in progress).
    var streak: Int {
        let days = Set(state.dayKm2.filter { $0.value > 0 }.keys).union(Explorer.shared.frozenDays)
        var d = Geo.dayNumber()
        if !days.contains(d) { d -= 1 }
        var n = 0
        while days.contains(d) { n += 1; d -= 1 }
        return n
    }

    // MARK: Badges

    private var lastBadgeCheck: Date = .distantPast

    func checkBadges(force: Bool = false) {
        guard force || Date().timeIntervalSince(lastBadgeCheck) > 20 else { return }
        lastBadgeCheck = Date()
        let summary = PlaceBook.shared.summary()
        for b in Badge.all where state.badges[b.id] == nil {
            let p = b.progress(self, summary)
            if p.current >= p.target {
                state.badges[b.id] = Date()
                state.xp += 100
                let got = Explorer.shared.award(40)
                celebrate(Celebration(title: "Badge: \(b.title)", detail: "+100 XP · +\(got) Shards", symbol: b.symbol))
            }
        }
    }

    func reset() {
        state = State()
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
        if let d = try? JSONEncoder().encode(state) { try? d.write(to: fileURL, options: .atomic) }
    }
}

/// A badge and how to work out how close you are to it.
struct Badge: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let hue: Double
    let progress: (GameStore, PlaceBook.Summary) -> (current: Double, target: Double)

    static let mile = 1609.344

    static let all: [Badge] = [
        Badge(id: "first", title: "First steps", detail: "Uncover your first spot", symbol: "shoeprints.fill", hue: 0.47) { g, _ in
            (g.state.xp > 0 ? 1 : 0, 1) },
        Badge(id: "walk10", title: "10-mile walk", detail: "Walk 10 miles in total", symbol: "figure.walk", hue: 0.6) { g, _ in
            (g.state.walkedM / Badge.mile, 10) },
        Badge(id: "walk100", title: "Trekker", detail: "Walk 100 miles in total", symbol: "figure.hiking", hue: 0.6) { g, _ in
            (g.state.walkedM / Badge.mile, 100) },
        Badge(id: "drive100", title: "Road trip", detail: "Drive 100 miles", symbol: "car.fill", hue: 0.1) { g, _ in
            (g.state.drivenM / Badge.mile, 100) },
        Badge(id: "drive1000", title: "Long haul", detail: "Drive 1,000 miles", symbol: "road.lanes", hue: 0.1) { g, _ in
            (g.state.drivenM / Badge.mile, 1000) },
        Badge(id: "fly", title: "First flight", detail: "Uncover land from a plane", symbol: "airplane", hue: 0.47) { g, _ in
            (g.state.flownM > 1000 ? 1 : 0, 1) },
        Badge(id: "fly5000", title: "Frequent flyer", detail: "Fly 5,000 miles", symbol: "airplane.departure", hue: 0.55) { g, _ in
            (g.state.flownM / Badge.mile, 5000) },
        Badge(id: "streak5", title: "5-day streak", detail: "Uncover something 5 days in a row", symbol: "flame.fill", hue: 0.12) { g, _ in
            (Double(g.streak), 5) },
        Badge(id: "streak30", title: "30-day streak", detail: "Uncover something 30 days in a row", symbol: "flame.circle.fill", hue: 0.05) { g, _ in
            (Double(g.streak), 30) },
        Badge(id: "state2", title: "New state", detail: "Uncover land in a second state", symbol: "mountain.2.fill", hue: 0.04) { _, s in
            (Double(s.states.count), 2) },
        Badge(id: "state10", title: "Ten states", detail: "Uncover land in 10 states", symbol: "map.fill", hue: 0.04) { _, s in
            (Double(s.states.count), 10) },
        Badge(id: "country2", title: "New country", detail: "Uncover land in a second country", symbol: "globe.americas.fill", hue: 0.72) { _, s in
            (Double(s.countries.count), 2) },
        Badge(id: "cities25", title: "City hopper", detail: "Uncover 25 cities", symbol: "building.2.fill", hue: 0.8) { _, s in
            (Double(s.cities.count), 25) },
        Badge(id: "area10", title: "10 square miles", detail: "Uncover 10 mi²", symbol: "square.dashed", hue: 0.47) { _, s in
            (s.world.km2 / Geo.km2PerMi2, 10) },
        Badge(id: "area1000", title: "1,000 square miles", detail: "Uncover 1,000 mi²", symbol: "square.grid.3x3.fill", hue: 0.47) { _, s in
            (s.world.km2 / Geo.km2PerMi2, 1000) },
        Badge(id: "owl", title: "Night owl", detail: "Uncover something after midnight", symbol: "moon.stars.fill", hue: 0.7) { g, _ in
            (g.state.nightOwl ? 1 : 0, 1) },
        Badge(id: "bird", title: "Early bird", detail: "Uncover something before 6 AM", symbol: "sunrise.fill", hue: 0.1) { g, _ in
            (g.state.earlyBird ? 1 : 0, 1) },
        Badge(id: "chest5", title: "Treasure hunter", detail: "Open 5 mystery chests", symbol: "shippingbox.fill", hue: 0.12) { g, _ in
            (Double(g.state.chests), 5) },
        Badge(id: "gem", title: "Gem finder", detail: "Find a rare gem", symbol: "diamond.fill", hue: 0.75) { g, _ in
            (Double(g.state.gems), 1) },
        Badge(id: "landmark5", title: "Sightseer", detail: "Visit 5 landmarks", symbol: "building.columns.fill", hue: 0.58) { g, _ in
            (Double(g.state.landmarks), 5) }
    ]
}

// MARK: - Treasures

struct Treasure: Identifiable, Equatable {
    enum Kind: String { case chest, gem, landmark, bounty, moonstone
        var symbol: String {
            switch self {
            case .chest: return "shippingbox.fill"
            case .gem: return "diamond.fill"
            case .landmark: return "building.columns.fill"
            case .bounty: return "scope"
            case .moonstone: return "moon.stars.fill"
            }
        }
        var name: String {
            switch self {
            case .chest: return "Mystery chest"
            case .gem: return "Rare gem"
            case .landmark: return "Landmark"
            case .bounty: return "Daily bounty"
            case .moonstone: return "Moonstone"
            }
        }
        var shards: Int {
            switch self {
            case .chest: return 50
            case .gem: return 150
            case .landmark: return 75
            case .bounty: return 100
            case .moonstone: return 120
            }
        }
    }
    let id: String
    let kind: Kind
    let coordinate: CLLocationCoordinate2D
    let title: String
    let xp: Int

    static func == (a: Treasure, b: Treasure) -> Bool { a.id == b.id }
}

/// Places mystery chests and rare gems in the fog near you (the same spots for everyone, every time),
/// finds real landmarks nearby, and collects them when you get close.
final class TreasureHunter: ObservableObject {
    static let shared = TreasureHunter()

    @Published private(set) var nearby: [Treasure] = []
    private var landmarks: [Treasure] = []
    private var lastCenter: CLLocationCoordinate2D?
    private var lastLandmarkCenter: CLLocationCoordinate2D?
    private var searching = false

    func refresh(around c: CLLocationCoordinate2D, force: Bool = false) {
        if !force, let last = lastCenter, last.distance(to: c) < 300 { return }
        lastCenter = c
        var list: [Treasure] = []
        let z = 15
        let p = MKMapPoint(c)
        let size = Geo.cellSize(z)
        let reach = (Explorer.shared.radarActive ? 7000 : 3500) * MKMapPointsPerMeterAtLatitude(c.latitude)
        let x0 = Int((p.x - reach) / size), x1 = Int((p.x + reach) / size)
        let y0 = Int((p.y - reach) / size), y1 = Int((p.y + reach) / size)
        for x in stride(from: x0, through: x1, by: 1) {
            for y in stride(from: y0, through: y1, by: 1) {
                let h = Self.hash(UInt64(x) << 32 | UInt64(y))
                let roll = h % 1000
                let kind: Treasure.Kind
                let lucky = Explorer.shared.luckyActive ? 2.0 : 1.0
                let gemCut = UInt64(10 * lucky * SkillBook.shared.gemBoost)
                let chestCut = gemCut + UInt64(80 * lucky * SkillBook.shared.chestBoost)
                let moonCut = chestCut + (DayNight.shared.isNight ? 14 : 0)
                if roll < gemCut { kind = .gem } else if roll < chestCut { kind = .chest } else if roll < moonCut { kind = .moonstone } else { continue }
                let fx = Double((h >> 16) & 0xFFFF) / 65535, fy = Double((h >> 32) & 0xFFFF) / 65535
                let pt = MKMapPoint(x: (Double(x) + 0.15 + fx * 0.7) * size, y: (Double(y) + 0.15 + fy * 0.7) * size)
                let id = "\(kind.rawValue)-\(x)-\(y)"
                guard !GameStore.shared.isCollected(id), !FogStore.shared.isUncovered(pt.coordinate) else { continue }
                list.append(Treasure(id: id, kind: kind, coordinate: pt.coordinate,
                                     title: kind.name,
                                     xp: kind == .gem ? 800 : (kind == .moonstone ? 400 : 150)))
            }
        }
        if let b = Explorer.shared.bounty(near: c), !GameStore.shared.isCollected(b.id) { list.append(b) }
        nearby = list + landmarks.filter { !GameStore.shared.isCollected($0.id) }
        if lastLandmarkCenter == nil || lastLandmarkCenter!.distance(to: c) > 3000 { findLandmarks(c) }
    }

    private func findLandmarks(_ c: CLLocationCoordinate2D) {
        guard !searching else { return }
        searching = true
        let request = MKLocalPointsOfInterestRequest(center: c, radius: 6000)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [
            .museum, .park, .nationalPark, .stadium, .amusementPark, .zoo, .aquarium, .beach, .university, .library
        ])
        MKLocalSearch(request: request).start { response, _ in
            DispatchQueue.main.async {
                self.searching = false
                guard let items = response?.mapItems else { return }
                self.lastLandmarkCenter = c
                self.landmarks = items.prefix(25).compactMap { item in
                    let co = item.placemark.coordinate
                    let name = item.name ?? "Landmark"
                    let id = "landmark-\(name)-\(Int(co.latitude * 1000))-\(Int(co.longitude * 1000))"
                    return Treasure(id: id, kind: .landmark, coordinate: co, title: name, xp: 300)
                }
                if let last = self.lastCenter { self.refresh(around: last, force: true) }
            }
        }
    }

    /// Collect anything within reach of where you are.
    func collect(at c: CLLocationCoordinate2D, mode: TravelMode) {
        guard mode != .flying else { return }
        let reach: Double = mode == .driving ? 90 : 60
        for t in nearby where t.coordinate.distance(to: c) <= (t.kind == .landmark || t.kind == .bounty ? max(reach, 120) : reach) {
            GameStore.shared.collect(t)
        }
        nearby.removeAll { GameStore.shared.isCollected($0.id) }
    }

    func distanceText(_ t: Treasure, from c: CLLocationCoordinate2D?) -> String {
        guard let c else { return "" }
        return Units.distance(t.coordinate.distance(to: c))
    }

    private static func hash(_ v: UInt64) -> UInt64 {
        var z = v &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
