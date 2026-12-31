import Foundation
import Testing
import BoopCore
@testable import Boop

/// The sleep page's own words (`mezo-r36n9.595`).
struct PAlvasTextTests {
    private let night = Night(date: "2026-11-10", bedtime: "00:35", wakeup: "07:10", totalMin: 371, inBedMin: 395,
                              deepMin: 84, remMin: 87, lightMin: 200, awakeMin: 24)

    @Test func aLengthIsWrittenOut() {
        #expect(PAlvasText.length(371) == "6 óra 11 perc")
        #expect(PAlvasText.length(420) == "7 óra")
        #expect(PAlvasText.length(45) == "45 perc")
        #expect(PAlvasText.lengthObject(371) == "6 óra 11 percet")
        #expect(PAlvasText.lengthObject(420) == "7 órát")
        #expect(PAlvasText.inBed(night) == "6 óra 35 percet töltöttél az ágyban.")
        #expect(PAlvasText.times(night) == "00:35-kor feküdtél le és 07:10-kor keltél.")
        #expect(PAlvasText.times(Night(date: "2026-11-10", totalMin: 420)) == nil)
        // nothing more to say when the two are the same, or the bed time is unknown
        #expect(PAlvasText.inBed(Night(date: "2026-11-10", bedtime: "23:00", wakeup: "06:00", totalMin: 420)) == nil)
        #expect(PAlvasText.inBed(Night(date: "2026-11-10", totalMin: 420)) == nil)
    }

    @Test func theStagesShareTheTimeAsleepNotTheTimeInBed() {
        let rows = PAlvasText.stageRows(night)
        #expect(rows.map(\.label) == ["Ébren", "REM", "Könnyű", "Mély"])
        #expect(rows.map(\.time) == ["24 perc", "1 óra 27 perc", "3 óra 20 perc", "1 óra 24 perc"])
        #expect(abs(rows.dropFirst().map(\.share).reduce(0, +) - 1) < 0.001)
        #expect(rows.map(\.writesShare) == [false, true, true, true])
        #expect(PAlvasText.stageRows(Night(date: "2026-11-10", totalMin: 400)).isEmpty)
        // a stage without a minute is no row
        let noRem = Night(date: "2026-11-10", totalMin: 300, deepMin: 60, lightMin: 240)
        #expect(PAlvasText.stageRows(noRem).map(\.label) == ["Könnyű", "Mély"])
    }

    @Test func theQuestionCarriesTheNight() {
        #expect(PAlvasText.question(night, targetMin: 480)
            == "Beszéljük meg a mai alvásomat! 6 óra 11 percet aludtam, 00:35-kor feküdtem le és 07:10-kor keltem. Miért lett ilyen rövid, és mit tegyek ma este?")
        #expect(PAlvasText.question(night, targetMin: 380).hasSuffix("Mi segített, és mire figyeljek ma este?"))
        #expect(PAlvasText.question(Night(date: "2026-11-10", totalMin: 420), targetMin: nil).hasPrefix("Beszéljük meg a mai alvásomat! 7 órát aludtam."))
        #expect(PAlvasText.question(nil, targetMin: 480) == "Beszéljük meg az alvásomat! Mire figyeljek ma este?")
    }

    @Test func theOtherDoorsWriteTheirOwnSubject() {
        #expect(PScoreText.question(.regeneracio, percent: 74).contains("regenerációmat! 74 pontot kaptam."))
        #expect(PScoreText.question(.terheles, percent: nil) == "Beszéljük meg a mai terhelésemet! Mennyi fér még bele ma?")
        let m = DayMessage(date: "2026-11-10", part: .morning, title: "Pihenten a hátnapra", body: ["…"])
        #expect(PMaUzenetSheet.question(m, today: "2026-11-10") == "Beszéljük meg a mai reggeli üzenetedet: „Pihenten a hátnapra”. Mit jelent ez nekem ma?")
        #expect(PMaUzenetSheet.question(m, today: "2026-11-12").contains("(November 10., kedd)"))
    }

    @MainActor @Test func theWrittenQuestionIsTakenOnce() {
        let router = RitmusRouter()
        router.chatDraft = "Kérdés"
        #expect(router.takeChatDraft() == "Kérdés")
        #expect(router.takeChatDraft() == nil)
    }

    @Test func aTrendNeedsFiveNightsAndSaysLastNightAgainstTheAverage() {
        let days = (1...6).map { d in NightDay(date: "2026-11-0\(d)", night: Night(date: "2026-11-0\(d)", totalMin: 400, deepMin: d == 6 ? 90 : 60)) }
        let t = PAlvasText.trend("deep", icon: "moon", name: "Mély alvás", days: days, value: \.deepMin, says: PAlvasText.length)
        #expect(t?.state == "Ma 1 óra 30 perc, átlagosan 1 óra 5 perc.")
        #expect(PAlvasText.trend("deep", icon: "moon", name: "Mély alvás", days: Array(days.prefix(4)), value: \.deepMin, says: PAlvasText.length) == nil)
        let without = days + [NightDay(date: "2026-11-07", night: nil)]
        #expect(PAlvasText.trend("deep", icon: "moon", name: "Mély alvás", days: without, value: \.deepMin, says: PAlvasText.length)?.state == "Átlagosan 1 óra 5 perc.")
    }
}
