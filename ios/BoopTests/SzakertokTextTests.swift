import Testing
import BoopCore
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

    @Test func testDotsAccessibilityLabel() {
        let days: [SzDayState] = [.done, .done, .done, .done, .done, .missed] + Array(repeating: .future, count: 8)
        #expect(szDaysLabel(days) == "14 napból 5 kész, 1 kihagyva")
        let waiting: [SzDayState] = [.done, .pending] + Array(repeating: .future, count: 12)
        #expect(szDaysLabel(waiting) == "14 napból 1 kész, 0 kihagyva, a 2. nap válaszra vár")
    }

    @Test func testHoursUseDecimalComma() {
        #expect(szHours(7.5) == "7,5")
        #expect(szHours(7) == "7,0")
    }

    @Test func testRecordAccessibilityLabel() {
        #expect(szRecordLabel([true, true, false, true, true]) == "az utolsó 5 jóslatból 4 bejött")
        #expect(szSentence(szRecordLabel([true, false])) == "Az utolsó 2 jóslatból 1 bejött")
        #expect(szRecordLine([true, true, false, true, true]) == "az utolsó 5-ből 4")
        #expect(szRecordLine([true, false, true]) == "az utolsó 3-ból 2")
    }
}
