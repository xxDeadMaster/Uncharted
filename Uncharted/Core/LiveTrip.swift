import UIKit
import ActivityKit

/// Shows the trip you're on in the Dynamic Island and on the Lock Screen.
final class LiveTrip {
    static let shared = LiveTrip()

    private var activity: Activity<TripActivityAttributes>?
    private var lastUpdate = Date.distantPast
    private var lastState: TripActivityAttributes.ContentState?

    private init() {
        activity = Activity<TripActivityAttributes>.activities.first
    }

    private var enabled: Bool { UserDefaults.standard.bool(forKey: SettingKey.liveActivity) }

    /// Call when the trip changes or the app opens. Starts the card if needed (only possible with the app open).
    func sync(force: Bool = false) {
        DispatchQueue.main.async { self.syncOnMain(force: force) }
    }

    private func syncOnMain(force: Bool) {
        guard enabled, let trip = TripStore.shared.active, Tracker.shared.mode != .stationary || activity != nil else {
            if !enabled { end() }
            return
        }
        let state = makeState(trip)
        if let activity {
            guard force || Date().timeIntervalSince(lastUpdate) > 15, state != lastState else { return }
            lastUpdate = Date()
            lastState = state
            Task { await activity.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(1800))) }
        } else {
            guard trip.totalMeters > 120,
                  UIApplication.shared.applicationState == .active,
                  ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            do {
                activity = try Activity.request(attributes: TripActivityAttributes(startedAt: trip.start),
                                                content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(1800)),
                                                pushType: nil)
                lastState = state
                lastUpdate = Date()
            } catch {
                activity = nil
            }
        }
    }

    func end() {
        DispatchQueue.main.async {
            let all = Activity<TripActivityAttributes>.activities
            self.activity = nil
            self.lastState = nil
            for a in all {
                Task { await a.end(nil, dismissalPolicy: .after(Date().addingTimeInterval(600))) }
            }
        }
    }

    private func makeState(_ trip: Trip) -> TripActivityAttributes.ContentState {
        let mode = Tracker.shared.mode == .stationary ? trip.mainMode : Tracker.shared.mode
        return TripActivityAttributes.ContentState(
            symbol: mode.symbol,
            mode: mode.shortLabel,
            distance: Units.distance(trip.totalMeters),
            newArea: Units.area(trip.newKm2),
            goal: Explorer.shared.goalFraction,
            shards: Explorer.shared.todayShards
        )
    }
}
