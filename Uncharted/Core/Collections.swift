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
        /// What to type into Apple Maps search for this category.
        var query: String {
            switch self {
            case .parks: return "park"
            case .museums: return "museum"
            case .coffee: return "coffee"
            case .libraries: return "library"
            case .beaches: return "beach"
            case .stadiums: return "stadium"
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
        var title: String { area == "your area" ? "\(category.name) near you" : "\(category.name) of \(area)" }
        var foundCount: Int { places.filter { $0.found != nil }.count }
        /// Find 5, then 10, then all of them.
        var tiers: [(count: Int, reward: Int)] {
            var t: [(Int, Int)] = []
            if places.count > 5 { t.append((5, 120)) }
            if places.count > 10 { t.append((10, 250)) }
            t.append((places.count, 600))
            return t
        }
    }

    @Published private(set) var sets: [PlaceSet] = []
    /// True while looking up places; shown on the Found tab.
    @Published private(set) var searching = false
    @Published private(set) var lastError: String?
    private var searchedAreas: [String] = []
    private var failedAt: [String: Date] = [:]
    private var queue: [(Category, String, CLLocationCoordinate2D)] = []
    private var madeThisRound = 0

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
            // Older versions marked cities as done even when the search failed; only keep cities that have sets.
            searchedAreas = s.areas.filter { area in s.sets.contains { $0.area == area } }
        }
    }

    // MARK: Building sets

    /// The first time you're in a city, look up its parks, museums and so on.
    /// A city only counts as done once a search worked; failures are retried after 10 minutes.
    func prepare(city: String, at c: CLLocationCoordinate2D, force: Bool = false) {
        guard !city.isEmpty, !searchedAreas.contains(city), queue.isEmpty, !searching else { return }
        if !force, let f = failedAt[city], Date().timeIntervalSince(f) < 600 { return }
        madeThisRound = 0
        lastError = nil
        for cat in Category.allCases where !sets.contains(where: { $0.id == "\(cat.rawValue)-\(city)" }) {
            queue.append((cat, city, c))
        }
        next()
    }

    /// The Found tab's "Look for collections here" button.
    func searchHere() {
        guard let loc = Tracker.shared.location?.coordinate else {
            lastError = "Uncharted doesn't know where you are yet. Check that location is allowed."
            return
        }
        prepare(city: PlaceBook.shared.current?.city ?? "your area", at: loc, force: true)
    }

    private func next() {
        guard !searching else { return }
        guard !queue.isEmpty else { return }
        searching = true
        let (cat, city, c) = queue.removeFirst()
        // Apple's regular map search, the same as typing "park" into Maps. (The points-of-interest request is unreliable.)
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = cat.query
        request.region = MKCoordinateRegion(center: c, latitudinalMeters: 16_000, longitudinalMeters: 16_000)
        request.resultTypes = .pointOfInterest
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: cat.filter)
        MKLocalSearch(request: request).start { response, error in
            DispatchQueue.main.async {
                if response == nil, error != nil { self.failedAt[city] = Date() }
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
                    self.madeThisRound += 1
                    self.save()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    self.searching = false
                    if self.queue.isEmpty {
                        // Done with this city: remember it only if something worked.
                        if self.madeThisRound > 0 || self.sets.contains(where: { $0.area == city }) {
                            self.searchedAreas.append(city)
                            self.failedAt[city] = nil
                        } else {
                            self.failedAt[city] = Date()
                            self.lastError = "Couldn't reach Apple Maps search. Check your connection and try again."
                        }
                        self.save()
                    }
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
                GameStore.shared.addXP(150)
                let got = Explorer.shared.award(40)
                GameStore.shared.celebrate(GameStore.Celebration(title: "Found: \(place.name)",
                                                                 detail: "\(sets[si].title) · +150 XP · +\(got) Shards",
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
