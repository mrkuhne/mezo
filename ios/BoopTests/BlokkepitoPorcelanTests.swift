import Foundation
import Testing
import BoopCore
@testable import Boop

/// Átépítés 21 · Blokképítő (`mezo-r36n9.421.63`): the Porcelán builder shares the old one's model; these pin its words
/// and derived rows on the preview fixtures.
@MainActor struct BlokkepitoPorcelanTests {
    private func loaded() async -> BlockBuilderModel {
        let m = BlockBuilderModel(client: PlanPreview.client, debounce: .seconds(30), coverageHints: false)
        await m.load()
        return m
    }

    @Test func verdictsReadWithoutSigns() {
        #expect(PBlokkText.verdict(fit: "below", diff: -3) == "3 hiányzik")
        #expect(PBlokkText.verdict(fit: "above", diff: 2) == "2 túl sok")
        #expect(PBlokkText.verdict(fit: "inside", diff: 0) == "a sávban")
        #expect(PBlokkText.headline(outside: 0) == "Minden izom a sávjában")
        #expect(PBlokkText.headline(outside: 4) == "4 izom kilóg a sávjából")
        #expect(PBlokkText.reserve(0).word == "bukásig")
        #expect(PBlokkText.reserve(2).value == "2")
    }

    /// The week is named by when it comes; when no more of its letter is left, nothing is promised.
    @Test func theNumbersSayWhichWeekTheyStandFor() {
        #expect(PBlokkText.baseWeek(nil) == "az első héten")
        #expect(PBlokkText.baseWeek(nil, letter: .b, turn: .first) == "az első B\u{00A0}héten")
        #expect(PBlokkText.baseWeek(nil, letter: .b, turn: .now) == "ezen a héten")
        #expect(PBlokkText.baseWeek(nil, letter: .a, turn: .next) == "a következő A\u{00A0}héten")
        #expect(PBlokkText.baseWeek(nil, letter: .a, turn: .over) == "az\u{00A0}A\u{00A0}héten")
        #expect(PBlokkText.baseWeek(nil, letter: .b, turn: .over) == "a\u{00A0}B\u{00A0}héten")
        #expect(PBlokkText.movesTo("2027-01-11") == "Jan. 11-én, hétfőn indul, mert a váltott hetek hétfőn kezdődnek.")
    }

