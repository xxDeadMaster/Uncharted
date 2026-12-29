import Foundation
import CoreLocation
import Combine

/// Follows the real sun where you are: after sunset the map turns to night, and moonstones come out.
final class DayNight: ObservableObject {
    static let shared = DayNight()

    @Published private(set) var isNight = false
    private var timer: Timer?
    private var last: CLLocationCoordinate2D?

    private init() {
        DispatchQueue.main.async { self.update() }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.update() }
    }

    var enabled: Bool { UserDefaults.standard.object(forKey: SettingKey.nightMap) as? Bool ?? true }

    func update(at c: CLLocationCoordinate2D? = nil) {
        if let c { last = c }
        let night: Bool
        if !enabled {
            night = false
        } else if let p = last ?? Tracker.shared.location?.coordinate {
            night = Sun.altitude(at: Date(), latitude: p.latitude, longitude: p.longitude) < -0.833
        } else {
            let h = Calendar.current.component(.hour, from: Date())
            night = h < 6 || h >= 19
        }
        guard night != isNight else { return }
        DispatchQueue.main.async {
            self.isNight = night
            if let p = self.last ?? Tracker.shared.location?.coordinate {
                TreasureHunter.shared.refresh(around: p, force: true)
            }
        }
    }
}

/// The sun's height above the horizon, in degrees (NOAA's simplified formula, good to a fraction of a degree).
enum Sun {
    static func altitude(at date: Date, latitude: Double, longitude: Double) -> Double {
        let rad = Double.pi / 180
        let jd = date.timeIntervalSince1970 / 86400 + 2440587.5
        let n = jd - 2451545.0
        let meanLong = (280.460 + 0.9856474 * n).truncatingRemainder(dividingBy: 360)
        let meanAnom = (357.528 + 0.9856003 * n).truncatingRemainder(dividingBy: 360) * rad
        let eclLong = (meanLong + 1.915 * sin(meanAnom) + 0.020 * sin(2 * meanAnom)) * rad
        let obliq = (23.439 - 0.0000004 * n) * rad
        let ra = atan2(cos(obliq) * sin(eclLong), cos(eclLong))
        let dec = asin(sin(obliq) * sin(eclLong))
        let gmst = (18.697374558 + 24.06570982441908 * n).truncatingRemainder(dividingBy: 24)
        let lst = (gmst * 15 + longitude) * rad
        let ha = lst - ra
        let lat = latitude * rad
        let alt = asin(sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(ha))
        return alt / rad
    }
}
