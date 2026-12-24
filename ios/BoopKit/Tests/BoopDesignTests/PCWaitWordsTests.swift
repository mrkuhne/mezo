import Testing
@testable import BoopDesign

/// What VoiceOver reads on the waiting tile (mezo-r36n9.526): what there is of what is needed, never a countdown.
@Suite struct PCWaitWordsTests {
    @Test func oneCount() {
        let s = PCWaitWords.spoken(title: "Heti terhelés", state: .collecting([PCWaitCount(have: 4, need: 6, unit: "edzésnap")]),
                                   sentence: "Hat edzésnap után össze tudom vetni a heteidet.")
        #expect(s == "Heti terhelés, még gyűjtöm. 4 megvan a 6 edzésnap közül. Hat edzésnap után össze tudom vetni a heteidet.")
    }

    @Test func twoCounts() {
        let s = PCWaitWords.spoken(title: "Alvás és étel", state: .collecting([
            PCWaitCount(have: 3, need: 5, unit: "rövid éjszaka"), PCWaitCount(have: 10, need: 10, unit: "többi éjszaka"),
        ]), sentence: nil)
        #expect(s == "Alvás és étel, még gyűjtöm. 3 megvan az 5 rövid éjszaka közül. 10 megvan a 10 többi éjszaka közül.")
    }

    @Test func noFinding() {
        let s = PCWaitWords.spoken(title: "Alvás és étel", state: .noFinding, sentence: "Figyelem tovább.")
        #expect(s == "Alvás és étel. Megnéztem, egyelőre nem látok összefüggést.")
    }

    @Test func neverACountdownOrADate() {
        let s = PCWaitWords.spoken(title: nil, state: .collecting([PCWaitCount(have: 2, need: 14, unit: "nap")]), sentence: nil)
        #expect(!s.contains("még 12"))
        #expect(!s.contains("múlva"))
    }

    @Test func aCountNeverShowsMoreThanItNeeds() {
        #expect(PCWaitCount(have: 9, need: 7, unit: "éjszaka").text == "7 / 7 éjszaka")
        #expect(PCWaitCount(have: 2, need: 9, unit: "").text == "2 / 9")
        #expect(PCWaitCount(have: 2, need: 9, unit: "").spoken == "2 megvan a 9 közül")
    }

    @Test func theArticleFollowsHowTheNumberIsSaid() {
        #expect([4, 6, 7, 10, 14, 21, 11, 15, 100].allSatisfy { PCWaitWords.article($0) == "a" })
        #expect([1, 5, 50, 55, 500, 1000, 5000].allSatisfy { PCWaitWords.article($0) == "az" })
    }
}