    /// In the light last week no loading week is left, so the server's peak is 0: the keret counts the week on screen
    /// instead, and promises neither a heavier week nor a full keret.
    @Test func theLightWeekCountsItselfInsteadOfAHeaviestWeekOfZero() throws {
        func light(_ path: String) throws -> WireEvaluation {
            try JSONDecoder().decode(WireEvaluation.self, from: Data("""
            {"deficit":false,"sportDays":[],"suggestedSportGroups":[],"muscles":[{"muscle":"back","tier":"grow","weeklySets":24,"fit":"inside","diff":0,"spread":[],"proposal":[],"proposalBlocked":false,
                         "band":{"low":10,"high":30,"limit":35,"sportAdjusted":false}},
                        {"muscle":"quad","tier":"grow","weeklySets":17,"fit":"inside","diff":0,"spread":[],"proposal":[],"proposalBlocked":false,
                         "band":{"low":10,"high":30,"limit":35,"sportAdjusted":false}}],
             "days":[],"path":\(path),"budget":{"capacitySets":120,"usedSets":0,"emphasizeCount":0,"emphasizeMax":2,"raiseCost":{"back":0,"quad":0}}}
            """.utf8))
        }
        func budget(_ e: WireEvaluation, _ path: [WirePathWeek], _ letter: BlockWeek?) throws -> PlanBudget {
            try #require(PlanBudget(e.budget, evaluation: e, tier: { _ in .grow }, minutes: 75, days: 5, path: path, letter: letter))
        }
        let a = try light(#"[{"week":7,"phase":"Deload","total":41,"muscles":{"back":24,"quad":17}}]"#)
        for letter in [BlockWeek.a, nil] {
            let b = try budget(a, a.path, letter)
            #expect(b.used == 41 && !b.full && !b.over, "the path's first week is the one on screen: no second number beside it")
        }
        // B has no week of its own left, so its path is empty: its own days' sets stand there.
        let b = try budget(a, [], .b)
        #expect(b.used == 41 && !b.full)
    }

    /// Seven columns with two words spanning them grew wider than the card on the large phone.
    @Test func theWeeksFillTheirWidthAndNeverMore() {
        let column = PBlokkColumns.column(346, count: 7, spacing: 6)
        #expect(abs(column * 7 + 6 * 6 - 346) < 0.01)
        #expect(PBlokkColumns.span(0, count: 7) == (0, 2))
        #expect(PBlokkColumns.span(2, count: 7) == (4, 2))
        #expect(PBlokkColumns.span(3, count: 7) == (6, 1), "the light week stands alone")
        #expect(PBlokkColumns.column(10, count: 9, spacing: 6) == 0)
    }

    /// What the page lists before „Igazítsd a sávba" is exactly what the button then does.
    @Test func listedChangesAreTheOnesApplied() async throws {
        let m = await loaded()
        let before = try #require(m.draft)
        let changes = m.outside.flatMap { PBlokkText.changes(m, muscle: $0.muscle) }
        try #require(!changes.isEmpty, "the fixture has a muscle outside its band")
        m.applyAllProposals()
        let after = try #require(m.draft)
        let moved = zip(before.days.flatMap(\.exercises), after.days.flatMap(\.exercises)).filter { $0.sets != $1.sets }
        #expect(changes.reduce(0) { $0 + $1.delta } == moved.reduce(0) { $0 + $1.1.sets - $1.0.sets })
        #expect(Set(changes.map(\.exercise)) == Set(moved.map(\.0.name)))
    }

    @Test func aDaysSplitCountsOnlyTheCountedSets() async throws {
        let m = await loaded()
        let day = try #require(m.draft?.days.first { !$0.exercises.isEmpty })
        let split = PBlokkText.split(day)
        #expect(split.reduce(0) { $0 + $1.sets } == day.exercises.filter(\.counts).reduce(0) { $0 + $1.sets })
        #expect(split.map(\.sets) == split.map(\.sets).sorted(by: >))
    }

    /// The seven-day row of a muscle adds up to its weekly sets, keyed by weekday.
    @Test func theWeekRowAddsUp() async throws {
        let m = await loaded()
        let draft = try #require(m.draft)
        for muscle in m.bandedMuscles {
            let row = PBlokkText.byWeekday(muscle, days: draft.days)
            #expect(row.values.reduce(0, +) == muscle.spread.reduce(0) { $0 + $1.sets })
            #expect(row.keys.allSatisfy { (0..<7).contains($0) })
        }
    }

    /// A muscle's sheet lists every exercise of that muscle and no other, on the day it stands on.
    @Test func aMusclesSheetListsItsOwnExercises() async throws {
        let m = await loaded()
        let days = try #require(m.draft?.days)
        for muscle in m.bandedMuscles.map(\.muscle) {
            let listed = PBlokkText.trained(days, muscle: muscle).flatMap { t in t.rows.map { days[t.day].exercises[$0] } }
            #expect(listed.allSatisfy { $0.muscle == muscle })
            #expect(listed.count == days.flatMap(\.exercises).filter { $0.muscle == muscle }.count)
            // The counted sets add up to the number over the band, for the first week.
            #expect(listed.filter(\.counts).reduce(0) { $0 + $1.sets } == m.muscle(muscle)?.weeklySets)
        }
    }

    @Test func aRowTakenOffRemembersItsPlace() async throws {
        let m = await loaded()
        let ui = DayEditUI()
        let day = try #require(m.draft?.days.firstIndex { $0.exercises.count > 1 })
        let row = try #require(m.draft?.days[day].exercises[1])
        ui.remove(row.id, from: m)
        #expect(m.draft?.locate(row.id) == nil)
        #expect(ui.deleted?.row.id == row.id && ui.deleted?.day == day && ui.deleted?.index == 1)
    }

    @Test func visibleWordsNeverSayTheOldNames() {
        let words = [PBlokkText.proposalRule, PBlokkText.proposalLocked, PBlokkText.proposalNeedsNew]
            + [MuscleTier.emphasize, .grow, .maintain].map { PBlokkText.bandReason(tier: $0, low: 8, high: 14, sport: true) }
        for w in words { #expect(!w.contains("Boop") && !w.contains("Mezo") && !w.contains("—")) }
    }

    /// The drawer's advice is „Igazítsd a sávba" for this one row: the same row, the same number.
    @Test func theAdviceAgreesWithTheProposal() async throws {
        let m = await loaded()
        let draft = try #require(m.draft)
        var asked = 0
        for change in m.outside.flatMap({ $0.proposal ?? [] }) {
            let row = draft.days[change.dayIndex].exercises[change.exerciseIndex]
            let c = try #require(m.advisorContext(row.id))
            #expect(PlanAdvisor.advice(c).sets == row.sets + c.proposed)
            asked += 1
        }
        #expect(asked > 0)
        #expect(m.advisorContext("nincs") == nil)
    }

    @Test func theRepRangeStepsToItsNeighbours() {
        #expect(PBlokkText.neighbour(min: 6, max: 8, up: true).map { [$0.min, $0.max] } == [6, 10])
        #expect(PBlokkText.neighbour(min: 6, max: 8, up: false).map { [$0.min, $0.max] } == [5, 8])
        #expect(PBlokkText.neighbour(min: 3, max: 5, up: false) == nil)
        #expect(PBlokkText.neighbour(min: 20, max: 30, up: true) == nil)
    }
}
