import Testing
import BoopCore
import BoopDesign
@testable import Boop

struct MaiCopyTests {
    private func copy(_ key: MetricKey, score: Int? = 74, display: String = "74", caption: String? = "jó formában",
                      learning: Bool = false) -> MaiCopy {
        maiCopy(key: key, score: score, display: display, caption: caption, headline: "Elég jó reggel",
                sentence: "Az edzésnapot bírni fogod.", learning: learning)
    }

    @Test func metricKeyAndHueBridgeBothWaysForAllFive() {
        let pairs: [(MetricKey, Hue)] = [(.forma, .forma), (.alvas, .alvas), (.mozgas, .mozgas), (.fuel, .fuel), (.pulzus, .pulzus)]
        for (k, h) in pairs {
            #expect(hue(for: k) == h)
            #expect(metricKey(for: h) == k)
        }
        // Pénz, Levél and Súly are colour worlds without a metric, so the bridge covers `Hue.metrics`, not every case.
        #expect(MetricKey.allCases.map { hue(for: $0) } == Hue.metrics)
        #expect(Hue.allCases.count == Hue.metrics.count + 5)   // + Pénz, Levél, Súly, Évad, Sport
        #expect(metricKey(for: .suly) == .forma)
    }

    @Test func firstMetricIsCalledForma() {
        #expect(hue(for: .forma).name == "Forma")
        #expect(copy(.forma).caps == "FORMA")
        #expect(copy(.forma).name == "Forma")
    }

    @Test func nullScoreShowsDashNeverZero() {
        let c = copy(.fuel, score: nil, display: "0", caption: nil)
        #expect(c.orbDisplay == "–")
        #expect(c.miniValue == "–")
        #expect(c.score == nil)
        #expect(!c.orbDisplay.contains("0"))
    }

    @Test func learningHidesTheScoreAndSaysSo() {
        let c = copy(.forma, learning: true)
        #expect(c.score == nil)
        #expect(c.orbDisplay == "–")
        #expect(c.orbCaption == "nincs mai adat")
    }

    /// `mezo-r36n9.152`: "learning" is about Forma alone — the four other areas keep the score the server sent.
    @Test func learningKeepsTheOtherFourScores() {
        for key in [MetricKey.alvas, .mozgas, .fuel, .pulzus] {
            let c = copy(key, learning: true)
            #expect(c.score == 74)
            #expect(c.miniValue == "74")
            #expect(c.orbDisplay == "74")
            #expect(c.orbCaption == "jó formában")
        }
    }

    @Test func scoredMetricShowsItsDisplayInTheHeroAndTheScoreInTheMiniOrb() {
        let alvas = copy(.alvas, score: 78, display: "7ó 12p", caption: "mély 1ó 28p")
        #expect(alvas.orbDisplay == "7ó 12p")
        #expect(alvas.miniValue == "78")
        // Pulzus shows bpm in both orbs
        let pulzus = copy(.pulzus, score: 66, display: "57", caption: "nyugalmi")
        #expect(pulzus.orbDisplay == "57")
        #expect(pulzus.miniValue == "57")
    }

    @Test func s4ActionsSayHamarosan() {
        #expect(soonToast("Kitöltöm") == "Kitöltöm · hamarosan")
    }

}
