import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán evening close (row 10, mezo-r36n9.421.33): the words the face builds from the flow's state. Invented values.
@MainActor
struct PEsteTests {
    @Test func overlineFollowsTheState() {
        #expect(PEsteText.overline(closedLabel: nil, catchUpDay: nil) == "ESTI ZÁRÁS · EGY PERC")
        #expect(PEsteText.overline(closedLabel: nil, catchUpDay: "Tegnap") == "PÓTLÁS · TEGNAP")
        #expect(PEsteText.overline(closedLabel: "LEZÁRVA · 21:33", catchUpDay: "Tegnap") == "LEZÁRVA · 21:33")
    }

    @Test func questionsLabelIsTheOldOne() {
        #expect(PEsteText.questionsLabel(catchUp: false, clock: "21:04") == "ESTE · 21:04")
        #expect(PEsteText.questionsLabel(catchUp: true, clock: "21:04") == "PÓTLÁS · ESTE")
    }

    /// The wizard: the goal's page only when Ma has a goal; the overline names the page, and the day on a catch-up.
    @Test func wizardPagesFollowTheGoal() {
        #expect(PEsteText.pages(hasGoal: true) == [.goal, .rate])
        #expect(PEsteText.pages(hasGoal: false) == [.rate])
        #expect(PEsteText.pageOverline(.goal, catchUpDay: nil) == "A NAP CÉLJA")
        #expect(PEsteText.pageOverline(.rate, catchUpDay: "Tegnap") == "PÓTLÁS · TEGNAP · A NAP MÉRLEGE")
        #expect(PEsteText.pageSpoken(index: 0, count: 2) == "1. lépés a 2-ből")
    }

    /// 1–5 on the screen, 1–10 in the close: each rating keeps its old 1–5 `dayRating`, and an old close's 7 shows as 4.
    @Test func ratingRidesOnTheStoredBalance() {
        #expect((1...5).map(PEsteText.balance(forRating:)) == [2, 4, 6, 8, 10])
        for r in 1...5 { #expect(PEsteText.rating(forBalance: PEsteText.balance(forRating: r)) == r) }
        #expect(PEsteText.rating(forBalance: 7) == 4)
        #expect(PEsteText.rating(forBalance: 1) == 1)
        #expect(PEsteText.rating(forBalance: nil) == nil)
        #expect(PEsteText.ratingSpoken(1) == "1 az 5-ből, nagyon rossz")
        #expect(PEsteText.ratingSpoken(3) == "3 az 5-ből")
        #expect(PEsteText.ratingSpoken(5) == "5 az 5-ből, nagyon jó")
    }

    /// The closed day: the balance on the 1–5 scale; Atlas's goals are listed under the rows, so their count row goes.
    @Test func closedRowsShowTheRatingAndListTheGoals() {
        let goals = [PlanGoalPayload(id: "protein", title: "150 g fehérje", result: "152 g", met: true),
                     PlanGoalPayload(id: "steps", title: "8 000 lépés", result: "", met: false)]
        var close = LedgerClose(id: UUID(), capturedAt: Date(timeIntervalSince1970: 0), eveningEnergy: 6, dayRating: 4,
                                goalText: "Ügyfélprezentáció", goalOutcome: "partial", planGoals: goals, dayBalance: 8)
        #expect(PEsteText.closedRows(for: close).map(\.label) == ["A nap mérlege", "A nap célja", "Energia este"])
        #expect(PEsteText.closedRows(for: close)[0].value == "4 / 5")
        close.planGoals = nil
        close.dayBalance = nil
        #expect(PEsteText.closedRows(for: close)[0].value == PNaploEvening.rows(for: close)[0].value)
    }

    /// Offline the note says it already: the pill is not shown twice.
    @Test func offlinePillGivesWayToTheNote() {
        #expect(PEsteText.noteSaysOffline(EsteFlow.offlineLine))
        #expect(!PEsteText.noteSaysOffline(EsteFlow.waitingLine))
    }

    /// Atlas's own goals keep the old right side: the data's result, „még előtted" while open, else nothing.
    @Test func atlasGoalsKeepTheOldResult() {
        let met = PlanGoalPayload(id: "protein", title: "150 g fehérje", result: "152 g", met: true)
        let open = PlanGoalPayload(id: "bedtime", title: "Lefekvés 22:30", result: "", met: nil)
        let missed = PlanGoalPayload(id: "steps", title: "8 000 lépés", result: "", met: false)
        #expect(PEsteText.goalResult(met) == "152 g")
        #expect(PEsteText.goalResult(open) == "még előtted")
        #expect(PEsteText.goalResult(missed) == "")
        #expect(PEsteText.goalSpoken(met) == "150 g fehérje, teljesült, 152 g")
        #expect(PEsteText.goalSpoken(open) == "Lefekvés 22:30, még előtted")
        #expect(PEsteText.goalSpoken(missed) == "8 000 lépés, nem teljesült")
    }
}
