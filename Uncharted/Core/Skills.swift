import Foundation

/// Explorer skills: one point per level, spent along three branches. Each skill needs the one above it.
enum Skill: String, CaseIterable, Identifiable, Codable {
    case wideEyes, keenEyes, nightOwl, farSight
    case luckyFind, gemSense, prospector, goldenTouch
    case earlyRiser, secondWind, ironStreak, legend

    enum Branch: Int, CaseIterable, Identifiable {
        case pathfinder, fortune, endurance
        var id: Int { rawValue }
        var name: String {
            switch self {
            case .pathfinder: return "Pathfinder"
            case .fortune: return "Fortune"
            case .endurance: return "Endurance"
            }
        }
        var blurb: String {
            switch self {
            case .pathfinder: return "see & reveal more"
            case .fortune: return "treasure & Shards"
            case .endurance: return "keep your streak"
            }
        }
        var skills: [Skill] { Skill.allCases.filter { $0.branch == self }.sorted { $0.tier < $1.tier } }
    }

    var id: String { rawValue }

    var branch: Branch {
        switch self {
        case .wideEyes, .keenEyes, .nightOwl, .farSight: return .pathfinder
        case .luckyFind, .gemSense, .prospector, .goldenTouch: return .fortune
        case .earlyRiser, .secondWind, .ironStreak, .legend: return .endurance
        }
    }

    var tier: Int {
        switch self {
        case .wideEyes, .luckyFind, .earlyRiser: return 0
        case .keenEyes, .gemSense, .secondWind: return 1
        case .nightOwl, .prospector, .ironStreak: return 2
        case .farSight, .goldenTouch, .legend: return 3
        }
    }

    var name: String {
        switch self {
        case .wideEyes: return "Wide eyes"
        case .keenEyes: return "Keen eyes"
        case .nightOwl: return "Night owl"
        case .farSight: return "Far sight"
        case .luckyFind: return "Lucky find"
        case .gemSense: return "Gem sense"
        case .prospector: return "Prospector"
        case .goldenTouch: return "Golden touch"
        case .earlyRiser: return "Early riser"
        case .secondWind: return "Second wind"
        case .ironStreak: return "Iron streak"
        case .legend: return "Legend"
        }
    }

    /// The short line under the medallion.
    var short: String {
        switch self {
        case .wideEyes: return "+10% reveal"
        case .keenEyes: return "+20% reveal"
        case .nightOwl: return "lantern at night"
        case .farSight: return "2× AR range"
        case .luckyFind: return "+10% chest odds"
        case .gemSense: return "+50% gem odds"
        case .prospector: return "+15% Shards"
        case .goldenTouch: return "2× chest Shards"
        case .earlyRiser: return "+1 freeze / month"
        case .secondWind: return "easier weekends"
        case .ironStreak: return "1 free save / week"
        case .legend: return "+25% XP"
        }
    }

    /// The full sentence on the learn card.
    var detail: String {
        switch self {
        case .wideEyes: return "Your reveal circle is 10% bigger on foot."
        case .keenEyes: return "Your reveal circle grows another 20% on foot."
        case .nightOwl: return "After dark your lantern clears 15% more around you."
        case .farSight: return "The AR fog view looks twice as far for new ground and treasure."
        case .luckyFind: return "Mystery chests turn up 10% more often."
        case .gemSense: return "Rare gems turn up 50% more often."
        case .prospector: return "New ground pays 15% more Shards."
        case .goldenTouch: return "Mystery chests pay double Shards."
        case .earlyRiser: return "A free streak freeze arrives at the start of every month."
        case .secondWind: return "Your daily goal is 25% smaller on Saturdays and Sundays."
        case .ironStreak: return "Once a week, one missed day is forgiven without using a freeze."
        case .legend: return "Everything you uncover gives 25% more XP."
        }
    }

    /// The skill you need first, if any.
    var requires: Skill? { tier == 0 ? nil : branch.skills.first { $0.tier == tier - 1 } }
}

final class SkillBook: ObservableObject {
    static let shared = SkillBook()
    static let resetCost = 300

    struct State: Codable {
        var learned: [Skill] = []
        var freezeMonth = 0          // last month Early riser paid out (year * 12 + month)
        var ironWeek = 0             // last week Iron streak was used
    }

    @Published private(set) var state = State()
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("skills.json")

    private init() {
        if let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(State.self, from: d) { state = s }
    }

    func has(_ s: Skill) -> Bool { state.learned.contains(s) }

    /// One point per level after the first.
    var earned: Int { max(0, GameStore.shared.level - 1) }
    var points: Int { max(0, earned - state.learned.count) }

    enum Status { case learned, available, needsPoint, locked }

    func status(_ s: Skill) -> Status {
        if has(s) { return .learned }
        if let r = s.requires, !has(r) { return .locked }
        return points > 0 ? .available : .needsPoint
    }

    @discardableResult
    func learn(_ s: Skill) -> Bool {
        guard status(s) == .available else { return false }
        state.learned.append(s)
        save()
        if s == .earlyRiser { grantMonthlyFreeze() }
        if s == .luckyFind || s == .gemSense, let c = Tracker.shared.location?.coordinate {
            TreasureHunter.shared.refresh(around: c, force: true)
        }
        return true
    }

    func reset() -> Bool {
        guard !state.learned.isEmpty, Explorer.shared.spend(Self.resetCost) else { return false }
        state.learned = []
        save()
        return true
    }

    // MARK: Effects

    /// Multiplier for the reveal circle on foot.
    var revealBoost: Double {
        var k = 1.0
        if has(.wideEyes) { k += 0.10 }
        if has(.keenEyes) { k += 0.20 }
        if has(.nightOwl) && DayNight.shared.isNight { k += 0.15 }
        return k
    }
    var chestBoost: Double { has(.luckyFind) ? 1.10 : 1 }
    var gemBoost: Double { has(.gemSense) ? 1.5 : 1 }
    var shardBoost: Double { has(.prospector) ? 1.15 : 1 }
    var chestShards: Int { has(.goldenTouch) ? 2 : 1 }
    var xpBoost: Double { has(.legend) ? 1.25 : 1 }
    var arRange: Double { has(.farSight) ? 2 : 1 }
    var weekendGoal: Double {
        guard has(.secondWind) else { return 1 }
        return Calendar.current.isDateInWeekend(Date()) ? 0.75 : 1
    }

    /// Early riser: one free freeze each month.
    func grantMonthlyFreeze() {
        guard has(.earlyRiser) else { return }
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        let month = (c.year ?? 0) * 12 + (c.month ?? 0)
        guard state.freezeMonth != month else { return }
        state.freezeMonth = month
        save()
        Explorer.shared.giveFreeze()
    }

    /// Iron streak: one forgiven day per week.
    var ironAvailable: Bool { has(.ironStreak) && state.ironWeek != Self.week }
    func useIron() {
        state.ironWeek = Self.week
        save()
    }
    private static var week: Int {
        let c = Calendar.current.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        return (c.yearForWeekOfYear ?? 0) * 60 + (c.weekOfYear ?? 0)
    }

    func wipe() {
        state = State()
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(state) { try? d.write(to: url, options: .atomic) }
    }
}
