import Foundation
import Testing
@testable import BoopCore

struct QuestionFlowTests {
    private func flow(_ slot: String = "14:00", start: [String: Int] = [:]) -> QuestionFlow {
        QuestionFlow(questions: CheckInQuestions.questions(slot: slot, today: nil, lastForSlot: nil), startValues: start)
    }

    @Test func startValueFromToday() {
        let f = flow(start: ["energy": 7])
        #expect(f.current?.key == "energy" && f.value == 7)
    }

    @Test func backRestoresPreviousAnswer() {
        var f = flow()
        f.setValue(8); f.next()          // energy 8
        f.setValue(3)                    // mood moved, not confirmed
        f.back()
        #expect(f.current?.key == "energy" && f.value == 8)
        f.next()
        #expect(f.current?.key == "mood" && f.value == 3)
    }

    @Test func backAfterPainNoShowsGate() {
        var f = flow()
        while f.current?.key != "pain" { f.next() }
        #expect(f.showsPainGate)
        f.painYesTapped(); f.setValue(6)
        f.back(); f.next()               // came back to pain: the unconfirmed "Igen" + 6 kept
        #expect(!f.showsPainGate && f.value == 6)
        let last = f.painNo()
        #expect(last)                    // pain is the last 14:00 item
        #expect(f.pain == false && f.painIntensity == nil)
    }

    @Test func painYesNoRegionSavesIntensity() {
        var f = flow()
        while f.current?.key != "pain" { f.next() }
        f.painYesTapped(); f.setValue(4); f.next()
        #expect(f.pain == true && f.painIntensity == 4 && f.painRegions.isEmpty)
        #expect(f.values["pain"] == nil)
    }

    @Test func cravingChipsKept() {
        var f = flow()
        while f.current?.key != "craving" { f.next() }
        f.togglePick("SOS"); f.togglePick("EDES"); f.togglePick("SOS")
        f.setValue(7); f.next(); f.back()
        #expect(f.picked == ["EDES"] && f.value == 7)
        #expect(f.cravingKinds == ["EDES"] && f.values["craving"] == 7)
    }

    @Test func skipMarksSkippedNoValue() {
        var f = flow()
        f.skip()
        #expect(f.answers["energy"]?.skipped == true && f.values["energy"] == nil && f.askedItems == ["energy"])
    }

    @Test func quickExitFromSecondOnly() {
        var f = flow()
        #expect(!f.canQuickExit && !f.canGoBack)
        f.next()
        #expect(f.canQuickExit && f.canGoBack)
        #expect(f.askedItems == ["energy"])   // not reached = not asked
    }
}
