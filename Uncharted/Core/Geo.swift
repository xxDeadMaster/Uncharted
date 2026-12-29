import Foundation
import MapKit

/// How you were moving when a piece of the map was uncovered.
enum TravelMode: String, Codable, CaseIterable {
    case stationary, walking, driving, flying

    var label: String {
        switch self {
        case .stationary: return "Standing still"
        case .walking: return "Walking"
        case .driving: return "Driving"
        case .flying: return "Flying"
        }
    }

    var symbol: String {
        switch self {
        case .stationary: return "figure.stand"
        case .walking: return "figure.walk"
        case .driving: return "car.fill"
        case .flying: return "airplane"
        }
    }

    /// How far around you the fog clears, in meters.
    var revealRadius: Double {
        switch self {
        case .stationary, .walking: return 30 * SkillBook.shared.revealBoost
        case .driving: return 120
        case .flying: return 8000
        }
    }
}

/// The map is split into square cells on the same grid MapKit uses (Web Mercator).
/// Three sizes: fine cells for walking (~30 m), road cells for driving (~120 m), sky cells for flying (~4 km).
enum Geo {
    static let worldPoints: Double = 268_435_456          // MKMapSize.world width = 2^28 map points
    static let skyZ = 13, roadZ = 18, fineZ = 20

    static func cellSize(_ z: Int) -> Double { worldPoints / Double(1 << z) }

    static func cell(_ p: MKMapPoint, z: Int) -> (x: Int, y: Int) {
        let size = cellSize(z)
        let x = Int(max(0, min(worldPoints - 1, p.x)) / size)
        let y = Int(max(0, min(worldPoints - 1, p.y)) / size)
        return (x, y)
    }

    static func rect(z: Int, x: Int, y: Int) -> MKMapRect {
        let size = cellSize(z)
        return MKMapRect(x: Double(x) * size, y: Double(y) * size, width: size, height: size)
    }

    /// Area of a cell in square kilometers (cells shrink toward the poles).
    static func areaKm2(z: Int, y: Int) -> Double {
        let size = cellSize(z)
        let mid = MKMapPoint(x: 0, y: (Double(y) + 0.5) * size).coordinate.latitude
        let side = 40_075.016 * cos(mid * .pi / 180) / Double(1 << z)
        return side * side
    }

    /// A bucket is one sky cell; everything finer is stored inside the bucket it falls in.
    static func bucketKey(x: Int, y: Int) -> UInt64 { (UInt64(x) << 32) | UInt64(y) }
    static func bucketXY(_ key: UInt64) -> (x: Int, y: Int) { (Int(key >> 32), Int(key & 0xFFFF_FFFF)) }

    static func dayNumber(_ date: Date = Date()) -> Int {
        Int(date.timeIntervalSince1970 / 86_400 + Double(TimeZone.current.secondsFromGMT(for: date)) / 86_400)
    }

    static func date(ofDay day: Int) -> Date {
        Date(timeIntervalSince1970: Double(day) * 86_400 - Double(TimeZone.current.secondsFromGMT()))
    }

    static let kmPerMile = 1.609344
    static let km2PerMi2 = 2.589988
}

extension CLLocationCoordinate2D {
    func distance(to other: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}
