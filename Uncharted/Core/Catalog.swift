import Foundation

/// What the Shop sells. Prices are in Shards; bigger items also need a level.
enum ItemKind: String, CaseIterable, Codable, Identifiable {
    case marker, map, trail, effect, companion, frame, title, icon, boost
    var id: String { rawValue }
    var label: String {
        switch self {
        case .marker: return "Markers"
        case .map: return "Maps"
        case .trail: return "Trails"
        case .effect: return "Effects"
        case .companion: return "Pets"
        case .frame: return "Frames"
        case .title: return "Titles"
        case .icon: return "Icons"
        case .boost: return "Boosts"
        }
    }
    var single: String {
        switch self {
        case .marker: return "Marker"
        case .map: return "Map"
        case .trail: return "Trail"
        case .effect: return "Effect"
        case .companion: return "Pet"
        case .frame: return "Frame"
        case .title: return "Title"
        case .icon: return "App icon"
        case .boost: return "Boost"
        }
    }
}

struct ShopItem: Identifiable, Hashable {
    let id: String
    let kind: ItemKind
    let name: String
    let detail: String
    let price: Int
    let level: Int
    let symbol: String
    /// One of the three you can pick on first launch.
    var starter = false
    /// Everyone owns it from the start.
    var free = false
    /// Markers that turn to face the way you're going, and the angle the symbol points at rest.
    var rotates = false
    var baseAngle: Double = 0

    /// The part after the dot: "map.aurora" → "aurora".
    var value: String { String(id.split(separator: ".").last ?? "") }

    static func == (a: ShopItem, b: ShopItem) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

enum Catalog {
    static let all: [ShopItem] = markers + maps + trails + effects + companions + frames + titles + icons + boosts

    static func item(_ id: String?) -> ShopItem? {
        guard let id else { return nil }
        return byID[id]
    }
    private static let byID: [String: ShopItem] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func items(_ kind: ItemKind) -> [ShopItem] { all.filter { $0.kind == kind } }

    static let starterMarkers = markers.filter(\.starter)
    static let starterMaps = maps.filter(\.starter)

    static let markers: [ShopItem] = [
        ShopItem(id: "marker.arrow", kind: .marker, name: "Gold arrow", detail: "Points the way you're heading.", price: 0, level: 1,
                 symbol: "location.north.fill", starter: true, rotates: true),
        ShopItem(id: "marker.compass", kind: .marker, name: "Compass", detail: "A brass compass, always ready.", price: 0, level: 1,
                 symbol: "safari", starter: true),
        ShopItem(id: "marker.plane", kind: .marker, name: "Paper plane", detail: "Glides along wherever you go.", price: 0, level: 1,
                 symbol: "paperplane.fill", starter: true, rotates: true, baseAngle: 45),
        ShopItem(id: "marker.hare", kind: .marker, name: "Hare", detail: "Quick on its feet.", price: 1500, level: 1, symbol: "hare.fill"),
        ShopItem(id: "marker.cat", kind: .marker, name: "Cat", detail: "Curious about every corner.", price: 1800, level: 2, symbol: "cat.fill"),
        ShopItem(id: "marker.bird", kind: .marker, name: "Bird", detail: "Sees the map from above.", price: 2250, level: 3, symbol: "bird.fill"),
        ShopItem(id: "marker.balloon", kind: .marker, name: "Balloon", detail: "Drifts over the fog.", price: 2700, level: 4, symbol: "balloon.fill"),
        ShopItem(id: "marker.sailboat", kind: .marker, name: "Sailboat", detail: "For the open sea of fog.", price: 3600, level: 5, symbol: "sailboat.fill"),
        ShopItem(id: "marker.jet", kind: .marker, name: "Jet", detail: "Turns to face where you're going.", price: 4500, level: 6,
                 symbol: "airplane", rotates: true),
        ShopItem(id: "marker.comet", kind: .marker, name: "Comet", detail: "Burns a path through the dark.", price: 5400, level: 8, symbol: "flame.fill"),
        ShopItem(id: "marker.bolt", kind: .marker, name: "Lightning", detail: "Fast. Very fast.", price: 6600, level: 10, symbol: "bolt.fill"),
        ShopItem(id: "marker.crown", kind: .marker, name: "Crown", detail: "For rulers of the map.", price: 10500, level: 12, symbol: "crown.fill"),
        ShopItem(id: "marker.fox", kind: .marker, name: "Fox", detail: "Quick and clever.", price: 2400, level: 4, symbol: "pawprint.fill"),
        ShopItem(id: "marker.owl", kind: .marker, name: "Owl", detail: "For the night explorers.", price: 3600, level: 6, symbol: "moon.fill"),
        ShopItem(id: "marker.lantern", kind: .marker, name: "Lantern", detail: "Lights the way through the fog.", price: 5400, level: 9, symbol: "lightbulb.fill"),
        ShopItem(id: "marker.whale", kind: .marker, name: "Whale", detail: "Swims through the sea of fog.", price: 7800, level: 11, symbol: "fish.fill")
    ]

