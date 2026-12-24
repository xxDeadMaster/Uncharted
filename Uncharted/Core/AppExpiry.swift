import Foundation
import UserNotifications

/// When the free sideload stops working, read from the signing profile Sideloadly puts inside the app.
enum AppExpiry {
    static let lifetime: TimeInterval = 7 * 86_400

    /// nil when the app has no signing profile with a date.
    static let date: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        // The profile is a signed wrapper around a plain property list; pull the list out.
        let text = String(decoding: data, as: UTF8.self)
        guard let start = text.range(of: "<?xml"), let end = text.range(of: "</plist>"),
              start.lowerBound < end.upperBound,
              let plistData = String(text[start.lowerBound..<end.upperBound]).data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }()

    static var timeLeft: TimeInterval? { date.map { $0.timeIntervalSinceNow } }

    /// Whole days left (rounded up while any time remains).
    static var daysLeft: Int? {
        guard let t = timeLeft else { return nil }
        return t <= 0 ? 0 : Int(ceil(t / 86_400))
    }

    /// 1 when just installed, 0 when it stops working.
    static var fractionLeft: Double {
        guard let t = timeLeft else { return 0 }
        return min(1, max(0, t / lifetime))
    }

    static var endingSoon: Bool { (timeLeft ?? .infinity) < 86_400 }

    static var expired: Bool { (timeLeft ?? 1) <= 0 }

    static var untilText: String? {
        date.map { $0.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().hour().minute()) }
    }

    /// Reminders 24 hours and 2 hours before the app stops opening. Replaces earlier ones.
    static func scheduleReminders() {
        let center = UNUserNotificationCenter.current()
        let ids = ["uncharted.expiry.day", "uncharted.expiry.hours"]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard UserDefaults.standard.bool(forKey: SettingKey.expiryReminder), let d = date else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let plans: [(String, TimeInterval, String, String)] = [
                (ids[0], 86_400, "Uncharted needs a reinstall tomorrow",
                 "Your free sideload ends in 24 hours. Reinstall with Sideloadly to keep exploring. Your map is kept."),
                (ids[1], 7_200, "Uncharted stops opening in 2 hours",
                 "Plug into your laptop and reinstall with Sideloadly. Your map, trips and badges stay safe.")
            ]
            for (id, before, title, body) in plans {
                let fire = d.addingTimeInterval(-before)
                guard fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: id, content: content,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }
}
