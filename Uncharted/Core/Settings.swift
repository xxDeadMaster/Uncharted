import SwiftUI

enum SettingKey {
    static let fogStyle = "fogStyle"
    static let background = "backgroundTracking"
    static let flying = "revealFlying"
    static let battery = "batteryMode"
    static let hideHome = "hideHome"
    static let homeLat = "homeLat"
    static let homeLon = "homeLon"
    static let onboarded = "onboarded"
    static let units = "units"
    static let expiryReminder = "expiryReminder"
    static let dailyGoal = "dailyGoalKm2"
    static let weeklyRecap = "weeklyRecap"
    static let liveActivity = "liveActivity"
    static let mapType = "mapType"
    static let showZones = "showZones"
    static let weatherEvents = "weatherEvents"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            fogStyle: FogStyle.clouds.rawValue,
            background: true,
            flying: true,
            battery: BatteryMode.smart.rawValue,
            hideHome: false,
            onboarded: false,
            expiryReminder: true,
            dailyGoal: DailyGoal.regular.km2,
            weeklyRecap: true,
            liveActivity: true,
            mapType: MapType.standard.rawValue,
            weatherEvents: true,
            units: Locale.current.measurementSystem == .metric ? "metric" : "imperial"
        ])
    }
}

/// Map designs. The first three are the free starters; the rest are sold in the Shop.
enum FogStyle: String, CaseIterable, Identifiable {
    case clouds, treasure, scanner, snow, ink, ocean, ember, aurora, neon, gilded, haunted, blossom, desert, jungle, blueprint, starfield
    var id: String { rawValue }
    var label: String {
        switch self {
        case .clouds: return "Smoke"
        case .treasure: return "Parchment"
        case .scanner: return "Grid"
        case .snow: return "Snowfall"
        case .ink: return "Ink wash"
        case .ocean: return "Deep ocean"
        case .ember: return "Volcanic"
        case .aurora: return "Aurora"
        case .neon: return "Neon city"
        case .gilded: return "Gold leaf"
        case .haunted: return "Haunted"
        case .blossom: return "Blossom"
        case .desert: return "Desert dunes"
        case .jungle: return "Jungle canopy"
        case .blueprint: return "Blueprint"
        case .starfield: return "Starfield"
        }
    }
    static let starters: [FogStyle] = [.clouds, .treasure, .scanner]
    /// Light map tiles under pale fog, dark tiles under dark fog.
    var lightMap: Bool { self == .treasure || self == .ink || self == .blossom || self == .desert }
    /// Two colors for previews.
    var swatch: [Color] {
        switch self {
        case .clouds: return [Color(white: 0.34), Color(white: 0.08)]
        case .treasure: return [Color(red: 0.93, green: 0.88, blue: 0.78), Color(red: 0.62, green: 0.48, blue: 0.30)]
        case .scanner: return [Color(red: 0.08, green: 0.085, blue: 0.10), Color(red: 0.02, green: 0.025, blue: 0.03)]
        case .snow: return [Color(red: 0.66, green: 0.72, blue: 0.82), Color(red: 0.36, green: 0.42, blue: 0.53)]
        case .ink: return [Color(red: 0.93, green: 0.92, blue: 0.89), Color(red: 0.35, green: 0.35, blue: 0.37)]
        case .ocean: return [Color(red: 0.10, green: 0.30, blue: 0.48), Color(red: 0.02, green: 0.06, blue: 0.14)]
        case .ember: return [Color(red: 0.55, green: 0.14, blue: 0.05), Color(red: 0.05, green: 0.03, blue: 0.03)]
        case .aurora: return [Color(red: 0.20, green: 0.80, blue: 0.68), Color(red: 0.30, green: 0.12, blue: 0.50)]
        case .neon: return [Color(red: 0.95, green: 0.20, blue: 0.70), Color(red: 0.04, green: 0.03, blue: 0.08)]
        case .gilded: return [Color(red: 0.98, green: 0.86, blue: 0.55), Color(red: 0.55, green: 0.38, blue: 0.12)]
        case .haunted: return [Color(red: 0.32, green: 0.14, blue: 0.42), Color(red: 0.06, green: 0.03, blue: 0.09)]
        case .blossom: return [Color(red: 1.0, green: 0.90, blue: 0.94), Color(red: 0.95, green: 0.62, blue: 0.74)]
        case .desert: return [Color(red: 0.96, green: 0.84, blue: 0.62), Color(red: 0.78, green: 0.56, blue: 0.33)]
        case .jungle: return [Color(red: 0.22, green: 0.52, blue: 0.30), Color(red: 0.04, green: 0.14, blue: 0.08)]
        case .blueprint: return [Color(red: 0.16, green: 0.38, blue: 0.70), Color(red: 0.06, green: 0.20, blue: 0.45)]
        case .starfield: return [Color(red: 0.16, green: 0.12, blue: 0.34), Color(red: 0.01, green: 0.02, blue: 0.07)]
        }
    }
}

