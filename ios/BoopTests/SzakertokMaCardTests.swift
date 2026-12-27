import Foundation
import Testing
import BoopCore
@testable import Boop

/// What the compact Szakértők card on Ma shows (mezo-r36n9.400).
struct SzakertokMaCardTests {
    private func card(_ kind: SzKind, answered: Bool = false, recent: [Bool]? = nil, day: Int? = nil) -> SzCardData {
        SzCardData(kind: kind, expertKey: "EDZO", answered: answered, dayIndex: day, totalDays: day == nil ? nil : 14, recent: recent)
    }

    @Test func spokenThreshold() {   // mezo-r36n9.457: VoiceOver reads the big number as words
        #expect(szSpokenThreshold("> 7", "óra alvás · heti átlag") == "több mint 7 óra alvás, heti átlag")
        #expect(szSpokenThreshold("< 6,5", "kg · heti átlag") == "kevesebb mint 6,5 kg, heti átlag")
        #expect(szSpokenThreshold(nil, nil) == "")
    }

}
