import SwiftUI
import MapKit

/// You: starter picks, Shards, what you own and have equipped, profile, boosts and the daily bounty.
final class Explorer: ObservableObject {
    static let shared = Explorer()

    struct Bounty: Codable {
        var day: Int
        var lat: Double
        var lon: Double
        var claimed = false
        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    }

    struct State: Codable {
        var picked = false
        var starterMap = "map.clouds"
        var starterMarker = "marker.arrow"
        var shards = 0
        var earned = 0
        var owned: [String] = []
        var equipped: [String: String] = [:]
        var name = ""
        var freezes = 0
        var frozenDays: [Int] = []
        var doubleUntil: Date?
        var radarUntil: Date?
        var luckyUntil: Date?
        var goalPaidDay = 0
        var shardsByDay: [Int: Int] = [:]
        var bounty: Bounty?
        var headStart = false
        var carry: Double?
    }

    @Published private(set) var state = State()
    @Published private(set) var avatar: UIImage?

    private let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var fileURL: URL { docs.appendingPathComponent("explorer.json") }
    private var avatarURL: URL { docs.appendingPathComponent("avatar.jpg") }
    private var saveWork: DispatchWorkItem?

    private init() {
        if let d = try? Data(contentsOf: fileURL), let s = try? JSONDecoder().decode(State.self, from: d) {
            state = s
        }
        if let d = try? Data(contentsOf: avatarURL) { avatar = UIImage(data: d) }
        retireSnow()
    }

