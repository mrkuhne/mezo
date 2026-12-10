import Foundation
import Testing
@testable import BoopCore

struct CheckInQuestionsTests {
    let core = ["energy", "mood", "stress", "body", "mental"]

    let always = ["energy", "mood", "stress", "body", "mental", "motivation", "hunger", "craving"]

    private func plan(_ slot: String, _ items: [String]?) -> CheckInPlanLite {
        CheckInPlanLite(slot: slot, adaptiveItem: nil, adaptiveWhy: nil, items: items)
    }

    @Test func todayPlanOrderWins() {
        let qs = CheckInQuestions.questions(slot: "10:00", today: plan("10:00", ["mood", "energy", "digestion"]),
                                            lastForSlot: plan("10:00", ["energy"]))
        #expect(qs.map(\.key) == ["mood", "energy", "digestion"])
        #expect(qs.allSatisfy { !$0.isQuestionOfDay && $0.why == nil })
        #expect(qs[1].label == "Energia" && qs[1].question == "Mennyi energia van benned most?")
    }

    @Test func fallsBackToLastPlanForSlot() {
        let qs = CheckInQuestions.questions(slot: "14:00", today: plan("14:00", nil), lastForSlot: plan("14:00", ["energy", "pain"]))
        #expect(qs.map(\.key) == ["energy", "pain"])
    }

    @Test func fallsBackToBuiltIn() {
        #expect(CheckInQuestions.questions(slot: "06:30", today: nil, lastForSlot: nil).map(\.key)
                == always + ["rested", "soreness", "pain"])
        #expect(CheckInQuestions.questions(slot: "10:00", today: nil, lastForSlot: nil).map(\.key) == always + ["digestion"])
        #expect(CheckInQuestions.questions(slot: "14:00", today: nil, lastForSlot: nil).map(\.key) == always + ["digestion", "pain"])
        #expect(CheckInQuestions.questions(slot: "20:00", today: nil, lastForSlot: nil).map(\.key)
                == always + ["digestion", "connection"])
        #expect(CheckInQuestions.builtIn["20:00"]?.last == "day")
    }

    @Test func unknownIdSkipped() {
        let qs = CheckInQuestions.questions(slot: "10:00", today: plan("10:00", ["energy", "telepathy", "mood"]), lastForSlot: nil)
        #expect(qs.map(\.key) == ["energy", "mood"])
    }

    @Test func eveningExcludesDay() {
        let qs = CheckInQuestions.questions(slot: "20:00", today: plan("20:00", ["energy", "connection", "day"]), lastForSlot: nil)
        #expect(qs.map(\.key) == ["energy", "connection"])
    }

    @Test func kindsAndOptions() {
        let qs = CheckInQuestions.questions(slot: "14:00", today: nil, lastForSlot: nil)
        let pain = qs.first { $0.key == "pain" }
        #expect(pain?.kind == .pain && pain?.options.count == 12 && pain?.options.first?.id == "FEJ")
        let craving = qs.first { $0.key == "craving" }
        #expect(craving?.kind == .craving && craving?.options.map(\.label) == ["Édes", "Sós", "Zsíros", "Bármit"])
        #expect(craving?.label == "Sóvárgás")
    }

    @Test func bodyCopyIsFizikaiFaradtsag() {
        let body = CheckInQuestions.questions(slot: "10:00", today: nil, lastForSlot: nil).first { $0.key == "body" }
        #expect(body?.label == "Fizikai fáradtság")
        #expect(body?.question == "Mennyire fáradt a tested?")
        #expect(body?.low == "Nagyon fáradt" && body?.high == "Egyáltalán nem")
    }

    @Test func everyBackendItemIsKnown() {
        let ids = ["energy", "mood", "stress", "body", "mental", "rested", "soreness", "pain", "motivation",
                   "hunger", "craving", "digestion", "connection", "day"]
        let qs = CheckInQuestions.questions(slot: "10:00", today: plan("10:00", ids), lastForSlot: nil)
        #expect(qs.map(\.key) == ids)
    }

    @Test func oldDayFileDecodesWithoutItems() throws {
        let json = #"{"slot":"10:00","adaptiveItem":"hunger","adaptiveWhy":"Miért"}"#.data(using: .utf8)!
        let lite = try JSONDecoder().decode(CheckInPlanLite.self, from: json)
        #expect(lite.items == nil && lite.adaptiveItem == "hunger")
    }

    @Test func startsFromLastAnswerOfDayElseFive() {
        let morning = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: at(8, 0),
                                    values: ["energy": 4, "mood": 7])
        let noon = LedgerCheckIn(id: UUID(), slot: "10:00", capturedAt: at(12, 40), values: ["energy": 6])
        let checkIns = [noon, morning] // unsorted on purpose
        #expect(CheckInQuestions.startValue(for: "energy", checkIns: checkIns) == 6)
        #expect(CheckInQuestions.startValue(for: "mood", checkIns: checkIns) == 7)
        #expect(CheckInQuestions.startValue(for: "stress", checkIns: checkIns) == 5)
        #expect(CheckInQuestions.startValue(for: "energy", checkIns: []) == 5)
        let painDay = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: at(8, 0), values: [:], pain: true, painIntensity: 3)
        #expect(CheckInQuestions.startValue(for: "pain", checkIns: [painDay]) == 3)
        let noPainLater = LedgerCheckIn(id: UUID(), slot: "10:00", capturedAt: at(12, 0), values: [:], pain: false)
        #expect(CheckInQuestions.startValue(for: "pain", checkIns: [painDay, noPainLater]) == 5)
    }
}
