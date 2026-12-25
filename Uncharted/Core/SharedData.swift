import Foundation
import WidgetKit

/// Keeps the Home Screen widget up to date without waking it too often.
enum SharedData {
    private static var last = Date.distantPast

    static func publish(force: Bool = false) {
        guard force || Date().timeIntervalSince(last) > 600 else { return }
        last = Date()
        let work = {
            let game = GameStore.shared
            let area = Units.area(game.today).components(separatedBy: " ")
            var snap = WidgetSnapshot()
            snap.today = area.first ?? "0"
            snap.todayUnit = area.last ?? ""
            snap.goal = Explorer.shared.goalFraction
            snap.streak = game.streak
            snap.shards = Explorer.shared.state.shards
            snap.level = game.level
            if let p = PlaceBook.shared.current {
                snap.place = p.city
                if let pct = PlaceBook.shared.summary().cities.first(where: { $0.name == p.city })?.percent {
                    snap.percent = Units.percent(pct)
                }
            }
            snap.updated = Date()
            snap.save()
            WidgetCenter.shared.reloadAllTimelines()
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
        publishMap(force: force)
    }

    private static var lastMap = Date.distantPast

    /// Draws your fog map around where you are, for the Home Screen map widget (every 20 minutes at most).
    static func publishMap(force: Bool = false) {
        DispatchQueue.main.async {
            guard force || Date().timeIntervalSince(lastMap) > 1200,
                  let url = WidgetSnapshot.mapURL,
                  let center = Tracker.shared.location?.coordinate else { return }
            lastMap = Date()
            let style = FogStyle.shown(UserDefaults.standard.string(forKey: SettingKey.fogStyle) ?? "")
            ShareCardMaker.mapImage(center: center, widthMeters: 2600, size: CGSize(width: 360, height: 170), scale: 2, style: style) { img in
                guard let data = img?.pngData() else { return }
                try? data.write(to: url, options: .atomic)
                WidgetCenter.shared.reloadTimelines(ofKind: "UnchartedMap")
            }
        }
    }
}
