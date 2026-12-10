import Testing
@testable import Boop

struct SzakertokTextTests {
    @Test func testSzBol() {
        #expect(szBol(3) == "3-ból")
        #expect(szBol(5) == "5-ből")
        #expect(szBol(10) == "10-ből")
        #expect(szBol(20) == "20-ból")
        #expect(szBol(100) == "100-ból")
        #expect(szBol(12) == "12-ből")
        #expect(szBol(6) == "6-ból")
    }
}
