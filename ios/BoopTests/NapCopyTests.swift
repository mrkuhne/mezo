import Testing
import BoopCore
@testable import Boop

struct NapCopyTests {
    /// One night is enough for a score now: no „n/14" and no „pontszámot még nem adok" (`mezo-r36n9.288.21`).
    @Test func learningPromisesAScoreNotACounter() {
        let c = napCopy(.learning(nights: 9))
        #expect(c.orb == "9")
        #expect(!(c.orb + c.sentence).contains("14"))
        #expect(c.sentence.contains("kapsz pontszámot"))
        #expect(c.action == nil)
    }
    @Test func onlyNotConnectedAndOfflineHaveAnAction() {
        #expect(napCopy(.notConnected).action == "Összekötöm")
        #expect(napCopy(.offline).action == "Újra próbálom")
        #expect(napCopy(.ready).action == nil)
    }
    @Test func copyIsBoopNeverMezo() {
        for s in [NapEmptyState.notConnected, .syncing(progress: 0.5), .learning(nights: 3), .noCalendar, .offline, .ready] {
            let c = napCopy(s)
            #expect(!(c.title + c.sentence + c.caps).contains("Mezo"))
        }
    }
    @Test func failedSyncOffersARetry() {
        let c = napCopy(.syncFailed)
        #expect(c.title == "Nem sikerült frissíteni")
        #expect(c.action == "Újra próbálom")
    }
}
