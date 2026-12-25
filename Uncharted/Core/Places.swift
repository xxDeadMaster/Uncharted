import Foundation
import CoreLocation
import MapKit

/// A city / state / country a piece of uncovered map belongs to.
struct Place: Codable, Hashable {
    var city: String
    var state: String
    var stateCode: String
    var country: String
    var countryCode: String
    /// Rough size of the city (from Apple's place data), for the city percentage.
    var cityAreaKm2: Double?
    /// True once the city's size has been looked up by name (older versions guessed it wrongly).
    var areaChecked: Bool?
}

/// Looks up which place each uncovered sky cell is in (a few per minute, as Apple asks), and keeps the list.
final class PlaceBook: ObservableObject {
    static let shared = PlaceBook()

    @Published private(set) var places: [Place] = []
    @Published private(set) var current: Place?

    private var lookup: [String: Int32] = [:]
    private var queue: [UInt64] = []
    /// Places whose city size still needs looking up.
    private var areaQueue: [Int] = []
    private var busy = false
    private let geocoder = CLGeocoder()

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("places.json")
    }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode([Place].self, from: d) {
            places = saved
            for (i, p) in saved.enumerated() {
                lookup[key(p)] = Int32(i)
                if p.areaChecked != true {
                    places[i].cityAreaKm2 = nil
                    areaQueue.append(i)
                }
            }
        }
    }

    private func key(_ p: Place) -> String { "\(p.city)|\(p.stateCode)|\(p.countryCode)" }

    /// Queue new sky cells for a place lookup.
    func enqueue(_ buckets: [UInt64]) {
        guard !buckets.isEmpty else { return }
        queue.append(contentsOf: buckets)
        if queue.count > 3000 { queue.removeFirst(queue.count - 3000) }
        next()
    }

    /// Any sky cells still without a place (after an import, or ones that failed) go back in the queue.
    func enqueueMissing() {
        let missing = FogStore.shared.buckets.filter { $0.value.place == nil }.map { $0.key }
        queue = Array(Set(queue + missing))
        next()
    }

    /// The place you are in now, for the map header.
    func updateCurrent(_ c: CLLocationCoordinate2D) {
        geocodeOne(c) { place in
            if let place { self.current = place }
        }
    }

    private func next() {
        guard !busy else { return }
        if !areaQueue.isEmpty {
            busy = true
            let i = areaQueue.removeFirst()
            lookUpCityArea(i) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    self.busy = false
                    self.next()
                }
            }
            return
        }
        guard !queue.isEmpty else { return }
        busy = true
        let key = queue.removeFirst()
        guard FogStore.shared.buckets[key]?.place == nil else {
            busy = false
            next()
            return
        }
        let xy = Geo.bucketXY(key)
        let center = Geo.rect(z: Geo.skyZ, x: xy.x, y: xy.y)
        let c = MKMapPointCenter(center)
        geocodeOne(c) { place in
            if let place { FogStore.shared.setPlace(self.index(for: place), forBucket: key) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                self.busy = false
                self.next()
            }
        }
    }

    private func geocodeOne(_ c: CLLocationCoordinate2D, done: @escaping (Place?) -> Void) {
        guard !geocoder.isGeocoding else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.geocodeOne(c, done: done) }
            return
        }
        geocoder.reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude)) { marks, _ in
            DispatchQueue.main.async {
                guard let m = marks?.first else { done(nil); return }
                let country = m.country ?? "Unknown"
                let code = m.isoCountryCode ?? "??"
                let city = m.locality ?? m.subAdministrativeArea ?? m.administrativeArea ?? country
                let state = m.administrativeArea ?? ""
                let place = Place(city: city,
                                  state: AreaTables.stateName(state, country: code),
                                  stateCode: state,
                                  country: country,
                                  countryCode: code,
                                  cityAreaKm2: nil)
                done(place)
            }
        }
    }

    private func index(for p: Place) -> Int32 {
        if let i = lookup[key(p)] { return i }
        places.append(p)
        let i = Int32(places.count - 1)
        lookup[key(p)] = i
        areaQueue.append(Int(i))
        save()
        return i
    }

    /// Finds a city's real size by looking up its name (the region Apple returns for a city, not for one street).
    /// Sizes that don't make sense are thrown out, so the map shows area instead of a wrong percentage.
    private func lookUpCityArea(_ i: Int, done: @escaping () -> Void) {
        guard i < places.count, places[i].city != places[i].country else { done(); return }
        guard !geocoder.isGeocoding else {
            areaQueue.insert(i, at: 0)
            done()
            return
        }
        let p = places[i]
        let query = [p.city, p.state, p.country].filter { !$0.isEmpty }.joined(separator: ", ")
        geocoder.geocodeAddressString(query) { marks, error in
            DispatchQueue.main.async {
                guard i < self.places.count else { done(); return }
                if error != nil && marks == nil {
                    // Network hiccup: try again later.
                    self.areaQueue.append(i)
                    done()
                    return
                }
                var km2: Double?
                if let m = marks?.first, let r = (m.region as? CLCircularRegion)?.radius, r >= 1500, r <= 90_000 {
                    // Apple's circle wraps the whole city; the land inside the city limits is roughly 60% of it.
                    km2 = .pi * pow(r / 1000, 2) * 0.6
                }
                self.places[i].cityAreaKm2 = km2
                self.places[i].areaChecked = true
                self.save()
                done()
            }
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(places) { try? d.write(to: fileURL, options: .atomic) }
    }

    func reset() {
        places = []
        lookup = [:]
        queue = []
        save()
    }

    // MARK: Totals

    struct Explored: Identifiable {
        let id: String
        let name: String
        let km2: Double
        let totalKm2: Double?
        var percent: Double? {
            guard let t = totalKm2, t > 0 else { return nil }
            return min(100, km2 / t * 100)
        }
    }

    struct Summary {
        var cities: [Explored] = []
        var states: [Explored] = []
        var countries: [Explored] = []
        var world = Explored(id: "world", name: "World", km2: 0, totalKm2: AreaTables.worldLandKm2)
    }

    func summary() -> Summary {
        let byPlace = FogStore.shared.areaByPlace()
        var cities: [String: (String, Double, Double?)] = [:]
        var states: [String: (String, Double, Double?)] = [:]
        var countries: [String: (String, Double, Double?)] = [:]
        for (i, km2) in byPlace {
            guard Int(i) < places.count else { continue }
            let p = places[Int(i)]
            let ck = key(p)
            let c = cities[ck] ?? (p.city, 0, p.cityAreaKm2)
            cities[ck] = (c.0, c.1 + km2, c.2)
            if !p.state.isEmpty {
                let sk = "\(p.stateCode)|\(p.countryCode)"
                let s = states[sk] ?? (p.state, 0, AreaTables.stateArea(p.stateCode, country: p.countryCode))
                states[sk] = (s.0, s.1 + km2, s.2)
            }
            let k = countries[p.countryCode] ?? (p.country, 0, AreaTables.countryArea[p.countryCode])
            countries[p.countryCode] = (k.0, k.1 + km2, k.2)
        }
        func list(_ d: [String: (String, Double, Double?)]) -> [Explored] {
            d.map { Explored(id: $0.key, name: $0.value.0, km2: $0.value.1, totalKm2: $0.value.2) }
                .sorted { $0.km2 > $1.km2 }
        }
        var s = Summary(cities: list(cities), states: list(states), countries: list(countries))
        s.world = Explored(id: "world", name: "World", km2: FogStore.shared.totalKm2, totalKm2: AreaTables.worldLandKm2)
        return s
    }
}