    static let maps: [ShopItem] = [
        ShopItem(id: "map.clouds", kind: .map, name: "Smoke", detail: "Soft charcoal fog that drifts apart.", price: 0, level: 1, symbol: "cloud.fill", starter: true),
        ShopItem(id: "map.treasure", kind: .map, name: "Parchment", detail: "An old map that burns away.", price: 0, level: 1, symbol: "scroll.fill", starter: true),
        ShopItem(id: "map.scanner", kind: .map, name: "Grid", detail: "A dark scanner grid with a gold edge.", price: 0, level: 1, symbol: "square.grid.3x3", starter: true),
        ShopItem(id: "map.snow", kind: .map, name: "Snowfall", detail: "A fresh blanket of snow you walk through.", price: 4500, level: 3, symbol: "snowflake"),
        ShopItem(id: "map.ink", kind: .map, name: "Ink wash", detail: "Brushed grey ink on rice paper.", price: 5400, level: 4, symbol: "paintbrush.fill"),
        ShopItem(id: "map.ocean", kind: .map, name: "Deep ocean", detail: "The world surfaces from deep blue.", price: 6000, level: 5, symbol: "water.waves"),
        ShopItem(id: "map.ember", kind: .map, name: "Volcanic", detail: "Black rock with glowing edges.", price: 6600, level: 6, symbol: "flame"),
        ShopItem(id: "map.aurora", kind: .map, name: "Aurora", detail: "Northern lights over the unknown.", price: 7500, level: 8, symbol: "sparkles"),
        ShopItem(id: "map.neon", kind: .map, name: "Neon city", detail: "A night grid with electric edges.", price: 8400, level: 10, symbol: "building.2.fill"),
        ShopItem(id: "map.gilded", kind: .map, name: "Gold leaf", detail: "The rarest map: hammered gold.", price: 12000, level: 13, symbol: "seal.fill"),
        ShopItem(id: "map.desert", kind: .map, name: "Desert dunes", detail: "Warm sand that blows away as you go.", price: 6000, level: 5, symbol: "sun.max.fill"),
        ShopItem(id: "map.jungle", kind: .map, name: "Jungle canopy", detail: "Deep green leaves to cut through.", price: 7500, level: 7, symbol: "leaf.fill"),
        ShopItem(id: "map.blueprint", kind: .map, name: "Blueprint", detail: "An architect's plan of the unknown.", price: 9000, level: 9, symbol: "ruler.fill"),
        ShopItem(id: "map.starfield", kind: .map, name: "Starfield", detail: "Night sky full of stars.", price: 13500, level: 12, symbol: "star.fill")
    ]

    static let trails: [ShopItem] = [
        ShopItem(id: "trail.gold", kind: .trail, name: "Travel line", detail: "Teal on foot, blue by car, violet in the air.", price: 0, level: 1, symbol: "line.diagonal", free: true),
        ShopItem(id: "trail.dotted", kind: .trail, name: "Dotted", detail: "Footstep dots.", price: 900, level: 1, symbol: "circle.dotted"),
        ShopItem(id: "trail.comet", kind: .trail, name: "Comet tail", detail: "Fades in from where you started.", price: 2100, level: 3, symbol: "wind"),
        ShopItem(id: "trail.ember", kind: .trail, name: "Ember", detail: "A glowing orange path.", price: 2700, level: 5, symbol: "flame"),
        ShopItem(id: "trail.neon", kind: .trail, name: "Neon", detail: "Electric blue with a glow.", price: 3300, level: 7, symbol: "bolt"),
        ShopItem(id: "trail.aurora", kind: .trail, name: "Aurora", detail: "Teal to violet to pink.", price: 4800, level: 9, symbol: "rainbow"),
        ShopItem(id: "trail.footsteps", kind: .trail, name: "Footsteps", detail: "A line of steps behind you.", price: 1500, level: 2, symbol: "shoeprints.fill"),
        ShopItem(id: "trail.paws", kind: .trail, name: "Paw prints", detail: "Little paws follow your path.", price: 2400, level: 4, symbol: "pawprint"),
        ShopItem(id: "trail.starlight", kind: .trail, name: "Starlight", detail: "A thin, glowing silver line.", price: 3900, level: 7, symbol: "sparkle"),
        ShopItem(id: "trail.rainbow", kind: .trail, name: "Rainbow", detail: "Every color, start to finish.", price: 5400, level: 10, symbol: "rainbow")
    ]