extension TravelMode {
    /// Each way of travelling has its own color: trail, goal ring and trips.
    var color: Color {
        switch self {
        case .walking: return Theme.teal
        case .driving: return Color(red: 0.43, green: 0.66, blue: 1.0)       // #6EA8FF
        case .flying: return Color(red: 0.75, green: 0.52, blue: 0.99)       // #C084FC
        case .stationary: return Theme.accent
        }
    }
}

/// The map under the fog, like Apple Maps' map picker.
enum MapType: String, CaseIterable, Identifiable {
    case standard, satellite, hybrid
    var id: String { rawValue }
    var label: String {
        switch self {
        case .standard: return "Standard"
        case .satellite: return "Satellite"
        case .hybrid: return "Hybrid"
        }
    }
    var symbol: String {
        switch self {
        case .standard: return "map"
        case .satellite: return "globe.americas.fill"
        case .hybrid: return "square.2.layers.3d"
        }
    }
}

/// How much new ground counts as a good day.
enum DailyGoal: String, CaseIterable, Identifiable {
    case light, regular, big
    var id: String { rawValue }
    var km2: Double {
        switch self {
        case .light: return 0.05
        case .regular: return 0.13
        case .big: return 0.65
        }
    }
    var label: String {
        switch self {
        case .light: return "Easy"
        case .regular: return "Regular"
        case .big: return "Big"
        }
    }
    static var currentKm2: Double {
        let v = UserDefaults.standard.double(forKey: SettingKey.dailyGoal)
        return v > 0 ? v : DailyGoal.regular.km2
    }
}

enum BatteryMode: String, CaseIterable, Identifiable {
    case precise, smart, saver
    var id: String { rawValue }
    var label: String {
        switch self {
        case .precise: return "Precise"
        case .smart: return "Smart"
        case .saver: return "Saver"
        }
    }
    var detail: String {
        switch self {
        case .precise: return "Sharpest trails, uses the most battery"
        case .smart: return "Detailed when walking, lighter when driving or flying"
        case .saver: return "Big moves only, very light on battery"
        }
    }
}

/// Obsidian: near-black, smoked glass, thin numerals, one gold accent.
enum Theme {
    static let ground = Color(red: 0.027, green: 0.031, blue: 0.039)      // #07080A
    static let surface = Color(red: 0.071, green: 0.078, blue: 0.094)     // #121418
    static let raised = Color(red: 0.105, green: 0.114, blue: 0.133)      // #1B1D22
    static let hairline = Color.white.opacity(0.09)
    static let track = Color.white.opacity(0.08)
    static let text = Color(red: 0.949, green: 0.941, blue: 0.925)        // #F2F0EC
    static let dim = Color(red: 0.580, green: 0.569, blue: 0.553)         // #94918D
    /// Aurora: violet for actions, teal as its partner. Gold only for Shards and rare things.
    static let accent = Color(red: 0.545, green: 0.486, blue: 0.965)      // #8B7CF6
    static let accentDeep = Color(red: 0.24, green: 0.20, blue: 0.52)
    static let teal = Color(red: 0.31, green: 0.85, blue: 0.77)           // #4FD8C4
    static let streak = Color(red: 1.0, green: 0.49, blue: 0.70)          // #FF7EB3
    static let gold = Color(red: 0.949, green: 0.769, blue: 0.427)        // #F2C46D (Shards, treasure)
    static let goldDeep = Color(red: 0.42, green: 0.33, blue: 0.17)
    static let ink = Color(red: 0.05, green: 0.04, blue: 0.10)            // text on accent
    static let danger = Color(red: 0.93, green: 0.45, blue: 0.40)

    /// Big thin numbers.
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .light).monospacedDigit() }
    /// Headings.
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .regular) }
    /// Small spaced-out capitals.
    static let caps = Font.system(size: 11, weight: .medium)
}

/// Miles or kilometers, following the phone's region (changeable in Settings).
enum Units {
    static var metric: Bool { UserDefaults.standard.string(forKey: SettingKey.units) == "metric" }

    static func distance(_ meters: Double) -> String {
        if metric {
            return meters < 1000 ? "\(Int(meters.rounded())) m" : String(format: "%.1f km", meters / 1000)
        }
        let miles = meters / 1609.344
        return miles < 0.1 ? "\(Int((meters * 3.28084).rounded())) ft" : String(format: "%.1f mi", miles)
    }

    static func longDistance(_ meters: Double) -> String {
        let v = metric ? meters / 1000 : meters / 1609.344
        return "\(v.formatted(.number.precision(.fractionLength(0)))) \(metric ? "km" : "mi")"
    }

    static func area(_ km2: Double) -> String {
        let v = metric ? km2 : km2 / Geo.km2PerMi2
        let unit = metric ? "km²" : "mi²"
        if v < 10 { return String(format: "%.2f %@", v, unit) }
        if v < 1000 { return String(format: "%.1f %@", v, unit) }
        return "\(Int(v.rounded()).formatted()) \(unit)"
    }

    static func percent(_ p: Double) -> String {
        if p >= 10 { return String(format: "%.1f%%", p) }
        if p >= 0.1 { return String(format: "%.2f%%", p) }
        if p >= 0.001 { return String(format: "%.3f%%", p) }
        if p > 0 { return String(format: "%.4f%%", p) }
        return "0%"
    }
}
