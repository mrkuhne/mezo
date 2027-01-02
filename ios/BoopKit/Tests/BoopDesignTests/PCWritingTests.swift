import Testing
@testable import BoopDesign

/// Where the writing sign stands in its turn (`mezo-r36n9.634`).
struct PCWritingTests {
    @Test func standingStillItIsTheWholeMarkAndFullLines() {
        let mark = PCWriting.markPlace(nil)
        #expect(mark.tail == 0 && mark.lead == 5)
        for i in 0..<3 {
            let line = PCWriting.linePlace(i, nil)
            #expect(line.written == 1 && line.shown == 1)
        }
    }

    @Test func theMarkIsWrittenStandsWholeAndLeavesTheWayItCame() {
        #expect(PCWriting.markPlace(0).lead == 0)
        let growing = PCWriting.markPlace(0.22)
        #expect(growing.tail == 0 && growing.lead > 0 && growing.lead < 5)
        let whole = PCWriting.markPlace(0.52)
        #expect(whole.tail == 0 && whole.lead == 5)
        let leaving = PCWriting.markPlace(0.77)
        #expect(leaving.tail > 0 && leaving.tail < 5 && leaving.lead == 5)
        #expect(PCWriting.markPlace(0.97).tail == 5)
    }

    @Test func theLinesAreWrittenOneAfterTheOtherAndFadeTogether() {
        let early = (0..<3).map { PCWriting.linePlace($0, 0.25).written }
        #expect(early[0] > early[1] && early[1] > early[2])
        #expect((0..<3).allSatisfy { PCWriting.linePlace($0, 0.7).written == 1 && PCWriting.linePlace($0, 0.7).shown == 1 })
        #expect((0..<3).allSatisfy { PCWriting.linePlace($0, 0.96).shown == 0 })
    }

    @Test func easeStaysBetweenItsEnds() {
        #expect(PCWriting.ease(-1, from: 0, to: 1) == 0 && PCWriting.ease(2, from: 0, to: 1) == 1)
        #expect(PCWriting.ease(0.5, from: 0, to: 1) == 0.5)
    }
}
