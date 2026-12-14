import Foundation
import Testing
import BoopCore
@testable import Boop

/// What the compact Szakértők card on Ma shows (mezo-r36n9.400).
struct SzakertokMaCardTests {
    private func card(_ kind: SzKind, answered: Bool = false, recent: [Bool]? = nil, day: Int? = nil) -> SzCardData {
        SzCardData(kind: kind, expertKey: "EDZO", answered: answered, dayIndex: day, totalDays: day == nil ? nil : 14, recent: recent)
    }

    @Test func tickLeadsOverEverything() {
        let d = SzMaDigest([card(.confirm), card(.predictionNew), card(.tick, day: 6), card(.experimentOffer)])
        #expect(d.lead?.kind == .tick)
        #expect(d.experiment?.dayIndex == 6)
        #expect(d.more == 3)
    }

    @Test func weeklyLeads() {   // mezo-r36n9.457: Boop's weekly block opens the card on the weekly day
        let d = SzMaDigest([card(.confirm), card(.tick, day: 4), card(.weekly)])
        #expect(d.lead?.kind == .weekly)
        #expect(d.experiment?.dayIndex == 4)
    }

    @Test func spokenThreshold() {   // mezo-r36n9.457: VoiceOver reads the big number as words
        #expect(szSpokenThreshold("> 7", "óra alvás · heti átlag") == "több mint 7 óra alvás, heti átlag")
        #expect(szSpokenThreshold("< 6,5", "kg · heti átlag") == "kevesebb mint 6,5 kg, heti átlag")
        #expect(szSpokenThreshold(nil, nil) == "")
    }

    @Test func resultBeforeQuestionBeforeOffer() {
        #expect(SzMaDigest([card(.experimentOffer), card(.confirm), card(.experimentResult)]).lead?.kind == .experimentResult)
        #expect(SzMaDigest([card(.experimentOffer), card(.confirm)]).lead?.kind == .confirm)
    }

    @Test func answeredCardsStepAside() {
        let d = SzMaDigest([card(.tick, answered: true, day: 3), card(.confirm)])
        #expect(d.lead?.kind == .confirm)
        #expect(d.experiment?.dayIndex == 3)   // the running experiment still shows in the summary
    }

    @Test func allAnsweredLeavesNews() {
        let d = SzMaDigest([card(.tick, answered: true), card(.predictionResult, recent: [true, false, true])])
        #expect(d.lead?.kind == .predictionResult)
        #expect(d.allAnswered)
        #expect(d.record == [true, false, true])
    }

    @Test func quietDayIsTheRecordCard() {
        let d = SzMaDigest([card(.record, recent: [true, true])])
        #expect(d.lead?.kind == .record)
        #expect(d.more == 0)
        #expect(d.record == [true, true])
    }

    @Test func recordCardIsNotCountedAsMore() {
        #expect(SzMaDigest([card(.confirm), card(.record)]).more == 0)
    }
}