func MKMapPointCenter(_ r: MKMapRect) -> CLLocationCoordinate2D {
    MKMapPoint(x: r.midX, y: r.midY).coordinate
}

/// Sizes of states and countries (total area, km²), for the percentages.
enum AreaTables {
    static let worldLandKm2 = 148_940_000.0

    static let usStates: [String: (String, Double)] = [
        "AL": ("Alabama", 135_767), "AK": ("Alaska", 1_723_337), "AZ": ("Arizona", 295_234),
        "AR": ("Arkansas", 137_732), "CA": ("California", 423_967), "CO": ("Colorado", 269_601),
        "CT": ("Connecticut", 14_357), "DE": ("Delaware", 6_446), "FL": ("Florida", 170_312),
        "GA": ("Georgia", 153_910), "HI": ("Hawaii", 28_313), "ID": ("Idaho", 216_443),
        "IL": ("Illinois", 149_995), "IN": ("Indiana", 94_326), "IA": ("Iowa", 145_746),
        "KS": ("Kansas", 213_100), "KY": ("Kentucky", 104_656), "LA": ("Louisiana", 135_659),
        "ME": ("Maine", 91_633), "MD": ("Maryland", 32_131), "MA": ("Massachusetts", 27_336),
        "MI": ("Michigan", 250_487), "MN": ("Minnesota", 225_163), "MS": ("Mississippi", 125_438),
        "MO": ("Missouri", 180_540), "MT": ("Montana", 380_831), "NE": ("Nebraska", 200_330),
        "NV": ("Nevada", 286_380), "NH": ("New Hampshire", 24_214), "NJ": ("New Jersey", 22_591),
        "NM": ("New Mexico", 314_917), "NY": ("New York", 141_297), "NC": ("North Carolina", 139_391),
        "ND": ("North Dakota", 183_108), "OH": ("Ohio", 116_098), "OK": ("Oklahoma", 181_037),
        "OR": ("Oregon", 254_799), "PA": ("Pennsylvania", 119_280), "RI": ("Rhode Island", 4_001),
        "SC": ("South Carolina", 82_933), "SD": ("South Dakota", 199_729), "TN": ("Tennessee", 109_153),
        "TX": ("Texas", 695_662), "UT": ("Utah", 219_882), "VT": ("Vermont", 24_906),
        "VA": ("Virginia", 110_787), "WA": ("Washington", 184_661), "WV": ("West Virginia", 62_756),
        "WI": ("Wisconsin", 169_635), "WY": ("Wyoming", 253_335), "DC": ("Washington, D.C.", 177)
    ]

