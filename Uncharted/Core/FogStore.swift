import Foundation
import MapKit

/// One sky cell (~4 km) and everything uncovered inside it. Days are day numbers (see Geo.dayNumber).
struct Bucket: Codable {
    /// Set when the whole sky cell was uncovered (flown over).
    var fullDay: Int32?
    /// Road cells (~120 m) inside this bucket: local index → day uncovered.
    var road: [UInt16: Int32] = [:]
    /// Fine cells (~30 m) inside this bucket: local index → day uncovered.
    var fine: [UInt16: Int32] = [:]
    /// Which city / state / country this bucket is in (index into the place book), once looked up.
    var place: Int32?

    var isEmpty: Bool { fullDay == nil && road.isEmpty && fine.isEmpty }
}

/// What one reveal uncovered that wasn't uncovered before.
struct RevealResult {
    var newKm2 = 0.0
    var fine = 0
    var road = 0
    var sky = 0
    var newBuckets: [UInt64] = []

    var isEmpty: Bool { fine == 0 && road == 0 && sky == 0 }

    mutating func add(_ o: RevealResult) {
        newKm2 += o.newKm2; fine += o.fine; road += o.road; sky += o.sky
        newBuckets += o.newBuckets
    }
}

/// An unchanging copy of the uncovered map that the map drawing code reads on its own threads.
final class FogSnapshot {
    let buckets: [UInt64: Bucket]
    /// Buckets grouped by their ~150 km parent tile, so drawing only looks at nearby ones.
    let index: [UInt64: [UInt64]]

    init(buckets: [UInt64: Bucket], index: [UInt64: [UInt64]]) {
        self.buckets = buckets
        self.index = index
    }

    static let empty = FogSnapshot(buckets: [:], index: [:])
}

/// Everything you have uncovered, saved on the phone.
final class FogStore: ObservableObject {
    static let shared = FogStore()

    @Published private(set) var totalKm2 = 0.0
    @Published private(set) var revision = 0

    private(set) var buckets: [UInt64: Bucket] = [:]
    private var index: [UInt64: [UInt64]] = [:]
    private let lock = NSLock()
    private var _snapshot = FogSnapshot.empty
    private var saveWork: DispatchWorkItem?
    private var snapshotWork: DispatchWorkItem?

