import BoopAPI
import Foundation

/// „Aznapi mozgás” (mezo-r36n9.326): one day's workouts — logged gym and sport sessions joined with the watch's
/// workouts — with a shared summary and cross effects. Unknown stays nil; nothing here invents a number.
public struct DayMovement: Codable, Equatable, Sendable {
    public var date: String
    public var workoutCount: Int
    public var movementMinutes: Int
    public var burned: Burned?
    public var muscular: Muscular
    public var cardio: Cardio?
    public var muscles: [Muscle]
    public var crossEffects: [CrossEffect]
    public var blocks: [MovementBlock]

    public struct Burned: Codable, Equatable, Sendable {
        public enum Source: String, Codable, Sendable { case day, estimate }
        public var kcal: Int
        public var source: Source
        public init(kcal: Int, source: Source) { self.kcal = kcal; self.source = source }
    }

    public struct Muscular: Codable, Equatable, Sendable {
        public var volumeKg: Int
        public var loadKg: Int
        public var ratio: Double?
        public var level: Double?
        public var basisDays: Int
        public var bodyweightKnown: Bool
        public init(volumeKg: Int, loadKg: Int, ratio: Double?, level: Double?, basisDays: Int, bodyweightKnown: Bool) {
            self.volumeKg = volumeKg; self.loadKg = loadKg; self.ratio = ratio; self.level = level
            self.basisDays = basisDays; self.bodyweightKnown = bodyweightKnown
        }
    }

    public struct Cardio: Codable, Equatable, Sendable {
        public var trimp: Int
        public var level: Double
        public var fromSamples: Bool
        public init(trimp: Int, level: Double, fromSamples: Bool) {
            self.trimp = trimp; self.level = level; self.fromSamples = fromSamples
        }
    }

    public struct Muscle: Codable, Equatable, Sendable {
        public var muscle: String
        public var sets: Int
        public var level: Double
        public var sportOnly: Bool
        public init(muscle: String, sets: Int, level: Double, sportOnly: Bool) {
            self.muscle = muscle; self.sets = sets; self.level = level; self.sportOnly = sportOnly
        }
    }

    public struct CrossEffect: Codable, Equatable, Sendable {
        public enum Kind: String, Codable, Sendable { case eatenBurned = "eaten_burned", protein }
        public var kind: Kind
        public var eatenKcal: Int?
        public var burnedKcal: Int?
        public var proteinG: Int?
        public var proteinTargetG: Int?
        public init(kind: Kind, eatenKcal: Int?, burnedKcal: Int?, proteinG: Int?, proteinTargetG: Int?) {
            self.kind = kind; self.eatenKcal = eatenKcal; self.burnedKcal = burnedKcal
            self.proteinG = proteinG; self.proteinTargetG = proteinTargetG
        }
    }

    public init(date: String, workoutCount: Int, movementMinutes: Int, burned: Burned?, muscular: Muscular,
                cardio: Cardio?, muscles: [Muscle], crossEffects: [CrossEffect], blocks: [MovementBlock]) {
        self.date = date; self.workoutCount = workoutCount; self.movementMinutes = movementMinutes
        self.burned = burned; self.muscular = muscular; self.cardio = cardio; self.muscles = muscles
        self.crossEffects = crossEffects; self.blocks = blocks
    }
}

