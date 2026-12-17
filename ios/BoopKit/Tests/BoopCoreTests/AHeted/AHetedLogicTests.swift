import Foundation
import Testing
@testable import BoopCore

struct AHetedLogicTests {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    static func at(_ s: String) -> Date {
        let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"; return f.date(from: s)!
    }

    @Test func reviewedWeekRollsAtMondayMidnight() {
        #expect(aHetedReviewedWeek(today: Self.at("2026-12-13 23:59"), calendar: Self.cal) == "2026-11-30")
        #expect(aHetedReviewedWeek(today: Self.at("2026-12-14 00:00"), calendar: Self.cal) == "2026-12-07")
        #expect(aHetedReviewedWeek(today: Self.at("2026-12-10 12:00"), calendar: Self.cal) == "2026-11-30")
    }

    @Test func monthOnlyOnTheMonthsFirstMondayWeek() {
        #expect(aHetedMonthStart(forReviewed: "2026-11-30", calendar: Self.cal) == "2026-11-01")
        #expect(aHetedMonthStart(forReviewed: "2026-12-07", calendar: Self.cal) == nil)
        #expect(aHetedMonthStart(forReviewed: "2026-12-28", calendar: Self.cal) == "2026-12-01")
    }

    @Test func weekAdds() {
        #expect(aHetedAddWeeks("2026-11-30", -1, calendar: Self.cal) == "2026-11-23")
        #expect(aHetedAddWeeks("2026-12-28", 1, calendar: Self.cal) == "2027-01-04")
    }

    static func p(_ id: String, _ status: String, belief: Double? = nil, hits: Int = 0, days: Int = 1) -> AHetedPattern {
        AHetedPattern(id: id, title: id, status: status, belief: belief, hits: hits,
                      lastDetectedAt: at("2026-12-10 12:00").addingTimeInterval(-Double(days) * 86_400))
    }

    @Test func patternAsksCapOrderAndSkipStale() {
        let now = Self.at("2026-12-10 12:00")
        let asks = aHetedPatternAsks([
            Self.p("low", "proposed", belief: 0.2), Self.p("top", "proposed", belief: 0.9),
            Self.p("mid", "proposed", belief: 0.5), Self.p("nil", "proposed"),
            Self.p("stale", "proposed", belief: 0.99, days: 31), Self.p("done", "confirmed", belief: 1),
        ], now: now)
        #expect(asks.map(\.id) == ["top", "mid", "low"])
        #expect(asks.allSatisfy { $0.kind == .pattern })
    }

    /// mezo-r36n9.401: „Figyeljük” patterns are not asked again; they wait on the „Figyelem” shelf.
    @Test func watchedPatternsLeaveTheDeckForTheShelf() {
        let now = Self.at("2026-12-10 12:00")
        let list = [Self.p("watch-a", "monitoring", belief: 0.9, hits: 30), Self.p("watch-b", "monitoring", hits: 2),
                    Self.p("new", "proposed", belief: 0.1)]
        #expect(aHetedPatternAsks(list, now: now).map(\.id) == ["new"])
        #expect(aHetedWatched(list).map(\.id) == ["watch-a", "watch-b"])
    }

    /// The pool keeps every waiting pattern (none is dropped); equal belief → the better proven first.
    @Test func poolKeepsEveryWaitingPatternBestProvenFirst() {
        let now = Self.at("2026-12-10 12:00")
        let list = (1...7).map { Self.p("p\($0)", "proposed", belief: 0, hits: $0) }
        let pool = aHetedPatternPool(list, now: now)
        #expect(pool.count == 7)
        #expect(pool.first?.id == "p7")
        #expect(aHetedPatternAsks(list, now: now).count == 3)
    }

    @Test func candidateAsksPutTheReviewedWeekFirstThenNewestAndCapAtFive() throws {
        func fact(_ id: String, _ source: String, week: String? = nil, _ created: String) throws -> FactCandidate {
            let json = #"{"id":"\#(id)","candidateText":"\#(id)","source":"\#(source)","weekStart":\#(week.map { "\"\($0)\"" } ?? "null"),"createdAt":"\#(created)T10:00:00Z"}"#
            return try JSONDecoder().decode(FactCandidate.self, from: Data(json.utf8))
        }
        let facts = [try fact("old", "chat", "2026-10-01"), try fact("wk", "weekly_review", week: "2026-11-30", "2026-11-01"),
                     try fact("new", "chat", "2026-12-08"), try fact("other-wk", "weekly_review", week: "2026-11-23", "2026-11-24"),
                     try fact("mid", "merge", "2026-12-01")]
        let events = [AHetedLifeEvent(id: "ev", title: "Költözés", createdAt: Self.at("2026-12-05 03:00"))]
        let asks = aHetedCandidateAsks(facts: facts, events: events, reviewed: "2026-11-30")
        #expect(asks.map(\.id) == ["wk", "new", "ev", "mid", "other-wk"])
        #expect(asks.first(where: { $0.id == "ev" })?.kind == .lifeEvent)
    }