    var snapshot: FogSnapshot {
        lock.lock(); defer { lock.unlock() }
        return _snapshot
    }

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("fog.plist")
    }

    private init() {
        load()
    }

    // MARK: Uncovering

    /// Clears the fog in a circle around a point. The cell size depends on how you are travelling.
    @discardableResult
    func reveal(at c: CLLocationCoordinate2D, mode: TravelMode, day: Int = Geo.dayNumber(), radius: Double? = nil) -> RevealResult {
        let z: Int
        switch mode {
        case .stationary, .walking: z = Geo.fineZ
        case .driving: z = Geo.roadZ
        case .flying: z = Geo.skyZ
        }
        let r = radius ?? mode.revealRadius
        let p = MKMapPoint(c)
        let rp = r * MKMapPointsPerMeterAtLatitude(c.latitude)
        let size = Geo.cellSize(z)
        let x0 = Int(floor((p.x - rp) / size)), x1 = Int(floor((p.x + rp) / size))
        let y0 = Int(floor((p.y - rp) / size)), y1 = Int(floor((p.y + rp) / size))
        let maxIndex = (1 << z) - 1
        var result = RevealResult()
        for x in stride(from: max(0, x0), through: min(maxIndex, x1), by: 1) {
            for y in stride(from: max(0, y0), through: min(maxIndex, y1), by: 1) {
                let cx = (Double(x) + 0.5) * size, cy = (Double(y) + 0.5) * size
                if hypot(cx - p.x, cy - p.y) <= rp + size * 0.5 {
                    result.add(add(z: z, x: x, y: y, day: Int32(day)))
                }
            }
        }
        if !result.isEmpty { changed(result) }
        return result
    }

    /// Clears a continuous band between two points, so fast travel leaves no gaps.
    @discardableResult
    func revealPath(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, mode: TravelMode,
                    day: Int = Geo.dayNumber()) -> RevealResult {
        let d = a.distance(to: b)
        let step = max(10, mode.revealRadius * 0.8)
        let n = min(4000, max(1, Int(ceil(d / step))))
        var result = RevealResult()
        for i in 0...n {
            let t = Double(i) / Double(n)
            let c = CLLocationCoordinate2D(latitude: a.latitude + (b.latitude - a.latitude) * t,
                                           longitude: a.longitude + (b.longitude - a.longitude) * t)
            result.add(reveal(at: c, mode: mode, day: day))
        }
        return result
    }

    private func add(z: Int, x: Int, y: Int, day: Int32) -> RevealResult {
        let shift = z - Geo.skyZ
        let bx = x >> shift, by = y >> shift
        let key = Geo.bucketKey(x: bx, y: by)
        var result = RevealResult()
        var b = buckets[key] ?? Bucket()
        let wasNew = b.isEmpty && buckets[key] == nil
        let skyArea = Geo.areaKm2(z: Geo.skyZ, y: by)
        let roadArea = skyArea / 1024, fineArea = skyArea / 16384
        guard b.fullDay == nil else { return result }

        switch z {
        case Geo.skyZ:
            let before = area(of: b, skyArea: skyArea)
            b.fullDay = day
            b.road = [:]
            b.fine = [:]
            result.newKm2 = skyArea - before
            result.sky = 1
        case Geo.roadZ:
            let lx = x & 31, ly = y & 31
            let k = UInt16(lx << 5 | ly)
            guard b.road[k] == nil else { return result }
            // Fine cells inside this road cell no longer count on their own.
            let children = b.fine.keys.filter { (Int($0) >> 7) >> 2 == lx && (Int($0) & 127) >> 2 == ly }
            for c in children { b.fine[c] = nil }
            b.road[k] = day
            result.newKm2 = roadArea - Double(children.count) * fineArea
            result.road = 1
        default:
            let lx = x & 127, ly = y & 127
            let parent = UInt16((lx >> 2) << 5 | (ly >> 2))
            guard b.road[parent] == nil else { return result }
            let k = UInt16(lx << 7 | ly)
            guard b.fine[k] == nil else { return result }
            b.fine[k] = day
            result.newKm2 = fineArea
            result.fine = 1
        }
        buckets[key] = b
        if wasNew {
            index[Self.parentKey(bx: bx, by: by), default: []].append(key)
            result.newBuckets = [key]
        }
        return result
    }

    func area(of b: Bucket, skyArea: Double) -> Double {
        if b.fullDay != nil { return skyArea }
        return Double(b.road.count) * skyArea / 1024 + Double(b.fine.count) * skyArea / 16384
    }

    func area(ofBucket key: UInt64) -> Double {
        guard let b = buckets[key] else { return 0 }
        return area(of: b, skyArea: Geo.areaKm2(z: Geo.skyZ, y: Geo.bucketXY(key).y))
    }

    static func parentKey(bx: Int, by: Int) -> UInt64 { Geo.bucketKey(x: bx >> 5, y: by >> 5) }

    /// True when the fine cell at this point is already uncovered.
    func isUncovered(_ c: CLLocationCoordinate2D) -> Bool {
        let p = MKMapPoint(c)
        let f = Geo.cell(p, z: Geo.fineZ)
        let key = Geo.bucketKey(x: f.x >> 7, y: f.y >> 7)
        guard let b = buckets[key] else { return false }
        if b.fullDay != nil { return true }
        let lx = f.x & 127, ly = f.y & 127
        if b.road[UInt16((lx >> 2) << 5 | (ly >> 2))] != nil { return true }
        return b.fine[UInt16(lx << 7 | ly)] != nil
    }

    func setPlace(_ place: Int32, forBucket key: UInt64) {
        guard var b = buckets[key] else { return }
        b.place = place
        buckets[key] = b
        scheduleSave()
    }

    /// Uncovered area per place index, in km².
    func areaByPlace() -> [Int32: Double] {
        var out: [Int32: Double] = [:]
        for (key, b) in buckets {
            guard let p = b.place else { continue }
            out[p, default: 0] += area(of: b, skyArea: Geo.areaKm2(z: Geo.skyZ, y: Geo.bucketXY(key).y))
        }
        return out
    }

    /// Area uncovered on each day (for streaks and the replay).
    func days() -> Set<Int> {
        var out = Set<Int>()
        for b in buckets.values {
            if let d = b.fullDay { out.insert(Int(d)) }
            for d in b.road.values { out.insert(Int(d)) }
            for d in b.fine.values { out.insert(Int(d)) }
        }
        return out
    }

    func reset() {
        buckets = [:]
        index = [:]
        totalKm2 = 0
        publishSnapshot()
        save()
        revision += 1
    }

    // MARK: Change tracking and saving

    private func changed(_ r: RevealResult) {
        totalKm2 += r.newKm2
        revision += 1
        scheduleSnapshot()
        scheduleSave()
    }

    private func scheduleSnapshot() {
        guard snapshotWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            self?.snapshotWork = nil
            self?.publishSnapshot()
        }
        snapshotWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func publishSnapshot() {
        let snap = FogSnapshot(buckets: buckets, index: index)
        lock.lock()
        _snapshot = snap
        lock.unlock()
        NotificationCenter.default.post(name: .fogChanged, object: nil)
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    func save() {
        saveWork?.cancel()
        saveWork = nil
        let data = buckets
        let url = fileURL
        DispatchQueue.global(qos: .utility).async {
            let enc = PropertyListEncoder()
            enc.outputFormat = .binary
            if let d = try? enc.encode(data) { try? d.write(to: url, options: .atomic) }
        }
    }

    private func load() {
        guard let d = try? Data(contentsOf: fileURL),
              let saved = try? PropertyListDecoder().decode([UInt64: Bucket].self, from: d) else { return }
        buckets = saved
        var total = 0.0
        for (key, b) in saved {
            let xy = Geo.bucketXY(key)
            total += area(of: b, skyArea: Geo.areaKm2(z: Geo.skyZ, y: xy.y))
            index[Self.parentKey(bx: xy.x, by: xy.y), default: []].append(key)
        }
        totalKm2 = total
        publishSnapshot()
    }
}

extension Notification.Name {
    static let fogChanged = Notification.Name("fogChanged")
}
