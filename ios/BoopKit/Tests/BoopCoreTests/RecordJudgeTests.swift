import Foundation
import Testing
@testable import BoopCore

/// When a set is gold (spec 2026-11-30 §5.5): one test per row of its table, then the rules around it. All numbers
/// are made up.
struct RecordJudgeTests {
    func best(_ kg: Double?, _ reps: Int) -> RecordSet { RecordSet(weightKg: kg, reps: reps, date: "2026-11-16") }

    func baseline(_ scope: RecordScope = .day, source: RecordSource? = nil, day: RecordSet? = nil,
                  allTime: RecordSet?, label: String? = "Hét") -> RecordBaseline {
        let days = scope == .shared ? [] : [
            RecordDay(templateSessionId: UUID(), dayLabel: "Csü", isCurrent: false, best: best(200, 20)),
            RecordDay(templateSessionId: UUID(), dayLabel: label, isCurrent: true, best: day),
        ]
        return RecordBaseline(scope: scope, source: source ?? (scope == .shared ? .shared : day == nil ? .firstOnDay : .day),
                              allTimeBest: allTime, days: days)
    }

    func set(_ kg: Double?, _ reps: Int, kind: SetKind = .working, from: String? = nil) -> SessionSet {
        SessionSet(kind: kind, kg: kg, reps: reps, carriedFrom: from)
    }

    func mark(_ kg: Double?, _ reps: Int, kind: SetKind = .working, after: [SessionSet] = [],
              _ baseline: RecordBaseline?) -> RecordMark? {
        RecordJudge.mark(kg: kg, reps: reps, kind: kind, before: after, baseline: baseline)
    }

    var monday: RecordBaseline { baseline(day: best(80, 8), allTime: best(85, 8)) }

    // MARK: - The table

    @Test func dayRecord() {
        #expect(mark(82, 8, monday) == RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét"))
    }

    @Test func dayRecordThatIsAlsoAllTime() {
        #expect(mark(86, 8, monday) == RecordMark(level: .allTime, previousKg: 85, previousReps: 8))
    }

    @Test func firstTimeBelowAllTimeIsSilent() {
        #expect(mark(84, 8, baseline(allTime: best(85, 8))) == nil)
    }