    static let effects: [ShopItem] = [
        ShopItem(id: "effect.pulse", kind: .effect, name: "Sonar", detail: "One thin ring slowly breathes out from you.", price: 0, level: 1, symbol: "dot.radiowaves.left.and.right", free: true),
        ShopItem(id: "effect.ripple", kind: .effect, name: "Footprints", detail: "Little footprints behind you that fade away.", price: 1800, level: 2, symbol: "shoeprints.fill"),
        ShopItem(id: "effect.sparkles", kind: .effect, name: "Stardust", detail: "Four tiny stars that twinkle around you.", price: 2700, level: 4, symbol: "sparkles"),
        ShopItem(id: "effect.embers", kind: .effect, name: "Lantern glow", detail: "A warm glow lights the fog around you.", price: 3600, level: 6, symbol: "flame.fill"),
        ShopItem(id: "effect.compass", kind: .effect, name: "Compass ring", detail: "A ring of compass ticks that turns as you do.", price: 4200, level: 6, symbol: "safari"),
        ShopItem(id: "effect.halo", kind: .effect, name: "Aurora ribbon", detail: "A soft band of northern lights circles you.", price: 5400, level: 9, symbol: "sun.haze.fill")
    ]

    static let companions: [ShopItem] = [
        ShopItem(id: "companion.firefly", kind: .companion, name: "Firefly", detail: "Glows softly as it follows you.", price: 4500, level: 4, symbol: "sparkle"),
        ShopItem(id: "companion.puppy", kind: .companion, name: "Puppy", detail: "Always happy to go for a walk.", price: 6000, level: 6, symbol: "dog.fill"),
        ShopItem(id: "companion.ghost", kind: .companion, name: "Little ghost", detail: "Friendly, and right at home in the fog.", price: 9000, level: 9, symbol: "moon.stars.fill"),
        ShopItem(id: "companion.dragon", kind: .companion, name: "Baby dragon", detail: "The rarest companion of all.", price: 15000, level: 13, symbol: "flame.fill")
    ]

    static let frames: [ShopItem] = [
        ShopItem(id: "frame.none", kind: .frame, name: "Plain", detail: "A simple hairline.", price: 0, level: 1, symbol: "circle", free: true),
        ShopItem(id: "frame.silver", kind: .frame, name: "Silver", detail: "Brushed silver.", price: 1200, level: 1, symbol: "circle.circle"),
        ShopItem(id: "frame.gold", kind: .frame, name: "Gold", detail: "Polished gold.", price: 2700, level: 3, symbol: "circle.circle.fill"),
        ShopItem(id: "frame.ember", kind: .frame, name: "Ember", detail: "Molten orange and red.", price: 4200, level: 6, symbol: "flame.circle"),
        ShopItem(id: "frame.aurora", kind: .frame, name: "Aurora", detail: "Teal, violet and pink.", price: 4200, level: 6, symbol: "sparkle"),
        ShopItem(id: "frame.royal", kind: .frame, name: "Royal", detail: "Gold over deep violet. Level 12 and up.", price: 9000, level: 12, symbol: "crown"),
        ShopItem(id: "frame.frost", kind: .frame, name: "Frost", detail: "Ice blue with a cold shimmer.", price: 2400, level: 3, symbol: "snowflake"),
        ShopItem(id: "frame.laurel", kind: .frame, name: "Laurel", detail: "A wreath of leaves.", price: 3600, level: 5, symbol: "laurel.leading"),
        ShopItem(id: "frame.compass", kind: .frame, name: "Compass rose", detail: "Brass with compass ticks.", price: 5400, level: 8, symbol: "safari"),
        ShopItem(id: "frame.neon", kind: .frame, name: "Neon", detail: "Pink and blue tubes that glow.", price: 9000, level: 11, symbol: "lightbulb")
    ]

