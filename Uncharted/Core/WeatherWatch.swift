import SwiftUI
import CoreLocation

/// Real weather where you are (from Open-Meteo, free, no account). Rain, snow, fog or storms turn on a 2× Shards event.
final class WeatherWatch: ObservableObject {
    static let shared = WeatherWatch()

    enum Condition: String {
        case rain, snow, fog, storm
        var name: String {
            switch self {
            case .rain: return "Rain"
            case .snow: return "Snow"
            case .fog: return "Fog"
            case .storm: return "Storm"
            }
        }
        var symbol: String {
            switch self {
            case .rain: return "cloud.rain"
            case .snow: return "cloud.snow"
            case .fog: return "cloud.fog"
            case .storm: return "cloud.bolt.rain"
            }
        }
        var tint: Color {
            switch self {
            case .rain: return Color(red: 0.61, green: 0.76, blue: 1.0)
            case .snow: return Color(red: 0.85, green: 0.92, blue: 1.0)
            case .fog: return Color(red: 0.75, green: 0.78, blue: 0.84)
            case .storm: return Color(red: 0.80, green: 0.70, blue: 1.0)
            }
        }

        /// WMO weather codes, as Open-Meteo reports them.
        static func from(code: Int) -> Condition? {
            switch code {
            case 45, 48: return .fog
            case 51...57, 61...67, 80...82: return .rain
            case 71...77, 85, 86: return .snow
            case 95...99: return .storm
            default: return nil
            }
        }
    }

    @Published private(set) var condition: Condition?
    private var lastFetch = Date.distantPast
    private var lastPlace: CLLocation?

    private var enabled: Bool { UserDefaults.standard.bool(forKey: SettingKey.weatherEvents) }

    /// The 2× Shards bonus is on while the weather is.
    var bonusActive: Bool { enabled && condition != nil }

    /// Checks the weather every 30 minutes, or sooner if you've moved far.
    func refresh(at loc: CLLocation) {
        guard enabled else { if condition != nil { condition = nil }; return }
        let moved = lastPlace.map { $0.distance(from: loc) > 15_000 } ?? true
        guard moved || Date().timeIntervalSince(lastFetch) > 1800 else { return }
        lastFetch = Date()
        lastPlace = loc
        // Rounded to about 1 km, so your exact spot isn't sent.
        let lat = (loc.coordinate.latitude * 100).rounded() / 100
        let lon = (loc.coordinate.longitude * 100).rounded() / 100
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=weather_code") else { return }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let current = json["current"] as? [String: Any],
                  let code = current["weather_code"] as? Int else { return }
            let c = Condition.from(code: code)
            DispatchQueue.main.async {
                let started = c != nil && self.condition == nil
                self.condition = c
                if started, let c {
                    GameStore.shared.celebrate(GameStore.Celebration(title: "\(c.name) event!",
                                                                     detail: "2× Shards while it lasts. Go explore.",
                                                                     symbol: c.symbol))
                }
            }
        }.resume()
    }
}
