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

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            fogStyle: FogStyle.clouds.rawValue,
            background: true,
            flying: true,
            battery: BatteryMode.smart.rawValue,
            hideHome: false,
            onboarded: false,
            expiryReminder: true,
            units: Locale.current.measurementSystem == .metric ? "metric" : "imperial"
        ])
    }
}

enum FogStyle: String, CaseIterable, Identifiable {
    case clouds, treasure, scanner
    var id: String { rawValue }
    var label: String {
        switch self {
        case .clouds: return "Smoke"
        case .treasure: return "Parchment"
        case .scanner: return "Grid"
        }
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
    static let gold = Color(red: 0.910, green: 0.761, blue: 0.478)        // #E8C27A
    static let goldDeep = Color(red: 0.42, green: 0.33, blue: 0.17)
    static let ink = Color(red: 0.06, green: 0.05, blue: 0.03)            // text on gold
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
