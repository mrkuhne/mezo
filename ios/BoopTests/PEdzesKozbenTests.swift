import Foundation
import Testing
import BoopCore
@testable import Boop

/// Átépítés 18 · Edzés közben (`mezo-r36n9.421.40`): the pure choices of the Porcelán player.
struct PEdzesKozbenTests {
    /// Owner 2026-12-21: after a set, an arrow and one sentence — no „1. szett · 13 × 8" and no second line that could
    /// contradict it (13 kg × 8 against a 12,5 × 8 plan read „A terv fölött · Pontosan annyi, amennyit a terv kért").
    @Test func oneSentencePerVerdict() {
        #expect(PKozben.verdictSentence(.above, record: nil) == "A tervezettnél jobban sikerült!")
        #expect(PKozben.verdictSentence(.onTarget, record: nil) == "Pont a terv szerint sikerült.")
        #expect(PKozben.verdictSentence(.below, record: nil) == "Ez most a tervezettnél kevesebb lett.")
        #expect(PKozben.verdictSentence(.record, record: "Hétfői rekord") == "Hétfői rekord!")
        #expect(PKozben.verdictSentence(.record, record: nil) == "Új rekord!")
    }
}