    static func stateName(_ code: String, country: String) -> String {
        if country == "US", let s = usStates[code.uppercased()] { return s.0 }
        return code
    }

    static func stateArea(_ code: String, country: String) -> Double? {
        guard country == "US" else { return nil }
        if let s = usStates[code.uppercased()] { return s.1 }
        return usStates.values.first { $0.0.lowercased() == code.lowercased() }?.1
    }

    static let countryArea: [String: Double] = [
        "US": 9_833_520, "CA": 9_984_670, "MX": 1_964_375, "GB": 242_495, "FR": 643_801, "DE": 357_114,
        "ES": 505_990, "IT": 301_340, "PT": 92_212, "NL": 41_850, "BE": 30_528, "CH": 41_285, "AT": 83_879,
        "IE": 70_273, "SE": 450_295, "NO": 385_207, "FI": 338_424, "DK": 42_933, "PL": 312_696, "CZ": 78_867,
        "GR": 131_957, "TR": 783_562, "RU": 17_098_246, "CN": 9_596_961, "JP": 377_975, "KR": 100_210,
        "IN": 3_287_263, "TH": 513_120, "VN": 331_212, "PH": 300_000, "ID": 1_904_569, "MY": 330_803,
        "SG": 728, "AU": 7_692_024, "NZ": 268_021, "BR": 8_515_767, "AR": 2_780_400, "CL": 756_102,
        "CO": 1_141_748, "PE": 1_285_216, "ZA": 1_221_037, "EG": 1_002_450, "MA": 446_550, "NG": 923_768,
        "KE": 580_367, "AE": 83_600, "SA": 2_149_690, "IL": 22_072, "IS": 103_000, "HR": 56_594,
        "HU": 93_030, "RO": 238_397, "UA": 603_550, "CR": 51_100, "DO": 48_671, "JM": 10_991, "PR": 9_104,
        "BS": 13_943, "CU": 109_884, "GT": 108_889, "PA": 75_417
    ]
}