/// One workout of the day: a logged gym or sport session, or a watch workout he did not log.
public struct MovementBlock: Codable, Equatable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable { case gym, sport, health }
    public enum Device: String, Codable, Sendable { case huawei, appleWatch = "apple_watch", other }

    public struct Energy: Codable, Equatable, Sendable {
        public enum Source: String, Codable, Sendable { case watch, estimate, logged }
        public var kcal: Int
        public var source: Source
        public init(kcal: Int, source: Source) { self.kcal = kcal; self.source = source }
    }

    public struct Record: Codable, Equatable, Sendable {
        public var exerciseName: String
        public var type: String
        public var value: Double
        public var unit: String
        public init(exerciseName: String, type: String, value: Double, unit: String) {
            self.exerciseName = exerciseName; self.type = type; self.value = value; self.unit = unit
        }
    }

    public struct Comparison: Codable, Equatable, Sendable {
        public var date: String
        public var volumePct: Int?
        public var repsDelta: Int
        public var minutesDelta: Int?
        public init(date: String, volumePct: Int?, repsDelta: Int, minutesDelta: Int?) {
            self.date = date; self.volumePct = volumePct; self.repsDelta = repsDelta; self.minutesDelta = minutesDelta
        }
    }

    public struct Effort: Codable, Equatable, Sendable {
        public var score: Int
        public var meanRir: Double
        public var nudge: Int
        public init(score: Int, meanRir: Double, nudge: Int) { self.score = score; self.meanRir = meanRir; self.nudge = nudge }
    }

    public struct Exercise: Codable, Equatable, Sendable {
        public struct Set: Codable, Equatable, Sendable {
            public var weightKg: Double?
            public var reps: Int
            public init(weightKg: Double?, reps: Int) { self.weightKg = weightKg; self.reps = reps }
        }
        public var name: String
        public var muscle: String?
        public var record: Bool
        public var sets: [Set]
        public init(name: String, muscle: String?, record: Bool, sets: [Set]) {
            self.name = name; self.muscle = muscle; self.record = record; self.sets = sets
        }
    }

    /// Heart-rate buckets, seconds per zone and the one-minute recovery (S3); only when Health holds samples.
    public struct Heart: Codable, Equatable, Sendable {
        public struct Point: Codable, Equatable, Sendable {
            public var at: Date
            public var bpm: Int
            public init(at: Date, bpm: Int) { self.at = at; self.bpm = bpm }
        }
        public struct Zone: Codable, Equatable, Sendable {
            public var zone: Int
            public var seconds: Int
            public init(zone: Int, seconds: Int) { self.zone = zone; self.seconds = seconds }
        }
        public var maxHr: Int
        public var points: [Point]
        public var zones: [Zone]
        public var recovery1min: Int?
        public init(maxHr: Int, points: [Point], zones: [Zone], recovery1min: Int?) {
            self.maxHr = maxHr; self.points = points; self.zones = zones; self.recovery1min = recovery1min
        }
    }

    public var id: String
    public var kind: Kind
    public var title: String?
    public var activity: String?
    public var startAt: Date?
    public var endAt: Date?
    public var activeSeconds: Int?
    public var minutes: Int
    public var energy: Energy?
    public var device: Device?
    public var stars: Double?
    public var verdict: String?
    public var volumeKg: Int?
    public var records: [Record]
    public var comparison: Comparison?
    public var effort: Effort?
    public var exercises: [Exercise]
    public var distanceM: Int?
    public var avgHr: Int?
    public var maxHr: Int?
    public var heart: Heart?

    public init(id: String, kind: Kind, title: String? = nil, activity: String? = nil, startAt: Date? = nil,
                endAt: Date? = nil, activeSeconds: Int? = nil, minutes: Int, energy: Energy? = nil, device: Device? = nil,
                stars: Double? = nil, verdict: String? = nil, volumeKg: Int? = nil, records: [Record] = [],
                comparison: Comparison? = nil, effort: Effort? = nil, exercises: [Exercise] = [],
                distanceM: Int? = nil, avgHr: Int? = nil, maxHr: Int? = nil, heart: Heart? = nil) {
        self.id = id; self.kind = kind; self.title = title; self.activity = activity; self.startAt = startAt
        self.endAt = endAt; self.activeSeconds = activeSeconds; self.minutes = minutes; self.energy = energy
        self.device = device; self.stars = stars; self.verdict = verdict; self.volumeKg = volumeKg
        self.records = records; self.comparison = comparison; self.effort = effort; self.exercises = exercises
        self.distanceM = distanceM; self.avgHr = avgHr; self.maxHr = maxHr; self.heart = heart
    }
}

extension TrainClient {

