import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Terhelés page's weekly card (`mezo-r36n9.288.20`).
@MainActor
struct TerhelesWeekCardTests {
    private func brief(_ terheles: String) throws -> Brief {
        let json = #"""
        {"date":"2026-11-24","generatedAt":"2026-11-24T05:30:00Z","state":"good","nightsKnown":20,
         "metrics":[],"brief":[],"energy":{"hourly":[],"dipHour":null},"tonightTip":"t","nextMealTip":null,"conflict":null,\#(terheles)
         "day":{"sleep":null,"bedtimeTarget":null,"deepSleepWeek":[],"restingHrWeek":[],
           "steps":null,"stepsGoal":10000,"activeKcal":null,"session":null,"meals":[],
           "kcalSoFar":0,"kcalTarget":2400,"proteinG":0,"proteinTarget":150,"carbsG":0,"fatG":0,
           "checkins":[],"intention":{"creed":null,"foci":[]},"observations":[],
           "calendar":{"count":0,"busySlots":[]},"recovery":null}}
        """#
        return try Brief(json: Data(json.utf8))
    }

    private func content(_ kind: ScoreKind, _ terheles: String) throws -> ScoreDetailContent {
        ScoreDetailContent(kind: kind, brief: try brief(terheles), vitals: [:], vitalsUnavailable: true)
    }

    @Test(arguments: [("less", "A szokásosnál kevesebb"), ("usual", "A szokásos szinten"), ("more", "A szokásosnál több")])
    func saysTheWeekInWords(state: String, word: String) throws {
        let c = try content(.terheles, #""terheles":{"score":73,"state":"learning","personal":true,"week":{"percent":112,"state":"\#(state)"}},"#)
        #expect(c.week?.value == "112")
        #expect(c.week?.delta == word)
    }

    @Test func tooFewTrainingDaysSayWhatIsNeeded() throws {
        let c = try content(.terheles, #""terheles":{"score":73,"state":"learning","personal":false,"week":null},"#)
        #expect(c.week?.value == nil)
        #expect(c.week?.delta == nil)
        #expect(c.week?.note.contains("legalább 6 napon") == true)
    }

    @Test func onlyTheTerhelesPageHasIt() throws {
        #expect(try content(.alvas, #""terheles":{"score":73,"state":"learning"},"#).week == nil)
        #expect(try content(.terheles, "").week == nil)
        // an older server without the personal scale
        #expect(try content(.terheles, #""terheles":{"score":73,"state":"learning"},"#).week == nil)
    }

    @Test func aWalkIsOfferedOnlyWhereItCanHelp() throws {
        let low = try content(.terheles, #""terheles":{"score":10,"targetMin":15,"targetMax":35,"state":"under"},"#)
        let high = try content(.terheles, #""terheles":{"score":25,"targetMin":45,"targetMax":75,"state":"under"},"#)
        #expect(low.reading?.text.contains("séta") == true)
        #expect(high.reading?.text.contains("séta") == false)
    }
}
