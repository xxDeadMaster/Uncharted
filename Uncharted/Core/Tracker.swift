import Foundation
import CoreLocation
import UIKit

/// Follows your location (also in the background), works out whether you are walking, driving or flying,
/// clears the fog, and splits your movement into trips.
final class Tracker: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = Tracker()

    @Published private(set) var mode: TravelMode = .stationary
    @Published private(set) var location: CLLocation?
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @Published private(set) var lastReveal: Date?

    private let manager = CLLocationManager()
    private var last: CLLocation?
    private var candidate: TravelMode = .stationary
    private var candidateCount = 0
    private var stillSince: Date?
    private var lastPlaceLookup: CLLocation?
    private var lastTreasureRefresh: CLLocation?
    private var defaults: UserDefaults { .standard }
    /// Keeps "While Using" location alive after you leave the app (shows the blue pill).
    private var session: AnyObject?

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .other
        manager.pausesLocationUpdatesAutomatically = false
        authorization = manager.authorizationStatus
    }

    var hasAlways: Bool { authorization == .authorizedAlways }
    var hasAny: Bool { authorization == .authorizedAlways || authorization == .authorizedWhenInUse }

    func requestPermission() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        default: break
        }
    }

    func start() {
        guard hasAny else { return }
        applySettings()
        manager.startUpdatingLocation()
        if CLLocationManager.significantLocationChangeMonitoringAvailable() {
            manager.startMonitoringSignificantLocationChanges()
        }
    }

    /// Accuracy and background use follow the battery setting and how you are moving.
    func applySettings() {
        let battery = BatteryMode(rawValue: defaults.string(forKey: SettingKey.battery) ?? "") ?? .smart
        // With "Always" it runs quietly. With "While Using" it keeps going after you leave the app too,
        // as long as tracking started while the app was open (iOS shows a blue location pill).
        let background = defaults.bool(forKey: SettingKey.background) && hasAny
        manager.allowsBackgroundLocationUpdates = background
        manager.showsBackgroundLocationIndicator = background && !hasAlways
        if background && !hasAlways {
            if session == nil, UIApplication.shared.applicationState != .background {
                session = CLBackgroundActivitySession()
            }
        } else if let s = session as? CLBackgroundActivitySession {
            s.invalidate()
            session = nil
        }
        switch (battery, mode) {
        case (.precise, _):
            manager.desiredAccuracy = kCLLocationAccuracyBest
            manager.distanceFilter = 5
        case (.saver, _):
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.distanceFilter = 100
        case (.smart, .flying):
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
            manager.distanceFilter = 1000
        case (.smart, .driving):
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.distanceFilter = 40
        case (.smart, _):
            manager.desiredAccuracy = kCLLocationAccuracyBest
            manager.distanceFilter = 10
        }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if hasAny { start() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for loc in locations { handle(loc) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    // MARK: Handling a new position

    private func handle(_ loc: CLLocation) {
        guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy < 1500,
              abs(loc.timestamp.timeIntervalSinceNow) < 600 || last == nil else { return }
        let prev = last
        location = loc

        // Speed: the GPS's own reading, or worked out from the last point.
        var speed = loc.speed
        var moved = 0.0
        if let p = prev {
            moved = loc.distance(from: p)
            let dt = loc.timestamp.timeIntervalSince(p.timestamp)
            if speed < 0, dt > 0 { speed = moved / dt }
            if dt > 1200 { TripStore.shared.finish(at: p.coordinate) }
        }
        updateMode(speed: max(0, speed), altitude: loc.altitude, verticalOK: loc.verticalAccuracy >= 0)

        var effective = mode
        if effective == .flying && !defaults.bool(forKey: SettingKey.flying) { effective = .stationary }
        // Rough fixes clear bigger, coarser cells instead of pretending to be precise.
        if (effective == .walking || effective == .stationary) && loc.horizontalAccuracy > 65 { effective = .driving }
        if effective == .driving && loc.horizontalAccuracy > 400 { last = loc; return }

        let day = Geo.dayNumber(loc.timestamp)
        var result: RevealResult
        let maxGap: Double = effective == .flying ? 300_000 : (effective == .driving ? 5000 : 500)
        if let p = prev, moved > 5, moved < maxGap, effective != .stationary {
            result = FogStore.shared.revealPath(from: p.coordinate, to: loc.coordinate,
                                                mode: effective, day: day)
        } else {
            result = FogStore.shared.reveal(at: loc.coordinate,
                                            mode: effective == .flying ? .flying : (effective == .driving ? .driving : .walking),
                                            day: day)
        }
        if !result.isEmpty {
            lastReveal = Date()
            GameStore.shared.record(result, at: loc.timestamp)
            PlaceBook.shared.enqueue(result.newBuckets)
        }
        if prev != nil, mode != .stationary, moved < 300_000 {
            GameStore.shared.addDistance(moved, mode: mode)
        }

        trips(loc, moved: moved, newKm2: result.newKm2)

        WeatherWatch.shared.refresh(at: loc)
        if lastPlaceLookup == nil || lastPlaceLookup!.distance(from: loc) > 2000 {
            lastPlaceLookup = loc
            PlaceBook.shared.updateCurrent(loc.coordinate)
        }
        if UIApplication.shared.applicationState == .active || mode == .walking {
            if lastTreasureRefresh == nil || lastTreasureRefresh!.distance(from: loc) > 250 {
                lastTreasureRefresh = loc
                TreasureHunter.shared.refresh(around: loc.coordinate)
            }
            TreasureHunter.shared.collect(at: loc.coordinate, mode: mode)
            if let city = PlaceBook.shared.current?.city { CollectionBook.shared.prepare(city: city, at: loc.coordinate) }
            CollectionBook.shared.check(at: loc.coordinate, mode: mode)
        }
        last = loc
    }

    /// Changes mode only after a few readings agree, so one GPS jump doesn't count as a flight.
    private func updateMode(speed: Double, altitude: Double, verticalOK: Bool) {
        let guess: TravelMode
        if speed > 75 || (verticalOK && altitude > 3000 && speed > 40) {
            guess = .flying
        } else if speed > 3.2 {
            guess = .driving
        } else if speed > 0.4 {
            guess = .walking
        } else {
            guess = .stationary
        }
        if guess == candidate { candidateCount += 1 } else { candidate = guess; candidateCount = 1 }
        let needed = guess == .flying ? 3 : (guess == .stationary ? 4 : 2)
        if candidateCount >= needed && guess != mode {
            mode = guess
            applySettings()
        }
    }

    // A trip ends after 5 minutes without real movement (40 m or more). iOS stops sending
    // locations when you stand still, so a timer checks too, not just new location updates.
    private var anchor: CLLocation?
    private var tripTimer: Timer?

    func checkTripTimeout() {
        guard let a = anchor, TripStore.shared.active != nil, Date().timeIntervalSince(a.timestamp) > 300 else { return }
        TripStore.shared.finish(at: a.coordinate)
        LiveTrip.shared.end()
    }

    private func startTripTimer() {
        guard tripTimer == nil else { return }
        tripTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.checkTripTimeout() }
    }

    private func trips(_ loc: CLLocation, moved: Double, newKm2: Double) {
        let store = TripStore.shared
        startTripTimer()
        // A long gap since you last moved: close the old trip before anything new starts.
        if let a = anchor, loc.timestamp.timeIntervalSince(a.timestamp) > 300, a.distance(from: loc) >= 40 {
            store.finish(at: a.coordinate)
        }
        let reallyMoved = anchor.map { $0.distance(from: loc) >= 40 } ?? true
        if reallyMoved && mode != .stationary {
            anchor = loc
            stillSince = nil
            if store.active == nil { store.begin(at: loc.coordinate, time: loc.timestamp) }
        } else if anchor == nil {
            anchor = loc
        }
        checkTripTimeout()
        if store.active != nil {
            store.add(loc.coordinate, meters: mode == .stationary ? 0 : moved,
                      mode: mode == .stationary ? .walking : mode, newKm2: newKm2, time: loc.timestamp)
        }
    }

    /// For the Settings button: remember where home is.
    func setHomeHere() -> Bool {
        guard let c = location?.coordinate else { return false }
        defaults.set(c.latitude, forKey: SettingKey.homeLat)
        defaults.set(c.longitude, forKey: SettingKey.homeLon)
        return true
    }
}