    @Test func candidateAskSaysWhatItReplacesInsteadOfTheEvidence() throws {
        let json = #"{"id":"c","candidateText":"Most a kerékpárt szereted.","source":"chat","evidence":"idézet","replacesText":"A futás a kedvenc mozgásod."}"#
        let plain = #"{"id":"d","candidateText":"Reggel edzel.","source":"chat","evidence":"idézet","replacesText":""}"#
        let facts = try [json, plain].map { try JSONDecoder().decode(FactCandidate.self, from: Data($0.utf8)) }
        let asks = aHetedCandidateAsks(facts: facts, events: [], reviewed: "2026-11-30")
        #expect(asks.first(where: { $0.id == "c" })?.detail == "Ezt váltja: A futás a kedvenc mozgásod.")
        #expect(asks.first(where: { $0.id == "d" })?.detail == "idézet")
    }

    @Test func numbersDropEmptyTilesAndNeedThreeScoredDaysForBestAndHardest() {
        let full = AHetedMeWeek(days: [
            .init(date: "2026-11-30", score: 60, workouts: 1), .init(date: "2026-12-01", score: 80),
            .init(date: "2026-12-02", score: 45, workouts: 1), .init(date: "2026-12-03"),
        ], avgSleepMin: 402, checkinRatio: 0.5)
        let n = aHetedNumbers(full, calendar: Self.cal)
        #expect(n.map(\.id) == ["workouts", "sleep", "best", "hardest", "checkins"])
        #expect(n[0].value == "2×")
        #expect(n[1].value == "6 ó 42 p")
        #expect(n[2].value == "Kedd" && n[3].value == "Szerda")
        #expect(n[4].value == "14/28")
        let thin = AHetedMeWeek(days: [.init(date: "2026-11-30", score: 60), .init(date: "2026-12-01", score: 70)])
        #expect(aHetedNumbers(thin, calendar: Self.cal).isEmpty)
    }

    @Test func noHetiMeansNoStep() {
        #expect(aHetedSteps(asks: 8, hasHeti: true) == 9)
        #expect(aHetedSteps(asks: 8, hasHeti: false) == 8)
        #expect(aHetedSteps(asks: 0, hasHeti: false) == 0)
    }

    @Test func streakStopsAtAGap() {
        let done: Set<String> = ["2026-11-30", "2026-11-23", "2026-11-09"]
        #expect(aHetedStreak(done: done, through: "2026-11-30", calendar: Self.cal) == 2)
        #expect(aHetedStreak(done: done, through: "2026-12-07", calendar: Self.cal) == 0)
    }

    @Test func rewardCountsVerdicts() {
        let asks = [AHetedAsk(id: "p1", kind: .pattern, eyebrow: "", title: "P1"),
                    AHetedAsk(id: "p2", kind: .pattern, eyebrow: "", title: "P2"),
                    AHetedAsk(id: "f1", kind: .fact, eyebrow: "", title: "F1"),
                    AHetedAsk(id: "f2", kind: .fact, eyebrow: "", title: "F2"),
                    AHetedAsk(id: "e1", kind: .lifeEvent, eyebrow: "", title: "E1")]
        let r = aHetedReward(asks: asks, verdicts: ["p1": .yes, "p2": .watch, "f1": .refined("F1 pontosan"), "e1": .no])
        #expect(r.patternsAnswered == 2 && r.patternsTotal == 2 && r.patternsYes == 1 && r.patternsWatch == 1)
        #expect(r.aboutAnswered == 2 && r.aboutTotal == 3 && r.aboutKept == 1)
        #expect(r.rejected == 1)
        #expect(r.builtOn == ["P1", "F1 pontosan"])
        #expect(r.waiting == 1)
    }

    @Test func evidenceKeepsOnlyReadableLines() {
        let raw = ["observation-topic:hyp-0ff5921e", "observation-topic-key:calibration-pullover-target-training",
                   "exercise_set:92adccf9-36ac-4aad-a852-59fa8f7c85d2", "exercise:369a2f7e-6f0c-4b89-ab4c-e9fca4cfc2bf",
                   "Három héten át RIR 1 mellett túlteljesítetted a célt.", "  "]
        #expect(aHetedReadableEvidence(raw) == ["Három héten át RIR 1 mellett túlteljesítetted a célt."])
    }
}