    @Test func firstTimeAboveAllTimeIsAllTime() {
        #expect(mark(86, 8, baseline(allTime: best(85, 8)))
                == RecordMark(level: .allTime, previousKg: 85, previousReps: 8))
    }

    @Test func sharedUsesAllTime() {
        let shared = baseline(.shared, allTime: best(85, 8))
        #expect(mark(84, 8, shared) == nil)
        #expect(mark(86, 8, shared) == RecordMark(level: .allTime, previousKg: 85, previousReps: 8))
    }

    @Test func noBarNeverGold() {
        let noBars: [RecordBaseline?] = [
            nil,
            baseline(.shared, allTime: nil),
            baseline(allTime: nil),
            baseline(.shared, allTime: best(nil, 12)),
            baseline(.unknown, day: best(80, 8), allTime: best(85, 8)),
            baseline(.day, source: .unknown, day: best(80, 8), allTime: best(85, 8)),
        ]
        for bar in noBars {
            #expect(mark(200, 20, bar) == nil)
            #expect(mark(200, 20, after: [set(60, 5)], bar) == nil)
        }
    }

    // MARK: - What beats what

    @Test func tieIsNotGold() {
        #expect(mark(80, 8, monday) == nil)
        // It beats Monday and only ties the all-time best: a day record.
        #expect(mark(85, 8, monday)?.level == .day)
        #expect(mark(85, 8, baseline(.shared, allTime: best(85, 8))) == nil)
        // Heavier with fewer reps beats it; lighter with more doesn't.
        #expect(mark(82, 1, monday)?.level == .day)
        #expect(mark(79, 20, monday) == nil)
    }

    @Test func sameWeightMoreRepsIsGold() {
        #expect(mark(80, 9, monday)?.level == .day)
        #expect(mark(85, 9, monday)?.level == .allTime)
    }

    @Test func warmupNeverGoldAndNeverMovesTheBar() {
        #expect(mark(100, 8, kind: .warmup, monday) == nil)
        #expect(mark(82, 8, after: [set(100, 8, kind: .warmup)], monday)
                == RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét"))
    }

    @Test func missingWeightNeverGold() {
        #expect(mark(nil, 50, monday) == nil)
        // Nor does it move the bar.
        #expect(mark(82, 8, after: [set(nil, 50)], monday)?.previousKg == 80)
    }

    @Test func zeroKgCanBeGold() {
        #expect(mark(0, 13, baseline(.shared, allTime: best(0, 12)))
                == RecordMark(level: .allTime, previousKg: 0, previousReps: 12))
    }

    /// A technique set is judged on its main part alone; its steps add nothing, as a new set or as the bar.
    @Test func techniqueMainPartIsJudged() {
        var drop = set(82, 8)
        drop.technique = .drop
        drop.legs = [LoggedLeg(kind: .drop, weightKg: 300, reps: 30)]
        #expect(mark(drop.kg, drop.reps, kind: drop.kind, monday)?.level == .day)
        #expect(mark(83, 8, after: [drop], monday)?.previousKg == 82)
    }

    // MARK: - The bar moves

    @Test func repeatIsNotGoldAgain() {
        #expect(mark(82, 8, after: [set(82, 8)], monday) == nil)
        #expect(mark(86, 8, after: [set(86, 8)], baseline(.shared, allTime: best(85, 8))) == nil)
    }

    @Test func barsMoveSeparately() {
        let first = set(82, 8), second = set(86, 8)
        #expect(mark(82, 8, monday)?.level == .day)
        #expect(mark(86, 8, after: [first], monday) == RecordMark(level: .allTime, previousKg: 85, previousReps: 8))
        #expect(mark(86, 8, after: [first, second], monday) == nil)
        // Between the two bars it is the day's own bar that moved.
        #expect(mark(83, 8, after: [first], monday)
                == RecordMark(level: .day, previousKg: 82, previousReps: 8, dayLabel: "Hét"))
    }

    @Test func firstTimeBarStaysAllTimeUntilBeaten() {
        let first = baseline(allTime: best(85, 8))
        // Today's lighter sets are no bar of their own: beating them is nothing.
        #expect(mark(82, 8, after: [set(70, 8)], first) == nil)
        #expect(mark(86, 8, after: [set(70, 8), set(82, 8)], first)?.previousKg == 85)
        #expect(mark(87, 8, after: [set(86, 8)], first)
                == RecordMark(level: .allTime, previousKg: 86, previousReps: 8))
    }

    @Test func carriedSetsNeverCount() {
        #expect(mark(82, 8, after: [set(150, 10, from: "Evezés")], monday)
                == RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét"))
    }

    // MARK: - Copy

    @Test func weekdayCopy() {
        let monday = RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét")
        #expect(recordTitle(monday) == "Hétfői rekord")
        #expect(recordLine(monday) == "Az eddigi hétfői legjobb 80 × 8 volt.")
        let thursday = RecordMark(level: .day, previousKg: 82.5, previousReps: 6, dayLabel: "Csü")
        #expect(recordTitle(thursday) == "Csütörtöki rekord")
        #expect(recordLine(thursday) == "Az eddigi csütörtöki legjobb 82,5 × 6 volt.")
        let allTime = RecordMark(level: .allTime, previousKg: 85, previousReps: 8)
        #expect(recordTitle(allTime) == "Összesített csúcs")
        #expect(recordLine(allTime) == "Az eddigi legjobb 85 × 8 volt.")
    }

    @Test func noWeekdayFallsBack() {
        for label in [nil, "", "A nap"] as [String?] {
            let mark = RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: label)
            #expect(recordTitle(mark) == "Napi rekord")
            #expect(recordLine(mark) == "Az eddigi napi legjobb 80 × 8 volt.")
        }
    }

    /// In a block with two alternating weeks a workout stands on many days, so its record has no weekday (mezo-r36n9.593).
    @Test func aWorkoutOnManyDaysHasAWorkoutRecord() {
        var base = monday
        base.days = base.days.map { var d = $0; d.workout = d.isCurrent ? "Kar 1" : "Kar 2"; return d }
        let gold = mark(82, 8, base)
        #expect(gold == RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét", workout: "Kar 1"))
        #expect(gold.map(recordTitle) == "Edzésrekord")
        #expect(gold.map(recordLine) == "Az eddigi legjobb ezen az edzésen 80 × 8 volt.")
    }
}
