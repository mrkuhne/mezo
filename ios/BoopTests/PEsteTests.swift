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

    @Test func stepOneSaysTheEnergyWhenThereIsOne() {
        #expect(PEsteText.questionsDone(energy: 6) == "Energia 6 · a kérdések megvannak")
        #expect(PEsteText.questionsDone(energy: nil) == "A kérdések megvannak")
    }

    /// The tick is drawn only: VoiceOver hears the step's number, its name and whether it is done.
    @Test func stepHeadIsSpokenWithItsState() {
        #expect(PEsteText.stepSpoken(2, "A nap célja", done: true, optional: false) == "2. lépés: A nap célja, kész")
        #expect(PEsteText.stepSpoken(3, "A nap mérlege", done: false, optional: false) == "3. lépés: A nap mérlege")
        #expect(PEsteText.stepSpoken(4, "Mesélj", done: false, optional: true) == "4. lépés: Mesélj, ha van kedved")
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
