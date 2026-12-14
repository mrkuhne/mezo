import Testing
@testable import BoopCore

/// mezo-r36n9.458 D1: credits show with one decimal, Hungarian comma.
struct CreditFormatTests {
    @Test func tenthsReadWithOneDecimal() {
        #expect(creditText(124) == "12,4")
        #expect(creditText(0) == "0,0")
        #expect(creditText(-5) == "−0,5")
    }
}
