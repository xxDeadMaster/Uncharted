import SwiftUI

/// Seasonal events: during each one, everyone's fog turns into the event's design. It can't be changed until the event ends,
/// then your own map design comes back.
struct SeasonEvent: Identifiable {
    let id: String
    let name: String
    let style: FogStyle
    let symbol: String
    let start: (month: Int, day: Int)
    let end: (month: Int, day: Int)
    let blurb: String

    static let all: [SeasonEvent] = [
        SeasonEvent(id: "blossom", name: "Blossom", style: .blossom, symbol: "camera.macro",
                    start: (4, 1), end: (4, 30), blurb: "Spring petals cover the map."),
        SeasonEvent(id: "fireworks", name: "Fireworks", style: .neon, symbol: "sparkles",
                    start: (7, 1), end: (7, 7), blurb: "Neon nights for the Fourth of July week."),
        SeasonEvent(id: "haunted", name: "Haunted", style: .haunted, symbol: "moon.haze.fill",
                    start: (10, 1), end: (10, 31), blurb: "A purple, pumpkin-lit fog for October."),
        SeasonEvent(id: "snowfall", name: "Snowfall", style: .snow, symbol: "snowflake",
                    start: (12, 1), end: (12, 31), blurb: "Fresh snow over everything in December.")
    ]

    /// The event running today, if any.
    static var current: SeasonEvent? { active(on: Date()) }

    static func active(on date: Date) -> SeasonEvent? {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        guard let m = c.month, let d = c.day else { return nil }
        let today = m * 100 + d
        return all.first { today >= $0.start.month * 100 + $0.start.day && today <= $0.end.month * 100 + $0.end.day }
    }

    /// "Dec 31"
    var endText: String {
        var c = DateComponents()
        c.month = end.month
        c.day = end.day
        c.year = Calendar.current.component(.year, from: Date())
        return Calendar.current.date(from: c)?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }

    /// The next event coming up (for the Settings note).
    static var next: SeasonEvent? {
        let c = Calendar.current.dateComponents([.month, .day], from: Date())
        let today = (c.month ?? 1) * 100 + (c.day ?? 1)
        return all.first { $0.start.month * 100 + $0.start.day > today } ?? all.first
    }
}

extension FogStyle {
    /// The design actually shown: the seasonal event's while one runs, otherwise yours.
    static func shown(_ raw: String) -> FogStyle {
        SeasonEvent.current?.style ?? FogStyle(rawValue: raw) ?? .clouds
    }
}
