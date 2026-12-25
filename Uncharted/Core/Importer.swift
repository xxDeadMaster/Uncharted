import Foundation
import CoreLocation

/// Reads a Google location history export (Google Takeout "Records.json", or the "Timeline" /
/// "location-history.json" file exported from Google Maps on a phone) and clears the fog along it.
enum HistoryImporter {
    struct Point {
        let coordinate: CLLocationCoordinate2D
        let time: Date?
    }

    struct Outcome {
        let points: Int
        let newKm2: Double
    }

    static func importFile(_ url: URL, progress: @escaping (Double) -> Void,
                           done: @escaping (Result<Outcome, Error>) -> Void) {
        let access = url.startAccessingSecurityScopedResource()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url, options: .mappedIfSafe)
                let json = try JSONSerialization.jsonObject(with: data)
                var points: [Point] = []
                collect(json, into: &points)
                points.sort { ($0.time ?? .distantPast) < ($1.time ?? .distantPast) }
                DispatchQueue.main.async {
                    guard !points.isEmpty else {
                        done(.failure(ImportError.nothingFound))
                        return
                    }
                    reveal(points, progress: progress, done: done)
                }
            } catch {
                DispatchQueue.main.async { done(.failure(error)) }
            }
        }
    }

    enum ImportError: LocalizedError {
        case nothingFound
        var errorDescription: String? { "No locations were found in that file." }
    }

    /// Reveals in small batches on the main thread so the app stays responsive.
    private static func reveal(_ points: [Point], progress: @escaping (Double) -> Void,
                               done: @escaping (Result<Outcome, Error>) -> Void) {
        var i = 0
        var total = RevealResult()
        func batch() {
            let end = min(points.count, i + 400)
            while i < end {
                let p = points[i]
                let day = Geo.dayNumber(p.time ?? Date())
                var r: RevealResult
                if i > 0 {
                    let q = points[i - 1]
                    let d = q.coordinate.distance(to: p.coordinate)
                    let dt = (p.time.flatMap { t in q.time.map { t.timeIntervalSince($0) } }) ?? 0
                    let speed = dt > 0 ? d / dt : 10
                    let mode: TravelMode = speed > 75 ? .flying : (speed > 3.2 ? .driving : .walking)
                    let maxGap: Double = mode == .flying ? 300_000 : (mode == .driving ? 5000 : 800)
                    if d < maxGap {
                        r = FogStore.shared.revealPath(from: q.coordinate, to: p.coordinate, mode: mode, day: day)
                    } else {
                        r = FogStore.shared.reveal(at: p.coordinate, mode: .driving, day: day)
                    }
                } else {
                    r = FogStore.shared.reveal(at: p.coordinate, mode: .driving, day: day)
                }
                total.add(r)
                i += 1
            }
            progress(Double(i) / Double(points.count))
            if i < points.count {
                DispatchQueue.main.async { batch() }
            } else {
                GameStore.shared.record(total, imported: true)
                GameStore.shared.checkBadges(force: true)
                PlaceBook.shared.enqueueMissing()
                done(.success(Outcome(points: points.count, newKm2: total.newKm2)))
            }
        }
        batch()
    }

    // MARK: Finding locations in any of Google's formats

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoPlain = ISO8601DateFormatter()

    private static func date(_ any: Any?) -> Date? {
        if let s = any as? String {
            if let d = iso.date(from: s) ?? isoPlain.date(from: s) { return d }
            if let ms = Double(s), ms > 1e11 { return Date(timeIntervalSince1970: ms / 1000) }
        }
        if let n = any as? Double, n > 1e11 { return Date(timeIntervalSince1970: n / 1000) }
        return nil
    }

    /// "geo:33.1,-96.7" or "33.1°, -96.7°"
    private static func coordinate(_ s: String) -> CLLocationCoordinate2D? {
        var t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("geo:") { t.removeFirst(4) }
        t = t.replacingOccurrences(of: "°", with: "")
        let parts = t.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, let lat = Double(parts[0]), let lon = Double(parts[1]),
              abs(lat) <= 90, abs(lon) <= 180, !(lat == 0 && lon == 0) else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private static func collect(_ any: Any, into out: inout [Point], inheritedTime: Date? = nil) {
        if let dict = any as? [String: Any] {
            let time = date(dict["timestamp"]) ?? date(dict["timestampMs"]) ?? date(dict["time"])
                ?? date(dict["startTime"]) ?? date(dict["startTimestamp"]) ?? inheritedTime
            if let lat = dict["latitudeE7"] as? Double, let lon = dict["longitudeE7"] as? Double {
                out.append(Point(coordinate: CLLocationCoordinate2D(latitude: lat / 1e7, longitude: lon / 1e7), time: time))
            } else if let lat = dict["latE7"] as? Double, let lon = dict["lngE7"] as? Double {
                out.append(Point(coordinate: CLLocationCoordinate2D(latitude: lat / 1e7, longitude: lon / 1e7), time: time))
            }
            for (k, v) in dict {
                if let s = v as? String, ["point", "latLng", "LatLng", "placeLocation", "start", "end"].contains(k),
                   let c = coordinate(s) {
                    out.append(Point(coordinate: c, time: time))
                } else if v is [String: Any] || v is [Any] {
                    collect(v, into: &out, inheritedTime: time)
                }
            }
        } else if let arr = any as? [Any] {
            for v in arr { collect(v, into: &out, inheritedTime: inheritedTime) }
        }
    }
}
