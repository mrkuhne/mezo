import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 26 · Heti tanulás (`mezo-r36n9.421.34`): the pure choices of the Porcelán page.
@MainActor struct PHetiTanulasTests {
    /// Owner 2026-12-21, „mehet a lila": the page wears Test's violet.
    @Test func wearsTestViolet() {
        #expect(PHT.tab == .test)
    }

    /// The reason rows carry the classic page's words; met / not met follow the card's minimums.
    @Test func whyRowsFollowTheExplanation() {
        let x = TDExplanation(weekStart: "2026-12-07", usableDays: 4, weighInDays: 1, unloggedDays: 2,
                              excludedDays: [TDExcludedDay(date: "2026-12-08")],
                              waterEvents: [TDWaterEvent(date: "2026-12-09", kg: 0.8)])
        let card = TDWeeklyCard(weekStart: "2026-12-07", weekEnd: "2026-12-13", minUsableDays: 4, minWeighInDays: 2)
        let why = PHTWhy(x, card: card)
        #expect(why.rows.map(\.title) == ["Jó napok", "Mérések", "Kihagyott napok", "Víz-ingadozás"])
        #expect(why.rows[0] == .init(symbol: "calendar", title: "Jó napok", line: "4 volt, 4 kell", ok: true))
        #expect(why.rows[1] == .init(symbol: "scalemass.fill", title: "Mérések", line: "1 volt, 2 kell", ok: false))
        #expect(why.rows[2].line == "3 nap nem számított: üres vagy szokatlanul kevés volt")
        #expect(why.rows[2].ok == nil)
        #expect(why.rows[3].line.hasSuffix(": +0,8 kg, ezt kiszűrtem"))
        #expect(why.method.hasPrefix("A felírt evésedet összevetettem"))
    }

    /// Without a card the minimums are the server's defaults (4 good days, 2 weigh-ins); a clean week has only two rows.
    @Test func whyDefaultsWithoutCard() {
        let why = PHTWhy(TDExplanation(weekStart: "2026-12-07", usableDays: 5, weighInDays: 2), card: nil)
        #expect(why.rows.map(\.line) == ["5 volt, 4 kell", "2 volt, 2 kell"])
        #expect(why.rows.allSatisfy { $0.ok == true })
    }

    /// Status colours: a week that moved or held the base in the page's hue, a held-back one warm, learning quiet.
    @Test func statusHue() {
        #expect(PHT.statusHue("updated", page: .lavender) == .lavender)
        #expect(PHT.statusHue("stable", page: .lavender) == .lavender)
        #expect(PHT.statusHue("holding", page: .lavender) == .food)
        #expect(PHT.statusHue("learning", page: .lavender) == .neutral)
    }
}
