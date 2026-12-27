import Foundation
import Testing
import BoopCore
@testable import Boop

// The Éves terv's words and the strip's week maths (mezo-r36n9.113): every number comes from the server's plan.
struct EvesTervKitTests {
    private func note(_ json: String) -> WireYearNote { try! JSONDecoder().decode(WireYearNote.self, from: Data(json.utf8)) }

    private func plan(overrun: Int = 0, consolidationWeeks: Int = 2, consWeeks: Int = 2, buffer: Int = 2,
                      warnings: String = "[]", focusCount: String = #"{"chest":2,"back":2,"shoulder":2,"biceps":1,"triceps":1,"quad":2,"ham":2,"glute":2,"calf":1}"#,
                      block2: String = "planned", currentWeek: String = "9", block2Meso: String = "null",
                      nextYearStart: String = "null") -> WireYearPlan {
        let json = """
        {"id":"p","status":"active","startDate":"2026-09-21","endDate":"2027-09-19","blockWeeks":6,"consolidationWeeks":\(consolidationWeeks),
         "emphasis":[],"currentWeek":\(currentWeek),"loadingBlocks":2,"bufferWeeks":\(buffer),"bufferStart":"2027-08-23","overrunWeeks":\(overrun),
         "blocks":[
          {"id":"b1","ordinal":1,"kind":"upper","focus":["biceps","back"],"weeks":6,"plannedStart":"2026-09-21","lastDay":"2026-11-01","status":"done","adopted":true,"canMoveEarlier":false,"skipConsequence":[]},
          {"id":"b2","ordinal":2,"kind":"lower","focus":["quad","glute"],"weeks":6,"plannedStart":"2026-11-02","lastDay":"2026-12-13","status":"\(block2)","mesocycleId":\(block2Meso),"currentWeek":3,"adopted":false,"canMoveEarlier":false,"skipConsequence":["glute"]},
          {"id":"c","ordinal":3,"kind":"consolidation","focus":[],"weeks":\(consWeeks),"plannedStart":"2027-09-06","lastDay":"2027-09-19","status":"planned","adopted":false,"canMoveEarlier":false,"skipConsequence":[]}],
         "relaxed":[],"warnings":\(warnings),"focusCount":\(focusCount),
         "next":{"blockId":"c","startsOn":"2027-09-06","reason":"last_week"},"nextYearStart":\(nextYearStart),
         "review":{"blocksDone":1,"blocksSkipped":0,"focused":["back"],"unfocused":["calf"]}}
        """
        return try! JSONDecoder().decode(WireYearPlan.self, from: Data(json.utf8))
    }

    @Test func stripHasFiftyTwoPlusOverrunColumns() {
        let weeks = evesStripWeeks(plan())
        #expect(weeks.count == 52)
        #expect(weeks[0].kind == .upper)
        #expect(weeks[5].light)          // the block's sixth week is light
        #expect(weeks[6].kind == .lower)
        #expect(weeks[12].kind == .empty) // nothing planned there in this fixture
        #expect(weeks[50].kind == .consolidation && weeks[51].kind == .consolidation)
        #expect(evesStripWeeks(plan(overrun: 3)).count == 55) // [RF 4]
    }

    @Test func skippedBlockTakesNoWeeks() {
        let weeks = evesStripWeeks(plan(block2: "skipped"))
        #expect(weeks[6].kind == .empty)
    }

    /// -tól/-től (and -ból/-ből) for every number 1…99, by how it ends when said aloud.
    @Test func suffixFollowsTheSpokenEndingForEveryNumber() {
        let onesTol: Set<Int> = [3, 6, 8]          // három, hat, nyolc
        let tensTol: Set<Int> = [2, 3, 6, 8]       // húsz, harminc, hatvan, nyolcvan
        for n in 1...99 {
            let ones = n % 10, tens = n / 10
            let back = ones == 0 ? tensTol.contains(tens) : onesTol.contains(ones)
            #expect(evesTolTol(n) == (back ? "tól" : "től"), "\(n)")
            #expect(evesBolBol(n) == (back ? "ból" : "ből"), "\(n)")
        }
        #expect(evesTolTol(10) == "től")
        #expect(evesTolTol(40) == "től")
        #expect(evesTolTol(60) == "tól")
        #expect(evesBolBol(80) == "ból")
        #expect(evesBolBol(90) == "ből")
    }


    @Test func datesReadTheHungarianWay() {
        #expect(evesDate("2026-09-21") == "szept. 21.")
    }

    @Test func articlesFollowTheSound() {
        #expect(evesNumArticle(1) == "az")
        #expect(evesNumArticle(5) == "az")
        #expect(evesNumArticle(52) == "az")
        #expect(evesNumArticle(8) == "a")
        #expect(evesNumArticle(10) == "a")
    }
}
