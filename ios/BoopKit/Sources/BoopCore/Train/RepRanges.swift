import Foundation

// The editor's rep ranges, recommended range and warnings (mezo-r36n9.288.28, spec 2026-12-08 §7.4, the approved spike
// r6). Pure: the settings sheet, the exercise rows and the Napok page all read these, so they agree.

/// A rep range the research supports (Schoenfeld 2017/2021: hypertrophy is similar from ~5 to ~30 reps taken close to
/// failure; heavier ranges lean to strength, lighter ones to endurance).
public struct RepRange: Equatable, Hashable, Sendable, Identifiable {
    public let min: Int
    public let max: Int
    /// What it is for, in his words.
    public let meaning: String

    public var id: String { label }
    /// „8–12”
    public var label: String { "\(min)–\(max)" }

    /// The only ranges the editor offers.
    public static let all: [RepRange] = [
        RepRange(min: 3, max: 5, meaning: "erő · nagyon nehéz"),
        RepRange(min: 5, max: 8, meaning: "erő és tömeg"),
        RepRange(min: 6, max: 10, meaning: "tömeg · nehezebb"),
        RepRange(min: 8, max: 12, meaning: "tömeg · klasszikus"),
        RepRange(min: 10, max: 15, meaning: "tömeg · kíméli az ízületeket"),
        RepRange(min: 12, max: 20, meaning: "tömeg · pumpa"),
        RepRange(min: 15, max: 25, meaning: "könnyű · sok ismétlés"),
        RepRange(min: 20, max: 30, meaning: "állóképesség felé"),
    ]

    public static func of(min: Int, max: Int) -> RepRange? { all.first { $0.min == min && $0.max == max } }

    /// The block style's two ranges — main lifts (compound) first, accessories second. Nil style = balanced.
    public static func recommended(style: BlockStyle?, main: Bool) -> RepRange {
        let pair: (Int, Int) = switch style ?? .balanced {
        case .balanced: main ? (6, 10) : (10, 15)
        case .volume: main ? (10, 15) : (15, 25)
        case .heavy: main ? (5, 8) : (8, 12)
        case .allout: main ? (6, 10) : (8, 12)
        }
        return of(min: pair.0, max: pair.1)!
    }

    public static let setsRange = 1...8
    public static let rirRange = 0...4
}

/// One thing set too high or too low on a day, in plain words.
public struct DayWarning: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case sets, reps, muscle }
    public let kind: Kind
    /// The exercise row it is about (nil for a muscle warning).
    public let exerciseId: String?
    /// The coarse muscle key of a muscle warning (nil otherwise).
    public var muscle: String? = nil
    public let text: String
}

public enum EditorRules {
    /// Above this, one exercise gives almost no more effect, only fatigue.
    public static let maxSetsPerExercise = 5
    /// Above this, one muscle in one session is past what helps.
    public static let maxSetsPerMuscleSession = 8
    /// Above this, the day's set total turns amber.
    public static let maxSetsPerDay = 22

    public static func setsWarning(_ sets: Int) -> String? {
        sets > maxSetsPerExercise ? "Egy gyakorlatra 5 sorozat fölött már alig nő a hatás, csak a fáradás." : nil
    }

    public static func repsWarning(min: Int, max: Int) -> String? {
        switch (min, max) {
        case (20, 30): "20 ismétlés fölött a munka az állóképesség felé csúszik."
        case (3, 5): "Ilyen nehéz sorozatokhoz nagy súly kell; tömegnöveléshez a 6–12 hatékonyabb."
        default: nil
        }
    }

    /// Every warning of a day: per exercise (sets, reps), then per muscle over the session cap.
    public static func warnings(_ day: DraftDay) -> [DayWarning] {
        var out: [DayWarning] = []
        for e in day.exercises {
            if let t = setsWarning(e.sets) { out.append(DayWarning(kind: .sets, exerciseId: e.id, text: t)) }
            if let t = repsWarning(min: e.repMin, max: e.repMax) { out.append(DayWarning(kind: .reps, exerciseId: e.id, text: t)) }
        }
        var perMuscle: [String: Int] = [:]
        for e in day.exercises where e.counts { perMuscle[e.muscle, default: 0] += e.sets }
        for (m, n) in perMuscle.sorted(by: { $0.key < $1.key }) where n > maxSetsPerMuscleSession {
            out.append(DayWarning(kind: .muscle, exerciseId: nil, muscle: m,
                                  text: "\(n) sorozat egy izomra egy edzésen — 8 fölött már nem segít."))
        }
        return out
    }

    public static func daySets(_ day: DraftDay) -> Int { day.exercises.reduce(0) { $0 + $1.sets } }
    public static func dayTooHeavy(_ day: DraftDay) -> Bool { daySets(day) > maxSetsPerDay }
}
