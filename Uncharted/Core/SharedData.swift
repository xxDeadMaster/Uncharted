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
            if let p = PlaceBook.shared.current { snap.place = p.city }
            snap.updated = Date()
            snap.save()
            WidgetCenter.shared.reloadAllTimelines()
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }
}
