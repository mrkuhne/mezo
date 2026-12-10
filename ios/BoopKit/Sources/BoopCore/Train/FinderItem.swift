import Foundation

// The shared exercise finder (mezo-r36n9.372, spec 2026-12-10-boop-gyakorlatkereso-design.md §8.1): one item type
// over the player's `CatalogExercise` and the planner's `WireCatalogItem` (the same server list, decoded twice), and
// the owner's history joined onto it. Display only — the phone ranks nothing.

/// Case- and accent-insensitive Hungarian fold: „Hátláb" → „hatlab".
public func finderFold(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "hu"))
}

/// „80 kg × 8", „62,5 kg × 10", „testsúly × 9".
public func finderSetText(_ s: RecordSet) -> String {
    guard let kg = s.weightKg, kg > 0 else { return "testsúly × \(s.reps)" }
    let n = kg.rounded() == kg ? String(Int(kg)) : String(format: "%.1f", kg).replacingOccurrences(of: ".", with: ",")
    return "\(n) kg × \(s.reps)"
}

/// One exercise as the finder shows it.
public struct FinderItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    /// The fine muscle token („back-mid") or a legacy coarse key.
    public let muscle: String
    public var secondary: [String]
    public let type: ExerciseType?
    public let gear: [String]?
    public var fatigue: Double?
    public var imageStart: String?
    public var imageEnd: String?
    public var video: String?
    /// The `SubMuscles` group id („back", „legs", „core"…).
    public let group: String
    /// The folded search key: name + Hungarian muscle words.
    public let key: String

    public init(id: UUID, name: String, muscle: String, secondary: [String] = [], type: ExerciseType? = nil,
                gear: [String]? = nil, fatigue: Double? = nil, imageStart: String? = nil, imageEnd: String? = nil,
                video: String? = nil) {
        self.id = id; self.name = name; self.muscle = muscle; self.secondary = secondary; self.type = type
        self.gear = gear; self.fatigue = fatigue; self.imageStart = imageStart; self.imageEnd = imageEnd
        self.video = video
        self.group = FinderItem.group(of: muscle)
        self.key = finderFold("\(name) \(SubMuscles.name(muscle))")
    }

    public init(_ c: CatalogExercise) {
        self.init(id: c.id, name: c.name, muscle: c.muscle, secondary: c.secondaryMuscles ?? [], type: c.type,
                  gear: c.gear, fatigue: c.fatigue, imageStart: c.imageStartURL, imageEnd: c.imageEndURL,
                  video: c.videoURL)
    }

    /// Nil for a row whose id is not a uuid (the day editors never offered those either).
    public init?(_ w: WireCatalogItem) {
        guard let id = UUID(uuidString: w.id) else { return nil }
        self.init(id: id, name: w.name, muscle: w.muscle ?? "", secondary: w.secondaryMuscles ?? [],
                  type: w.type.map { ExerciseType(wire: $0) }, gear: w.gear, fatigue: w.fatigue,
                  imageStart: w.imageStartUrl, imageEnd: w.imageEndUrl, video: w.videoUrl)
    }

    /// Fills what this source lacks (video, pictures, helpers, fatigue) from another source of the same exercise.
    public func enriched(with other: FinderItem?) -> FinderItem {
        guard let other else { return self }
        var out = self
        out.video = video ?? other.video
        out.imageStart = imageStart ?? other.imageStart
        out.imageEnd = imageEnd ?? other.imageEnd
        out.fatigue = fatigue ?? other.fatigue
        if secondary.isEmpty { out.secondary = other.secondary }
        return out
    }

    public static func group(of muscle: String) -> String {
        let k = muscle.lowercased()
        if let g = SubMuscles.groups.first(where: { $0.parts.contains { $0.id == k } }) { return g.id }
        let coarse = coarseMuscle(k)
        if coarse == "traps" { return "back" }
        if let g = SubMuscles.groups.first(where: { $0.id == coarse || $0.parts.contains { $0.id == coarse } }) { return g.id }
        return "core"
    }

    public static func == (a: FinderItem, b: FinderItem) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

/// The owner's history with one exercise (`GET /api/train/exercise-records`), as much as the finder shows.
public struct FinderRecord: Sendable, Equatable {
    public let catalogId: UUID?
    public let name: String
    public let sessionCount: Int
    /// Newest first, as the server sends them.
    public let recent: [RecordSet]
    public let best: RecordSet?

    public init(catalogId: UUID?, name: String, sessionCount: Int, recent: [RecordSet], best: RecordSet?) {
        self.catalogId = catalogId; self.name = name; self.sessionCount = sessionCount
        self.recent = recent; self.best = best
    }

    public init(_ r: ExerciseRecord) {
        self.init(catalogId: r.catalogId, name: r.name, sessionCount: r.sessionCount, recent: r.recentTopSets,
                  best: r.bestSet)
    }

    public var last: RecordSet? { recent.first }
}

/// Records joined onto items: by catalogue id first, then by folded name (a name-only record reaches every item of
/// that name — spec §8.4/1).
public struct FinderHistory: Sendable {
    private let byItem: [UUID: FinderRecord]

    public static let empty = FinderHistory([], items: [])

    public init(_ records: [FinderRecord], items: [FinderItem]) {
        var out: [UUID: FinderRecord] = [:]
        let ids = Set(items.map(\.id))
        var byName: [String: [UUID]] = [:]
        for i in items { byName[finderFold(i.name), default: []].append(i.id) }
        for r in records where r.catalogId == nil || !ids.contains(r.catalogId!) {
            for id in byName[finderFold(r.name)] ?? [] where out[id] == nil { out[id] = r }
        }
        for r in records { if let id = r.catalogId, ids.contains(id) { out[id] = r } }
        byItem = out
    }

    public func of(_ id: UUID) -> FinderRecord? { byItem[id] }
    public var isEmpty: Bool { byItem.isEmpty }
}

/// The kit in one short word for a row („rúd", „kábel", „gép"); the bench only when it is all the exercise needs.
/// Nil without a kit list (a user-authored row); an empty list is „saját testsúly".
public func finderGearWord(_ gear: [String]?) -> String? {
    guard let gear else { return nil }
    let words: [String: String] = [
        "barbell": "rúd", "dumbbell": "kézisúlyzó", "kettlebell": "kettlebell", "cable": "kábel", "machine": "gép",
        "smith": "Smith-keret", "bench": "pad", "pullup-bar": "állvány", "specialty": "speciális eszköz",
        "bodyweight": "saját testsúly",
    ]
    let main = gear.first { $0 != "bench" } ?? gear.first
    guard let main else { return "saját testsúly" }
    return words[main] ?? main
}