    /// One day's movement page.
    public func dayMovement(date: String) async throws -> DayMovement {
        try await call {
            switch try await client.getDayMovement(path: .init(date: date)) {
            case .ok(let ok): return Self.map(try ok.body.json)
            case .unauthorized: throw TrainFetchError.unauthorized
            case .undocumented: throw TrainFetchError.server
            }
        }
    }

    /// The days in the range with any done workout (logged or watch-only), as `yyyy-MM-dd`.
    public func movementDays(from: Date, to: Date) async throws -> Set<String> {
        try await call {
            switch try await client.listMovementDays(query: .init(from: ymd(from), to: ymd(to))) {
            case .ok(let ok): return Set(try ok.body.json.dates)
            case .badRequest: throw TrainFetchError.rejected
            case .unauthorized: throw TrainFetchError.unauthorized
            case .undocumented: throw TrainFetchError.server
            }
        }
    }

    static func map(_ r: Components.Schemas.DayMovementResponse) -> DayMovement {
        DayMovement(
            date: r.date,
            workoutCount: r.workoutCount,
            movementMinutes: r.movementMinutes,
            burned: r.burned.flatMap { b in
                DayMovement.Burned.Source(rawValue: b.source.rawValue).map { DayMovement.Burned(kcal: b.kcal, source: $0) }
            },
            muscular: DayMovement.Muscular(volumeKg: r.muscular.volumeKg, loadKg: r.muscular.loadKg,
                                           ratio: r.muscular.ratio, level: r.muscular.level,
                                           basisDays: r.muscular.basisDays, bodyweightKnown: r.muscular.bodyweightKnown),
            cardio: r.cardio.map { DayMovement.Cardio(trimp: $0.trimp, level: $0.level, fromSamples: $0.fromSamples) },
            muscles: r.muscles.map { DayMovement.Muscle(muscle: $0.muscle, sets: $0.sets, level: $0.level,
                                                        sportOnly: $0.sportOnly) },
            crossEffects: r.crossEffects.compactMap { c in
                DayMovement.CrossEffect.Kind(rawValue: c.kind.rawValue).map {
                    DayMovement.CrossEffect(kind: $0, eatenKcal: c.eatenKcal, burnedKcal: c.burnedKcal,
                                            proteinG: c.proteinG, proteinTargetG: c.proteinTargetG)
                }
            },
            blocks: r.blocks.compactMap(map))
    }

    static func map(_ b: Components.Schemas.MovementBlock) -> MovementBlock? {
        guard let kind = MovementBlock.Kind(rawValue: b.kind.rawValue) else { return nil }
        return MovementBlock(
            id: b.id, kind: kind, title: b.title, activity: b.activity, startAt: b.startAt, endAt: b.endAt,
            activeSeconds: b.activeSeconds, minutes: b.minutes,
            energy: b.energy.flatMap { e in
                MovementBlock.Energy.Source(rawValue: e.source.rawValue).map { MovementBlock.Energy(kcal: e.kcal, source: $0) }
            },
            device: b.device.flatMap { MovementBlock.Device(rawValue: $0.rawValue) },
            stars: b.stars, verdict: b.verdict, volumeKg: b.volumeKg,
            records: b.records.map {
                MovementBlock.Record(exerciseName: $0.exerciseName, type: $0._type.rawValue, value: $0.value,
                                     unit: $0.unit.rawValue)
            },
            comparison: b.comparison.map {
                MovementBlock.Comparison(date: $0.date, volumePct: $0.volumePct, repsDelta: $0.repsDelta,
                                         minutesDelta: $0.minutesDelta)
            },
            effort: b.effort.map { MovementBlock.Effort(score: $0.score, meanRir: $0.meanRir, nudge: $0.nudge) },
            exercises: b.exercises.map { e in
                MovementBlock.Exercise(name: e.name, muscle: e.muscle, record: e.record,
                                       sets: e.sets.map { MovementBlock.Exercise.Set(weightKg: $0.weightKg, reps: $0.reps) })
            },
            distanceM: b.distanceM, avgHr: b.avgHr, maxHr: b.maxHr,
            heart: b.heart.map(\.value1).map { h in
                MovementBlock.Heart(maxHr: h.maxHr, points: h.points.map { .init(at: $0.at, bpm: $0.bpm) },
                                    zones: h.zones.map { .init(zone: $0.zone, seconds: $0.seconds) },
                                    recovery1min: h.recovery1min)
            })
    }
}

