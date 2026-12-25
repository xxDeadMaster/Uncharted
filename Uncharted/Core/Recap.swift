import Foundation
import UserNotifications

/// A Sunday-evening notification about your week. Rewritten as the week goes on, so it's up to date when it arrives.
enum Recap {
    private static let id = "uncharted.recap"
    private static var lastScheduled = Date.distantPast

    /// Cheap to call often; only reschedules every half hour.
    static func scheduleSoon() {
        guard Date().timeIntervalSince(lastScheduled) > 1800 else { return }
        schedule()
    }

    static func schedule() {
        lastScheduled = Date()
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard UserDefaults.standard.bool(forKey: SettingKey.weeklyRecap) else { return }
        guard let fire = nextSundayEvening() else { return }
        let text = message(weekEnding: fire)
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = text.title
            content.body = text.body
            content.sound = .default
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            center.add(UNNotificationRequest(identifier: id, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }

    /// The coming Sunday at 6 PM (today, if it's Sunday before 6).
    private static func nextSundayEvening() -> Date? {
        var comps = DateComponents()
        comps.weekday = 1
        comps.hour = 18
        comps.minute = 0
        return Calendar.current.nextDate(after: Date(), matching: comps, matchingPolicy: .nextTime)
    }

    static func message(weekEnding sunday: Date) -> (title: String, body: String) {
        let game = GameStore.shared
        let endDay = Geo.dayNumber(sunday)
        let week = (endDay - 6)...endDay
        let lastWeek = (endDay - 13)...(endDay - 7)
        let days = game.state.dayKm2
        let total = week.reduce(0.0) { $0 + (days[$1] ?? 0) }
        let before = lastWeek.reduce(0.0) { $0 + (days[$1] ?? 0) }
        let shards = week.reduce(0) { $0 + (Explorer.shared.state.shardsByDay[$1] ?? 0) }

        guard total > 0 else {
            return ("Your week in Uncharted", "A quiet week. The fog is waiting. Even a short walk somewhere new clears fresh ground.")
        }
        var parts: [String] = []
        // Best week ever?
        var best = 0.0
        if let first = days.keys.min() {
            var end = endDay - 7
            while end >= first {
                best = max(best, ((end - 6)...end).reduce(0.0) { $0 + (days[$1] ?? 0) })
                end -= 7
            }
        }
        if total > best && best > 0 {
            parts.append("You uncovered \(Units.area(total)) this week, your best yet.")
        } else if before > 0 {
            let change = (total - before) / before * 100
            parts.append("You uncovered \(Units.area(total)) this week, \(Int(abs(change).rounded()))% \(change >= 0 ? "more" : "less") than last week.")
        } else {
            parts.append("You uncovered \(Units.area(total)) this week.")
        }
        if let top = week.max(by: { (days[$0] ?? 0) < (days[$1] ?? 0) }), (days[top] ?? 0) > 0 {
            let name = Geo.date(ofDay: top).formatted(.dateTime.weekday(.wide))
            parts.append("\(name) was your biggest day.")
        }
        if shards > 0 { parts.append("+\(shards.formatted()) Shards.") }
        if game.streak >= 3 { parts.append("\(game.streak)-day streak.") }
        return ("Your week in Uncharted", parts.joined(separator: " "))
    }
}
