import SwiftUI
import MapKit

/// Sets of real places near you (parks, museums, coffee…). Walk up to one to find it; a photo of it is saved.
final class CollectionBook: ObservableObject {
    static let shared = CollectionBook()

    enum Category: String, Codable, CaseIterable {
        case parks, museums, coffee, libraries, beaches, stadiums
        var name: String {
            switch self {
            case .parks: return "Parks"
            case .museums: return "Museums"
            case .coffee: return "Coffee stops"
            case .libraries: return "Libraries"
            case .beaches: return "Beaches"
            case .stadiums: return "Stadiums"
            }
        }
        var symbol: String {
            switch self {
            case .parks: return "leaf"
            case .museums: return "building.columns"
            case .coffee: return "cup.and.saucer"
            case .libraries: return "books.vertical"
            case .beaches: return "beach.umbrella"
            case .stadiums: return "sportscourt"
            }
        }
        var filter: [MKPointOfInterestCategory] {
            switch self {
            case .parks: return [.park, .nationalPark]
            case .museums: return [.museum]
            case .coffee: return [.cafe]
            case .libraries: return [.library]
            case .beaches: return [.beach]
            case .stadiums: return [.stadium]
            }
        }
    }

    struct Place: Codable, Identifiable {
        let id: String
        let name: String
        let lat: Double
        let lon: Double
        var found: Date?
        var mode: String?
        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    }

    struct PlaceSet: Codable, Identifiable {
        let id: String
        let category: Category
        let area: String
        var places: [Place]
        var paidTiers: Int = 0
        var title: String { "\(category.name) of \(area)" }
        var foundCount: Int { places.filter { $0.found != nil }.count }
        /// Find 5, then 10, then all of them.
        var tiers: [(count: Int, reward: Int)] {
            var t: [(Int, Int)] = []
            if places.count > 5 { t.append((5, 300)) }
            if places.count > 10 { t.append((10, 600)) }
            t.append((places.count, 1500))
            return t
        }
    }

    @Published private(set) var sets: [PlaceSet] = []
    private var searchedAreas: [String] = []
    private var searching = false
    private var queue: [(Category, String, CLLocationCoordinate2D)] = []

    private let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var fileURL: URL { docs.appendingPathComponent("collections.json") }
    private var photoDir: URL {
        let d = docs.appendingPathComponent("found", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    private struct Saved: Codable { var sets: [PlaceSet]; var areas: [String] }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let s = try? JSONDecoder().decode(Saved.self, from: d) {
            sets = s.sets
            searchedAreas = s.areas
        }
    }

    // MARK: Building sets

    /// The first time you're in a city, look up its parks, museums and so on.
    func prepare(city: String, at c: CLLocationCoordinate2D) {
        guard !city.isEmpty, !searchedAreas.contains(city) else { return }
        searchedAreas.append(city)
        for cat in Category.allCases { queue.append((cat, city, c)) }
        save()
        next()
    }

    private func next() {
        guard !searching, !queue.isEmpty else { return }
        searching = true
        let (cat, city, c) = queue.removeFirst()
        let request = MKLocalPointsOfInterestRequest(center: c, radius: 9000)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: cat.filter)
        MKLocalSearch(request: request).start { response, _ in
            DispatchQueue.main.async {
                let here = CLLocation(latitude: c.latitude, longitude: c.longitude)
                let items = (response?.mapItems ?? [])
                    .filter { $0.name != nil }
                    .sorted { here.distance(from: CLLocation(latitude: $0.placemark.coordinate.latitude, longitude: $0.placemark.coordinate.longitude))
                            < here.distance(from: CLLocation(latitude: $1.placemark.coordinate.latitude, longitude: $1.placemark.coordinate.longitude)) }
                var seen = Swift.Set<String>()
                let places: [Place] = items.compactMap { item in
                    let name = item.name ?? ""
                    guard seen.insert(name).inserted else { return nil }
                    let co = item.placemark.coordinate
                    return Place(id: "\(cat.rawValue)-\(name)-\(Int(co.latitude * 1000))-\(Int(co.longitude * 1000))",
                                 name: name, lat: co.latitude, lon: co.longitude)
                }
                let picked = Array(places.prefix(12))
                // Only worth a set if there are at least 3 places.
                if picked.count >= 3 {
                    self.sets.append(PlaceSet(id: "\(cat.rawValue)-\(city)", category: cat, area: city, places: picked))
                    self.save()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    self.searching = false
                    self.next()
                }
            }
        }
    }