/// Every visible string of the movement page, in one place so the tests pin them.
public enum MovementCopy {

    /// The protein note on a gym day: below the target a nudge toward a protein dinner, at or above it a plain OK.
    public static func proteinLine(proteinG: Int, targetG: Int) -> String {
        proteinG < targetG
            ? "Ma \(proteinG) g fehérje jött össze a \(targetG) g-ból: egy fehérjés vacsora segít a regenerációban."
            : "Ma \(proteinG) g fehérje: ez elég a regenerációhoz."
    }

    /// The one-minute recovery as a title and a plain grade (≥ 30 excellent, 20–29 good, else slower).
    public static func recoveryLine(_ bpm: Int) -> (title: String, text: String) {
        let text = bpm >= 30 ? "Kiváló: a szíved gyorsan megnyugszik a terhelés után."
            : bpm >= 20 ? "Jó: rendben megnyugszik a szíved."
            : "Lassabban nyugszik meg most a szíved, ez egy fáradtabb napon előfordul."
        return ("Pulzus-visszaállás: −\(bpm) / perc", text)
    }

    public static func energyLabel(_ e: MovementBlock.Energy, device: MovementBlock.Device?) -> String {
        switch e.source {
        case .watch:
            switch device {
            case .huawei: "Huawei mérte"
            case .appleWatch: "Apple Watch mérte"
            default: "az órád mérte"
            }
        case .estimate: "becslés"
        case .logged: "rögzítve"
        }
    }

    public static func heartMissing(_ device: MovementBlock.Device?) -> String {
        device == .huawei ? "A Huawei ehhez az edzéshez nem küld pulzust."
            : "Ehhez az edzéshez nincs pulzusadat az órádtól."
    }

    /// 138 → „2 ó 18 p”, 45 → „45 p”.
    public static func duration(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return h == 0 ? "\(m) p" : "\(h) ó \(m) p"
    }

    /// 5179 → „1:26:19”, 745 → „12:25”.
    public static func clock(seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    public static func loadWord(ratio: Double) -> String {
        ratio < 0.75 ? "könnyű" : ratio < 1.15 ? "közepes" : ratio < 1.5 ? "erős" : "nagyon erős"
    }

    public static func cardioWord(trimp: Int) -> String {
        trimp < 50 ? "könnyű" : trimp < 120 ? "közepes" : trimp < 200 ? "erős" : "nagyon erős"
    }

    /// How the two loads are counted — and, when the heart part is missing, why.
    public static func formulaLine(_ d: DayMovement) -> String {
        let muscle = "Izom: szettek × ismétlés × súly."
        if d.cardio != nil { return muscle + " Szív: percek × pulzuszóna." }
        let devices = Set(d.blocks.compactMap(\.device))
        if devices.contains(.huawei) { return muscle + " Szív: a Huawei nem küld pulzust, ezért ez most hiányzik." }
        if d.blocks.contains(where: { $0.kind != .gym || $0.device != nil }) {
            return muscle + " Szív: nincs pulzusadat ehhez a naphoz."
        }
        return muscle + " Szív: pulzusadat csak órával mért edzésnél van."
    }

    public static func activityName(_ activity: String?) -> String {
        guard let a = activity?.lowercased(), !a.isEmpty else { return "Mozgás" }
        if let sport = SportKind(rawValue: a), sport != .other { return sport.name }
        switch a {
        case "running": return "Futás"
        case "walking": return "Séta"
        case "cycling": return "Kerékpár"
        case "swimming": return "Úszás"
        case "skiing": return "Síelés"
        case "snowboarding": return "Snowboard"
        case "strength", "traditionalstrengthtraining", "functionalstrengthtraining", "hiit", "crosstraining":
            return "Edzőterem"
        default: return "Mozgás"
        }
    }
}