    /// 2.2: the Snowfall design left the Shop (it comes free every December). Owners get their Shards back.
    private func retireSnow() {
        guard state.owned.contains("map.snow") else { return }
        state.owned.removeAll { $0 == "map.snow" }
        state.shards += 4500
        if state.starterMap == "map.snow" { state.starterMap = "map.clouds" }
        if UserDefaults.standard.string(forKey: SettingKey.fogStyle) == FogStyle.snow.rawValue {
            let fallback = Catalog.item(state.starterMap).map { $0.value } ?? FogStyle.clouds.rawValue
            UserDefaults.standard.set(fallback, forKey: SettingKey.fogStyle)
        }
        save()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            GameStore.shared.celebrate(GameStore.Celebration(title: "Snowfall refunded",
                                                             detail: "+4,500 Shards · snow still falls free every December",
                                                             symbol: "snowflake"))
        }
    }

    /// Pays for things outside the Shop, like resetting skills.
    func spend(_ n: Int) -> Bool {
        guard state.shards >= n else { return false }
        state.shards -= n
        save()
        return true
    }

    /// A free streak freeze (Early riser skill).
    func giveFreeze() {
        state.freezes += 1
        save()
        GameStore.shared.celebrate(GameStore.Celebration(title: "Early riser", detail: "A free streak freeze for this month", symbol: "snowflake"))
    }

    // MARK: Starter picks

    /// First launch: the map and marker you keep for good.
    func pickStarters(map: String, marker: String) {
        state.starterMap = map
        state.starterMarker = marker
        state.picked = true
        state.equipped[ItemKind.marker.rawValue] = marker
        state.equipped[ItemKind.map.rawValue] = map
        if let style = Catalog.item(map).flatMap({ FogStyle(rawValue: $0.value) }) {
            UserDefaults.standard.set(style.rawValue, forKey: SettingKey.fogStyle)
        }
        giveHeadStart()
        save()
    }

    /// A welcome gift, plus Shards for what existing explorers had already uncovered.
    private func giveHeadStart() {
        guard !state.headStart else { return }
        state.headStart = true
        let past = min(3000, GameStore.shared.state.xp / 5)
        state.shards += 300 + past
        state.earned += 300 + past
        state.carry = 0
    }

    // MARK: Owning and equipping

    func owns(_ item: ShopItem) -> Bool {
        if item.free { return true }
        if item.starter { return item.id == state.starterMap || item.id == state.starterMarker }
        return state.owned.contains(item.id)
    }

    func equippedID(_ kind: ItemKind) -> String? {
        if kind == .map {
            let raw = UserDefaults.standard.string(forKey: SettingKey.fogStyle) ?? FogStyle.clouds.rawValue
            return "map." + raw
        }
        if let id = state.equipped[kind.rawValue] { return id }
        switch kind {
        case .marker: return state.starterMarker
        case .trail: return "trail.gold"
        case .effect: return "effect.pulse"
        case .frame: return "frame.none"
        case .icon: return "icon.obsidian"
        default: return nil
        }
    }

    func equipped(_ kind: ItemKind) -> ShopItem? { Catalog.item(equippedID(kind)) }

    func isEquipped(_ item: ShopItem) -> Bool { equippedID(item.kind) == item.id }

    enum Status: Equatable {
        case equipped, owned, buy, short(Int), locked(Int), notYours
    }

    func status(_ item: ShopItem, level: Int) -> Status {
        if item.kind != .boost {
            if isEquipped(item) { return .equipped }
            if owns(item) { return .owned }
            if item.starter { return .notYours }
        }
        if level < item.level { return .locked(item.level) }
        if state.shards < item.price { return .short(item.price - state.shards) }
        return .buy
    }

    @discardableResult
    func buy(_ item: ShopItem, level: Int) -> Bool {
        guard status(item, level: level) == .buy else { return false }
        state.shards -= item.price
        switch item.id {
        case "boost.freeze": state.freezes += 1
        case "boost.radar": state.radarUntil = max(state.radarUntil ?? Date(), Date()).addingTimeInterval(86_400)
        case "boost.double": state.doubleUntil = max(state.doubleUntil ?? Date(), Date()).addingTimeInterval(86_400)
        case "boost.lucky": state.luckyUntil = max(state.luckyUntil ?? Date(), Date()).addingTimeInterval(86_400)
        default:
            state.owned.append(item.id)
            equip(item)
        }
        if item.id == "boost.radar" || item.id == "boost.lucky", let c = Tracker.shared.location?.coordinate {
            TreasureHunter.shared.refresh(around: c, force: true)
        }
        save()
        return true
    }

    func equip(_ item: ShopItem) {
        guard owns(item), item.kind != .boost else { return }
        switch item.kind {
        case .map:
            UserDefaults.standard.set(item.value, forKey: SettingKey.fogStyle)
        case .icon:
            let name: String? = item.value == "obsidian" ? nil : "AppIcon-" + item.value.capitalized
            if UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != name {
                UIApplication.shared.setAlternateIconName(name) { _ in }
            }
        default: break
        }
        state.equipped[item.kind.rawValue] = item.id
        save()
        objectWillChange.send()
    }

    /// Titles can be taken off to show your level title instead.
    func unequipTitle() {
        state.equipped[ItemKind.title.rawValue] = nil
        save()
    }

    /// Leave your companion at home.
    func unequipCompanion() {
        state.equipped[ItemKind.companion.rawValue] = nil
        save()
        objectWillChange.send()
    }

    var ownedMaps: [FogStyle] {
        Catalog.maps.filter(owns).compactMap { FogStyle(rawValue: $0.value) }
    }

    // MARK: Earning

    var doubleActive: Bool { (state.doubleUntil ?? .distantPast) > Date() }
    var radarActive: Bool { (state.radarUntil ?? .distantPast) > Date() }
    var luckyActive: Bool { (state.luckyUntil ?? .distantPast) > Date() }
    var todayShards: Int { state.shardsByDay[Geo.dayNumber()] ?? 0 }

    /// New ground pays Shards. Walking reveals the finest cells, so it pays the most per mile.
    /// Roughly: 1 mile on foot ≈ 35 Shards, 10 miles by car ≈ 50, a flight ≈ 15–40.
    func earn(from r: RevealResult, cap: Int? = nil) {
        guard r.fine + r.road + r.sky > 0 else { return }
        let fresh = (Double(r.fine) * 0.35 + Double(r.road) * 0.15 + Double(r.sky) * 0.5) * SkillBook.shared.shardBoost
        var total = (state.carry ?? 0) + fresh
        if let cap { total = min(total, Double(cap)) }
        let whole = Int(total)
        state.carry = total - Double(whole)
        if whole > 0 { add(whole) }
        checkGoal()
    }

    /// Treasure, levels, badges and goals.
    @discardableResult
    func award(_ n: Int) -> Int {
        add(n)
    }

    @discardableResult
    private func add(_ n: Int) -> Int {
        let amount = (doubleActive || WeatherWatch.shared.bonusActive) ? n * 2 : n
        let apply = {
            self.state.shards += amount
            self.state.earned += amount
            self.state.shardsByDay[Geo.dayNumber(), default: 0] += amount
            self.scheduleSave()
        }
        if Thread.isMainThread { apply() } else { DispatchQueue.main.async(execute: apply) }
        return amount
    }

    private func checkGoal() {
        let today = Geo.dayNumber()
        guard state.goalPaidDay != today, GameStore.shared.today >= DailyGoal.currentKm2 else { return }
        state.goalPaidDay = today
        let got = add(25)
        GameStore.shared.celebrate(GameStore.Celebration(title: "Daily goal reached", detail: "+\(got) Shards", symbol: "target"))
        SharedData.publish(force: true)
    }

    var goalFraction: Double { min(1, GameStore.shared.today / max(0.0001, DailyGoal.currentKm2)) }

    // MARK: Streak freezes

    var frozenDays: Set<Int> { Set(state.frozenDays) }

    /// Spends freezes on missed days right before today, so a streak isn't lost.
    func applyFreezes() {
        SkillBook.shared.grantMonthlyFreeze()
        let iron = SkillBook.shared.ironAvailable ? 1 : 0
        guard state.freezes + iron > 0 else { return }
        let active = Set(GameStore.shared.state.dayKm2.filter { $0.value > 0 }.keys).union(frozenDays)
        let yesterday = Geo.dayNumber() - 1
        var missing: [Int] = []
        var d = yesterday
        while !active.contains(d) && missing.count < state.freezes + iron && d > yesterday - 7 {
            missing.append(d)
            d -= 1
        }
        // Only worth it if there's a streak on the far side of the gap.
        guard !missing.isEmpty, active.contains(d) else { return }
        let paidByIron = min(iron, missing.count)
        if paidByIron > 0 { SkillBook.shared.useIron() }
        state.freezes -= missing.count - paidByIron
        state.frozenDays += missing
        GameStore.shared.celebrate(GameStore.Celebration(title: "Streak saved",
                                                         detail: "\(missing.count) streak freeze\(missing.count == 1 ? "" : "s") used",
                                                         symbol: "snowflake"))
        save()
    }

    // MARK: Daily bounty

    /// One special spot in the fog each day, a short trip from where you are.
    func bounty(near c: CLLocationCoordinate2D) -> Treasure? {
        let day = Geo.dayNumber()
        if state.bounty?.day != day {
            guard let spot = Self.findBountySpot(near: c, day: day) else { return nil }
            state.bounty = Bounty(day: day, lat: spot.latitude, lon: spot.longitude)
            scheduleSave()
        }
        guard let b = state.bounty, !b.claimed else { return nil }
        return Treasure(id: "bounty-\(day)", kind: .bounty, coordinate: b.coordinate, title: "Daily bounty", xp: 200)
    }

    func claimBounty() {
        state.bounty?.claimed = true
        scheduleSave()
    }

    private static func findBountySpot(near c: CLLocationCoordinate2D, day: Int) -> CLLocationCoordinate2D? {
        var seed = UInt64(truncatingIfNeeded: day) &* 0x9E37_79B9_7F4A_7C15
        func next() -> Double {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Double(seed % 10_000) / 10_000
        }
        for _ in 0..<10 {
            let bearing = next() * 2 * .pi
            let meters = 700 + next() * 1100
            let dLat = meters * cos(bearing) / 111_320
            let dLon = meters * sin(bearing) / (111_320 * max(0.2, cos(c.latitude * .pi / 180)))
            let p = CLLocationCoordinate2D(latitude: c.latitude + dLat, longitude: c.longitude + dLon)
            if !FogStore.shared.isUncovered(p) { return p }
        }
        return nil
    }

    // MARK: Profile

    var displayName: String { state.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Explorer" : state.name }

    func setName(_ name: String) {
        state.name = String(name.prefix(24))
        save()
    }

    func setAvatar(_ image: UIImage?) {
        avatar = image
        if let image, let d = Self.square(image)?.jpegData(compressionQuality: 0.85) {
            try? d.write(to: avatarURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: avatarURL)
        }
    }

    private static func square(_ image: UIImage) -> UIImage? {
        let side = min(image.size.width, image.size.height)
        let target: CGFloat = 600
        let scale = target / side
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format).image { _ in
            image.draw(in: CGRect(x: (target - size.width) / 2, y: (target - size.height) / 2, width: size.width, height: size.height))
        }
    }

    /// The title under your name: one you bought, or your level title.
    func titleText(level: Int) -> String {
        equipped(.title)?.name ?? GameStore.shared.title(for: level)
    }

    func reset() {
        let keepPicks = (state.picked, state.starterMap, state.starterMarker, state.name)
        state = State()
        state.picked = keepPicks.0
        state.starterMap = keepPicks.1
        state.starterMarker = keepPicks.2
        state.name = keepPicks.3
        state.headStart = true
        state.equipped[ItemKind.marker.rawValue] = keepPicks.2
        if let style = Catalog.item(keepPicks.1).flatMap({ FogStyle(rawValue: $0.value) }) {
            UserDefaults.standard.set(style.rawValue, forKey: SettingKey.fogStyle)
        }
        UIApplication.shared.setAlternateIconName(nil) { _ in }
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
