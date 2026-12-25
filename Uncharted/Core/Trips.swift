import Foundation
import CoreLocation

/// One journey, made automatically from your movement.
struct Trip: Codable, Identifiable {
    var id = UUID()
    var start: Date
    var end: Date
    var meters: [String: Double] = [:]        // TravelMode raw value → distance
    var newKm2 = 0.0
    var points: [[Double]] = []               // [lat, lon], thinned out
    var startPlace: String?
    var endPlace: String?

    var mainMode: TravelMode {
        let best = meters.max { $0.value < $1.value }?.key
        return best.flatMap(TravelMode.init(rawValue:)) ?? .walking
    }

    var totalMeters: Double { meters.values.reduce(0, +) }

    var coordinates: [CLLocationCoordinate2D] {
        points.compactMap { $0.count == 2 ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil }
    }

    var title: String {
        switch mainMode {
        case .flying:
            if let a = startPlace, let b = endPlace, a != b { return "Flight \(a) → \(b)" }
            return "Flight"
        case .driving:
            if let b = endPlace, b != startPlace { return "Drive to \(b)" }
            return "Drive"
        default:
            if let a = endPlace ?? startPlace { return "Walk · \(a)" }
            return "Walk"
        }
    }
}

/// Saves trips and works out where each one started and ended.
final class TripStore: ObservableObject {
    static let shared = TripStore()

    @Published private(set) var trips: [Trip] = []
    @Published private(set) var active: Trip?

    private var lastPoint: CLLocationCoordinate2D?
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("trips.json")
    }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode([Trip].self, from: d) {
            trips = saved
        }
    }

    func begin(at c: CLLocationCoordinate2D, time: Date) {
        guard active == nil else { return }
        active = Trip(start: time, end: time, points: [[c.latitude, c.longitude]])
        lastPoint = c
        name(c) { name in self.active?.startPlace = name }
    }

    func add(_ c: CLLocationCoordinate2D, meters: Double, mode: TravelMode, newKm2: Double, time: Date) {
        guard active != nil else { return }
        active?.end = time
        active?.meters[mode.rawValue, default: 0] += meters
        active?.newKm2 += newKm2
        let spacing: Double = mode == .flying ? 4000 : (mode == .driving ? 300 : 40)
        if lastPoint == nil || lastPoint!.distance(to: c) >= spacing {
            active?.points.append([c.latitude, c.longitude])
            lastPoint = c
        }
        LiveTrip.shared.sync()
    }

    func finish(at c: CLLocationCoordinate2D?) {
        guard var t = active else { return }
        active = nil
        lastPoint = nil
        LiveTrip.shared.end()
        if let c { t.points.append([c.latitude, c.longitude]) }
        // Ignore tiny wanders around the house.
        guard t.totalMeters > 300 else { return }
        trips.insert(t, at: 0)
        GameStore.shared.tripFinished()
        save()
        if let last = t.coordinates.last {
            let id = t.id
            name(last) { name in
                guard let i = self.trips.firstIndex(where: { $0.id == id }) else { return }
                self.trips[i].endPlace = name
                self.save()
            }
        }
    }

    func delete(_ t: Trip) {
        trips.removeAll { $0.id == t.id }
        save()
    }

    func reset() {
        trips = []
        active = nil
        save()
    }

    private func name(_ c: CLLocationCoordinate2D, done: @escaping (String?) -> Void) {
        CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude)) { marks, _ in
            DispatchQueue.main.async {
                let m = marks?.first
                done(m?.subLocality ?? m?.locality ?? m?.name)
            }
        }
    }

    func save() {
        if let d = try? JSONEncoder().encode(trips) { try? d.write(to: fileURL, options: .atomic) }
    }
}