    // MARK: Finding

    /// Walk (or drive slowly) within ~75 m of a place to find it.
    func check(at c: CLLocationCoordinate2D, mode: TravelMode) {
        guard mode != .flying else { return }
        let reach: Double = mode == .driving ? 60 : 80
        for si in sets.indices {
            for pi in sets[si].places.indices where sets[si].places[pi].found == nil {
                guard sets[si].places[pi].coordinate.distance(to: c) <= reach else { continue }
                sets[si].places[pi].found = Date()
                sets[si].places[pi].mode = mode.rawValue
                let place = sets[si].places[pi]
                GameStore.shared.addXP(200)
                let got = Explorer.shared.award(100)
                GameStore.shared.celebrate(GameStore.Celebration(title: "Found: \(place.name)",
                                                                 detail: "\(sets[si].title) · +200 XP · +\(got) Shards",
                                                                 symbol: sets[si].category.symbol))
                fetchPhoto(for: place)
                payTiers(si)
                save()
            }
        }
    }

    private func payTiers(_ si: Int) {
        let s = sets[si]
        for (i, t) in s.tiers.enumerated() where i >= s.paidTiers && s.foundCount >= t.count {
            sets[si].paidTiers = i + 1
            let got = Explorer.shared.award(t.reward)
            let all = t.count == s.places.count
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                GameStore.shared.celebrate(GameStore.Celebration(
                    title: all ? "Set complete: \(s.title)" : "\(t.count) \(s.category.name.lowercased()) found",
                    detail: "+\(got) Shards", symbol: all ? "star.circle.fill" : "star.fill"))
            }
        }
    }

    var recent: [(PlaceSet, Place)] {
        sets.flatMap { s in s.places.filter { $0.found != nil }.map { (s, $0) } }
            .sorted { ($0.1.found ?? .distantPast) > ($1.1.found ?? .distantPast) }
    }

    var totalFound: Int { sets.reduce(0) { $0 + $1.foundCount } }

    // MARK: Photos

    func photo(_ place: Place) -> UIImage? {
        guard let d = try? Data(contentsOf: stablePhotoURL(place)) else { return nil }
        return UIImage(data: d)
    }

    /// A file name that stays the same between launches (hashValue doesn't).
    private func stablePhotoURL(_ place: Place) -> URL {
        let safe = place.id.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "_" }.joined()
        return photoDir.appendingPathComponent(String(safe.prefix(120)) + ".jpg")
    }

    func setPhoto(_ image: UIImage, for place: Place) {
        if let d = image.jpegData(compressionQuality: 0.8) { try? d.write(to: stablePhotoURL(place), options: .atomic) }
        objectWillChange.send()
    }

    /// Apple's street-level Look Around picture of the place, or a satellite view where there's none.
    private func fetchPhoto(for place: Place) {
        let request = MKLookAroundSceneRequest(coordinate: place.coordinate)
        request.getSceneWithCompletionHandler { scene, _ in
            if let scene {
                let options = MKLookAroundSnapshotter.Options()
                options.size = CGSize(width: 600, height: 420)
                MKLookAroundSnapshotter(scene: scene, options: options).getSnapshotWithCompletionHandler { snap, _ in
                    if let img = snap?.image {
                        DispatchQueue.main.async { self.setPhoto(img, for: place) }
                    } else {
                        self.satellite(place)
                    }
                }
            } else {
                self.satellite(place)
            }
        }
    }

    private func satellite(_ place: Place) {
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: place.coordinate, latitudinalMeters: 350, longitudinalMeters: 350)
        options.size = CGSize(width: 600, height: 420)
        options.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        MKMapSnapshotter(options: options).start(with: .main) { snap, _ in
            if let img = snap?.image { self.setPhoto(img, for: place) }
        }
    }

    func reset() {
        sets = []
        searchedAreas = []
        try? FileManager.default.removeItem(at: photoDir)
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(Saved(sets: sets, areas: searchedAreas)) { try? d.write(to: fileURL, options: .atomic) }
    }
}