    static let titles: [ShopItem] = [
        ShopItem(id: "title.fogbreaker", kind: .title, name: "Fog Breaker", detail: "Shown under your name.", price: 900, level: 1, symbol: "textformat"),
        ShopItem(id: "title.nightowl", kind: .title, name: "Night Owl", detail: "Shown under your name.", price: 1200, level: 2, symbol: "moon.stars"),
        ShopItem(id: "title.roadwarrior", kind: .title, name: "Road Warrior", detail: "Shown under your name.", price: 1800, level: 3, symbol: "car"),
        ShopItem(id: "title.cloudwalker", kind: .title, name: "Cloud Walker", detail: "Shown under your name.", price: 2700, level: 5, symbol: "cloud"),
        ShopItem(id: "title.mapmaker", kind: .title, name: "Mapmaker", detail: "Shown under your name.", price: 3600, level: 7, symbol: "map"),
        ShopItem(id: "title.wayfinder", kind: .title, name: "Wayfinder", detail: "Shown under your name.", price: 4800, level: 9, symbol: "location.north.line"),
        ShopItem(id: "title.edge", kind: .title, name: "Edge of the Map", detail: "Shown under your name.", price: 7500, level: 11, symbol: "globe"),
        ShopItem(id: "title.worldeater", kind: .title, name: "World Eater", detail: "Shown under your name.", price: 15000, level: 13, symbol: "globe.americas.fill"),
        ShopItem(id: "title.trailblazer", kind: .title, name: "Trailblazer", detail: "Shown under your name.", price: 1200, level: 2, symbol: "flag"),
        ShopItem(id: "title.nightwalker", kind: .title, name: "Night Walker", detail: "Shown under your name.", price: 2400, level: 4, symbol: "moon"),
        ShopItem(id: "title.streetcollector", kind: .title, name: "Street Collector", detail: "Shown under your name.", price: 4500, level: 6, symbol: "signpost.right"),
        ShopItem(id: "title.foglord", kind: .title, name: "Fog Lord", detail: "Shown under your name.", price: 7500, level: 9, symbol: "cloud.fog"),
        ShopItem(id: "title.globetrotter", kind: .title, name: "Globetrotter", detail: "Shown under your name.", price: 12000, level: 12, symbol: "airplane")
    ]

    static let icons: [ShopItem] = [
        ShopItem(id: "icon.obsidian", kind: .icon, name: "Torn map", detail: "A strip torn through the fog, with your route and an X.", price: 0, level: 1, symbol: "app", free: true),
        ShopItem(id: "icon.parchment", kind: .icon, name: "Compass rose", detail: "An ink compass with a red north needle.", price: 2400, level: 3, symbol: "app.fill"),
        ShopItem(id: "icon.aurora", kind: .icon, name: "Leather journal", detail: "A worn journal cover with a gold compass.", price: 3600, level: 5, symbol: "app.fill"),
        ShopItem(id: "icon.ember", kind: .icon, name: "Midnight map", detail: "The torn map at night.", price: 3600, level: 5, symbol: "app.fill")
    ]

    static let boosts: [ShopItem] = [
        ShopItem(id: "boost.freeze", kind: .boost, name: "Streak freeze", detail: "Keeps your streak alive through one missed day. Used automatically.", price: 600, level: 1, symbol: "snowflake"),
        ShopItem(id: "boost.radar", kind: .boost, name: "Treasure radar", detail: "For 24 hours, caches and gems show up twice as far away.", price: 400, level: 1, symbol: "scope"),
        ShopItem(id: "boost.double", kind: .boost, name: "2× Shards", detail: "Everything you earn is doubled for 24 hours.", price: 900, level: 2, symbol: "bolt.fill"),
        ShopItem(id: "boost.lucky", kind: .boost, name: "Lucky day", detail: "For 24 hours, mystery chests and gems show up twice as often.", price: 700, level: 2, symbol: "leaf.fill")
    ]
}
