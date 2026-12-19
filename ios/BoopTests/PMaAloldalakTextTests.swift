import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán Ma sub-pages' words (Ma aloldalai, `mezo-r36n9.421.12`): the score page, its explainer and the review of
/// yesterday keep today's meaning with Atlas's name. Invented values only.
@Suite struct PMaAloldalakTextTests {
    @Test func theOldDefaultReadingTitleIsDroppedARealHeadlineStays() {
        #expect(PScoreText.readingTitle("Boop olvasata") == nil)
        #expect(PScoreText.readingTitle("  ") == nil)
        #expect(PScoreText.readingTitle("Kipihent vagy") == "Kipihent vagy")
    }

    @Test func theExplainerKeepsEveryWordInShortParagraphs() {
        for kind in [ScoreKind.regeneracio, .alvas, .terheles] {
            let text = ScoreInfoSheet.text(kind)
            let parts = PScoreInfoSheet.paragraphs(text)
            #expect(!parts.isEmpty)
            #expect(parts.joined(separator: " ") == text, "\(kind)")
            #expect(parts.allSatisfy { !$0.contains("Boop") && !$0.contains("Mezo") })
        }
        let regen = PScoreInfoSheet.paragraphs(ScoreInfoSheet.text(.regeneracio))
        #expect(regen.last == "Tájékoztatás, nem orvosi vélemény.")
        #expect(regen.count >= 3)
    }

    @Test func theReviewHeadSaysTheDayOnce() {
        let y = PNapErtekelesText.head("Tegnap · péntek · dec. 18.")
        #expect(y.title == "Atlas a tegnapodról")
        #expect(y.eyebrow == "péntek · dec. 18.")
        let older = PNapErtekelesText.head("szerda · dec. 16.")
        #expect(older.eyebrow == "szerda · dec. 16.")
    }

    @Test func theFirstTextKeepsItsOldLabelForVoiceOver() {
        let both = DayReview(DayReviewWire(date: "2026-12-18", state: "scored", narrative: ["Megvolt az edzés.", "Feküdj le időben."]))!
        #expect(PNapErtekelesText.goodLabel(both) == "Ami jól ment")
        let one = DayReview(DayReviewWire(date: "2026-12-18", state: "scored", narrative: ["Nyugodt nap volt."]))!
        #expect(PNapErtekelesText.goodLabel(one) == "A napod")
    }

    @Test func theScoresKeepTheirOwnHue() {
        #expect(ScoreKind.regeneracio.pcHue == .recovery)
        #expect(ScoreKind.terheles.pcHue == .load)
        #expect(ScoreKind.alvas.pcHue == .sleep)
    }
}
