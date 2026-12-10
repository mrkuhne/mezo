import Testing
@testable import Boop

/// Final review #2 (mezo-r36n9.340): VoiceOver must hear which end of the dial is which, and an unset balance.
struct CheckinDialTests {
    @Test func hintNamesBothEnds() {
        #expect(CheckinDial.anchorsHint(low: "Nagyon fáradt", high: "Egyáltalán nem") == "1: Nagyon fáradt, 10: Egyáltalán nem")
    }

    @Test func valueSaysWhenNothingIsChosen() {
        #expect(CheckinDial.spokenValue(7, chosen: true) == "7 a 10-ből")
        #expect(CheckinDial.spokenValue(5, chosen: false) == "még nincs megadva")
    }
}
