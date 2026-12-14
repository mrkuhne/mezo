import Testing
@testable import BoopCore

/// mezo-r36n9.458 D1: credits show with one decimal, Hungarian comma.
struct CreditFormatTests {
    @Test func tenthsReadWithOneDecimal() {
        #expect(creditText(124) == "12,4")
        #expect(creditText(0) == "0,0")
        #expect(creditText(-5) == "−0,5")
    }

    @Test func renewalDayReadsInHungarian() {
        #expect(creditDay("2027-01-14") == "jan. 14-én")
        #expect(creditDay("2026-12-01") == "dec. 1-jén")
        #expect(creditDay("2026-03-20") == "márc. 20-án")
        #expect(creditDay("rossz") == nil)
    }
}
