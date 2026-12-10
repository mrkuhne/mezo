import Testing
@testable import Boop

/// The Test tab's three scenes (mezo-r36n9.342).
struct TestScenesModelTests {
    @Test func sceneOrder() { #expect(TestScene.allCases == [.sleep, .weight, .body]) }

    @Test func missingDataOffersWizard() {
        let m = testBodyScene(baseKcal: 2183, targetKcal: 2049, learned: true, hasGoal: true, missing: 2, needMin: 486, ageText: nil)
        #expect(m.wizard)
        #expect(m.primaryLabel == "Kitöltöm lépésről lépésre")
        #expect(m.footnote == "alvásigény 8 ó 6 p · 2 adat hiányzik")
    }

    @Test func completeDataOffersOpen() {
        let m = testBodyScene(baseKcal: 2183, targetKcal: 2049, learned: true, hasGoal: true, missing: 0, needMin: nil, ageText: nil)
        #expect(!m.wizard)
        #expect(m.primaryLabel == "Megnyitom")
        #expect(m.sourceLine == "Tanult alap · mai keret \(tdKcal(2049)) kcal")
        #expect(m.footnote == nil)
    }

    @Test func emptyStateTexts() {
        let m = testBodyScene(baseKcal: nil, targetKcal: nil, learned: false, hasGoal: false, missing: 0, needMin: nil, ageText: nil)
        #expect(m.base == "–")
        #expect(m.sourceLine == nil)
        #expect(m.footnote == "Még nincs célod")
    }

    @Test func formulaSourceAndOfflineAge() {
        let m = testBodyScene(baseKcal: 2000, targetKcal: 1800, learned: false, hasGoal: true, missing: 0, needMin: nil,
                              ageText: "2 órája frissült")
        #expect(m.sourceLine?.hasPrefix("Képlet szerint") == true)
        #expect(m.footnote == "2 órája frissült")
    }
}
