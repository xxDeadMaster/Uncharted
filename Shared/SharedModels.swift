import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Data the app hands to its Home Screen widget (through the shared app group).
struct WidgetSnapshot: Codable {
    var today: String = "0"
    var todayUnit: String = "mi²"
    var goal: Double = 0
    var streak: Int = 0
    var shards: Int = 0
    var place: String = ""
    var percent: String = ""
    var level: Int = 1
    var updated = Date.distantPast

    static let group = "group.com.uncharted.app"
    static let key = "widgetSnapshot"

    static func load() -> WidgetSnapshot? {
        guard let d = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: d)
    }

    /// The picture of your fog map for the map widget, in the shared folder.
    static var mapURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget-map.png")
    }

    func save() {
        guard let d = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: WidgetSnapshot.group)?.set(d, forKey: WidgetSnapshot.key)
    }
}

#if canImport(ActivityKit)
/// The Lock Screen / Dynamic Island card while you're out exploring.
struct TripActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var symbol: String
        var mode: String
        var distance: String
        var newArea: String
        var goal: Double
        var shards: Int
    }
    var startedAt: Date
}
#endif
