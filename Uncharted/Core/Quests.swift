import SwiftUI

/// Three new challenges every Monday. Finish one for Shards; finish all three for a bonus.
final class QuestBook: ObservableObject {
    static let shared = QuestBook()

    enum Kind: String, Codable, CaseIterable {
        case area, walk, drive, caches, landmark, collections, activeDays, goalDays
    }

    struct Quest: Codable, Identifiable {
        var id: String { kind.rawValue }
        let kind: Kind
        let target: Double
        let reward: Int
        var done = false
    }

    struct Baseline: Codable {
        var walkedM = 0.0
        var drivenM = 0.0
        var finds = 0
        var landmarks = 0
        var bronze = 0
    }

    struct State: Codable {
        var week = -1
        var quests: [Quest] = []
        var base = Baseline()
        var bonusPaid = false
    }

    static let bonus = 250

    @Published private(set) var state = State()
    private var lastCheck = Date.distantPast
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("quests.json")
    }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let s = try? JSONDecoder().decode(State.self, from: d) { state = s }
    }

    // MARK: Weeks

    /// Weeks start on Monday. Day 0 (Jan 1, 1970) was a Thursday.
    static var currentWeek: Int { (Geo.dayNumber() + 3) / 7 }
    static func firstDay(of week: Int) -> Int { week * 7 - 3 }
    var days: ClosedRange<Int> { Self.firstDay(of: state.week)...(Self.firstDay(of: state.week) + 6) }

    var resetsAt: Date { Geo.date(ofDay: Self.firstDay(of: state.week) + 7) }

    /// Makes this week's quests if it's a new week.
    func ensureWeek() {
        let week = Self.currentWeek
        guard state.week != week else { return }
        let g = GameStore.shared.state
        state = State(week: week, quests: Self.pick(week: week),
                      base: Baseline(walkedM: g.walkedM, drivenM: g.drivenM, finds: g.chests + g.gems,
                                     landmarks: g.landmarks, bronze: CollectionBook.shared.totalFound),
                      bonusPaid: false)
        save()
    }

    /// Three different quests, the same for this week every time.
    private static func pick(week: Int) -> [Quest] {
        let pool: [Quest] = [
            Quest(kind: .area, target: 0.26, reward: 200),        // 0.1 mi²
            Quest(kind: .walk, target: 8_047, reward: 200),        // 5 mi
            Quest(kind: .drive, target: 40_234, reward: 150),      // 25 mi
            Quest(kind: .caches, target: 3, reward: 200),
            Quest(kind: .landmark, target: 2, reward: 175),
            Quest(kind: .collections, target: 2, reward: 225),
            Quest(kind: .activeDays, target: 4, reward: 175),
            Quest(kind: .goalDays, target: 3, reward: 200)
        ]
        var seed = UInt64(truncatingIfNeeded: week) &* 0x9E37_79B9_7F4A_7C15 | 1
        var bag = pool
        var out: [Quest] = []
        while out.count < 3 && !bag.isEmpty {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            out.append(bag.remove(at: Int(seed % UInt64(bag.count))))
        }
        // Walking and driving miles together would favor one kind of week; swap driving out.
        if out.contains(where: { $0.kind == .walk }), let i = out.firstIndex(where: { $0.kind == .drive }),
           let swap = bag.first(where: { $0.kind != .walk && $0.kind != .drive }) {
            out[i] = swap
        }
        return out
    }

    // MARK: Progress

    func progress(_ q: Quest) -> Double {
        let g = GameStore.shared.state
        let b = state.base
        switch q.kind {
        case .area: return days.reduce(0.0) { $0 + (g.dayKm2[$1] ?? 0) }
        case .walk: return max(0, g.walkedM - b.walkedM)
        case .drive: return max(0, g.drivenM - b.drivenM)
        case .caches: return Double(max(0, g.chests + g.gems - b.finds))
        case .landmark: return Double(max(0, g.landmarks - b.landmarks))
        case .collections: return Double(max(0, CollectionBook.shared.totalFound - b.bronze))
        case .activeDays: return Double(days.filter { (g.dayKm2[$0] ?? 0) > 0 }.count)
        case .goalDays: return Double(days.filter { (g.dayKm2[$0] ?? 0) >= DailyGoal.currentKm2 }.count)
        }
    }

    func fraction(_ q: Quest) -> Double { q.done ? 1 : min(1, progress(q) / max(0.0001, q.target)) }

    /// Pays out anything just finished. Cheap enough to call often.
    func check(force: Bool = false) {
        ensureWeek()
        guard force || Date().timeIntervalSince(lastCheck) > 20 else { return }
        lastCheck = Date()
        var changed = false
        for i in state.quests.indices where !state.quests[i].done {
            let q = state.quests[i]
            guard progress(q) >= q.target else { continue }
            state.quests[i].done = true
            changed = true
            let got = Explorer.shared.award(q.reward)
            GameStore.shared.celebrate(GameStore.Celebration(title: "Quest done: \(title(q))", detail: "+\(got) Shards", symbol: "checkmark.seal.fill"))
        }
        if !state.bonusPaid, !state.quests.isEmpty, state.quests.allSatisfy(\.done) {
            state.bonusPaid = true
            changed = true
            let got = Explorer.shared.award(Self.bonus)
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                GameStore.shared.celebrate(GameStore.Celebration(title: "All quests done!", detail: "Weekly bonus · +\(got) Shards", symbol: "crown.fill"))
            }
        }
        if changed { save() }
    }

    // MARK: Words

    func title(_ q: Quest) -> String {
        switch q.kind {
        case .area: return "Uncover \(Units.area(q.target)) of new ground"
        case .walk: return "Walk \(Units.longDistance(q.target))"
        case .drive: return "Drive \(Units.longDistance(q.target))"
        case .caches: return "Find \(Int(q.target)) caches or gems"
        case .landmark: return "Visit \(Int(q.target)) landmarks"
        case .collections: return "Find \(Int(q.target)) places for your collections"
        case .activeDays: return "Explore on \(Int(q.target)) different days"
        case .goalDays: return "Fill your goal ring \(Int(q.target)) times"
        }
    }

    func symbol(_ q: Quest) -> String {
        switch q.kind {
        case .area: return "square.dashed"
        case .walk: return "figure.walk"
        case .drive: return "car"
        case .caches: return "shippingbox"
        case .landmark: return "building.columns"
        case .collections: return "binoculars"
        case .activeDays: return "calendar"
        case .goalDays: return "target"
        }
    }

    func progressText(_ q: Quest) -> String {
        let p = min(progress(q), q.target)
        switch q.kind {
        case .area: return "\(Units.area(p)) of \(Units.area(q.target))"
        case .walk, .drive: return "\(Units.distance(p)) of \(Units.longDistance(q.target))"
        default: return "\(Int(p)) of \(Int(q.target))"
        }
    }

    func reset() {
        state = State()
        save()
        ensureWeek()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(state) { try? d.write(to: fileURL, options: .atomic) }
    }
}
