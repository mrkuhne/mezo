import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Below the Mai hero (Task 12): path mapping, observation swipes, the session move words, the tiles' null rule.
struct OrbPathCardsTests {

    // MARK: PathStep → PathStation

    @Test func pathStepsMapOneToOneOntoKitStations() {
        let steps = [
            PathStep(id: "now", time: "08:40", glyph: "sun-ink", title: "Most", sub: "", done: false, isNow: true),
            PathStep(id: "session", time: "17:30", glyph: "dumbbell-ink", title: "Vállak és hát", sub: "60 perc · 4 gyakorlat",
                     done: false, isNow: false, opens: true),
            PathStep(id: "wake", time: "06:17", glyph: "sun-ink", title: "Ébredés", sub: "", done: true, isNow: false),
        ]
        let stations = pathStations(steps)
        #expect(stations.count == 3)
        for (st, step) in zip(stations, steps) {
            #expect(st.id == step.id)
            #expect(st.time == step.time)
            #expect(st.glyph == step.glyph)
            #expect(st.title == step.title)
            #expect(st.sub == step.sub)
            #expect(st.done == step.done)
            #expect(st.isNow == step.isNow)
            #expect(st.opens == step.opens)
        }
    }

    // MARK: Observation swipes

    @Test func swipeRightPastTheThresholdConfirmsLeftRejects() {
        #expect(swipeDecision(140) == true)
        #expect(swipeDecision(-140) == false)
        #expect(swipeDecision(111) == true)
        #expect(swipeDecision(-111) == false)
    }

    @Test func aShortDragDecidesNothing() {
        #expect(swipeDecision(0) == nil)
        #expect(swipeDecision(60) == nil)
        #expect(swipeDecision(-110) == nil)
        #expect(swipeDecision(110) == nil)
    }

    @Test func theDragLabelFollowsTheDirection() {
        #expect(swipeLabel(80) == "IGAZ")
        #expect(swipeLabel(-80) == "NEM RÓLAM SZÓL")
        #expect(swipeLabel(10) == nil)
    }

    // MARK: Session move words

    @Test func timeSuffixFollowsHowTheTimeIsSaid() {
        #expect(timeSuffix("18:30") == "ra")     // harminc
        #expect(timeSuffix("18:00") == "ra")     // tizennyolc óra
        #expect(timeSuffix("18:15") == "re")     // tizenöt
        #expect(timeSuffix("18:45") == "re")     // negyvenöt
        #expect(timeSuffix("19:20") == "ra")     // húsz
        #expect(timeSuffix("19:40") == "re")     // negyven
        #expect(timeSuffix("19:10") == "re")     // tíz
        #expect(timeSuffix("19:50") == "re")     // ötven
        #expect(timeSuffix("19:33") == "ra")     // harminchárom
        #expect(timeSuffix("19:36") == "ra")     // harminchat
        #expect(timeSuffix("19:38") == "ra")     // harmincnyolc
        #expect(timeSuffix("19:37") == "re")     // harminchét
    }

    @Test func theMoveButtonAndToastSayTheTime() {
        #expect(moveButtonTitle("18:30") == "Áttolom 18:30-ra")
        #expect(movedToast("18:30") == "Áttettem 18:30-ra")
        #expect(movedToast("18:45") == "Áttettem 18:45-re")
        #expect(undoneToast("17:30") == "Visszatettem 17:30-ra")
    }

    @Test func aFailedMoveSaysWhyASuccessfulOneSaysNothingExtra() {
        #expect(moveProblemToast(nil) == nil)
        #expect(moveProblemToast(.noSession) == "Ma nincs edzés, amit áttehetnék")
        #expect(moveProblemToast(.offline) == "Most nem érem el a szervert, próbáld újra")
        #expect(moveProblemToast(.server) == "Most nem sikerült áttenni")
    }

    // MARK: Fix round 1

    private let lines = [Brief.Line(text: "Nyugodt napnak nézel elébe.", link: .sleep),
                         Brief.Line(text: "A nyugalmi pulzusod rendben.", link: .heart),
                         Brief.Line(text: "Ma edzés van.", link: nil)]

    /// The read-aloud left on 2026-11-16, so there is no voice to be in step with any more — but the card still
    /// joins the brief's lines into one paragraph with exactly one space at each seam, and that is what broke
    /// before ("elébe.A").
    @Test func boopSaysCardJoinsTheLinesWithOneSpaceAtEachSeam() {
        let text = String(boopSaysText(lines, revealed: nil).characters)
        #expect(text == "Nyugodt napnak nézel elébe. A nyugalmi pulzusod rendben. Ma edzés van.")
        #expect(!text.contains("  "))
    }

    @Test func aPrefixOfTheCardIsAPrefixOfTheWholeText() {
        let whole = String(boopSaysText(lines, revealed: nil).characters)
        for (i, ch) in whole.enumerated() where ch == " " {
            #expect(String(boopSaysText(lines, revealed: i).characters) == String(whole.prefix(i)))
        }
    }

    @Test func aCardInFlightCannotBeDecidedTwice() {
        var gate = DecideGate()
        let first = gate.begin("a"), again = gate.begin("a"), other = gate.begin("b")
        gate.end("a")
        let afterEnd = gate.begin("a")
        #expect(first && !again && other && afterEnd)
    }
}
