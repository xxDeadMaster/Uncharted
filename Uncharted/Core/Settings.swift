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

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            fogStyle: FogStyle.clouds.rawValue,
            background: true,
            flying: true,
            battery: BatteryMode.smart.rawValue,
            hideHome: false,
            onboarded: false,
            units: Locale.current.measurementSystem == .metric ? "metric" : "imperial"
        ])
    }
}

enum FogStyle: String, CaseIterable, Identifiable {
    case clouds, treasure, scanner
    var id: String { rawValue }
    var label: String {
        switch self {
        case .clouds: return "Clouds"
        case .treasure: return "Treasure map"
        case .scanner: return "Scanner"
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

enum Theme {
    static let ground = Color(red: 0.055, green: 0.090, blue: 0.149)   // #0E1726
    static let card = Color(red: 0.102, green: 0.149, blue: 0.227)     // #1A263A
    static let track = Color(red: 0.169, green: 0.227, blue: 0.322)    // #2B3A52
    static let teal = Color(red: 0.239, green: 0.839, blue: 0.769)     // #3DD6C4
    static let gold = Color(red: 1.0, green: 0.761, blue: 0.294)       // #FFC24B
    static let text = Color(red: 0.957, green: 0.965, blue: 0.980)
    static let dim = Color(red: 0.604, green: 0.655, blue: 0.733)      // #9AA7BB
    static let overlay = Color(red: 0.055, green: 0.090, blue: 0.149).opacity(0.9)
    static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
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
