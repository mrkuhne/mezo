import Foundation
import Testing
import BoopCore
@testable import Boop

/// The sleep page's own words (`mezo-r36n9.595`).
struct PAlvasTextTests {
    /// „6~óra": a number and its unit on one line.
    private func held(_ s: String) -> String { s.replacingOccurrences(of: "~", with: "\u{a0}") }
    private let night = Night(date: "2026-11-10", bedtime: "00:35", wakeup: "07:10", totalMin: 371, inBedMin: 395,
                              deepMin: 84, remMin: 87, lightMin: 200, awakeMin: 24)

    @Test func aLengthIsWrittenOut() {
        #expect(PAlvasText.length(371) == held("6~óra 11~perc"))
        #expect(PAlvasText.length(420) == held("7~óra"))
        #expect(PAlvasText.length(45) == held("45~perc"))
        #expect(PAlvasText.lengthObject(371) == held("6~óra 11~percet"))
        #expect(PAlvasText.lengthObject(420) == held("7~órát"))
        #expect(PAlvasText.inBed(night) == held("6~óra 35~percet töltöttél az ágyban."))
        #expect(PAlvasText.times(night) == "00:35-kor feküdtél le és 07:10-kor keltél.")
        #expect(PAlvasText.times(Night(date: "2026-11-10", totalMin: 420)) == nil)
        // nothing more to say when the two are the same, or the bed time is unknown
        #expect(PAlvasText.inBed(Night(date: "2026-11-10", bedtime: "23:00", wakeup: "06:00", totalMin: 420)) == nil)
        #expect(PAlvasText.inBed(Night(date: "2026-11-10", totalMin: 420)) == nil)
    }

    @Test func theStagesShareTheTimeAsleepNotTheTimeInBed() {
        let rows = PAlvasText.stageRows(night)
        #expect(rows.map(\.label) == ["Ébren", "REM", "Könnyű", "Mély"])
        #expect(rows.map(\.time) == ["24~perc", "1~óra 27~perc", "3~óra 20~perc", "1~óra 24~perc"].map(held))
        #expect(abs(rows.dropFirst().map(\.share).reduce(0, +) - 1) < 0.001)
        #expect(rows.map(\.writesShare) == [false, true, true, true])
        #expect(PAlvasText.stageRows(Night(date: "2026-11-10", totalMin: 400)).isEmpty)
        // a stage without a minute is no row
        let noRem = Night(date: "2026-11-10", totalMin: 300, deepMin: 60, lightMin: 240)
        #expect(PAlvasText.stageRows(noRem).map(\.label) == ["Könnyű", "Mély"])
    }

    // mezo-r36n9.618
    @Test func theSleepsOfTheDayAreTheFortnightsNewestFirst() {
        func nap(_ date: String, _ start: String) -> DaytimeSleep { .init(date: date, start: start, end: "18:00", totalMin: 40) }
        let all = [nap("2026-10-27", "13:00"), nap("2026-10-28", "13:00"), nap("2026-11-02", "13:00"), nap("2026-11-10", "11:00"), nap("2026-11-10", "16:00")]
        let (rows, count) = PAlvasText.naps(all, today: "2026-11-10")
        #expect(rows.map(\.id) == ["2026-11-10|16:00", "2026-11-10|11:00", "2026-11-02|13:00"])
        #expect(count == 4)
        #expect(PAlvasText.naps([], today: "2026-11-10").rows.isEmpty)
    }

    @Test func aSleepOfTheDayTellsWhenItWas() {
        #expect(PAlvasText.napDay("2026-11-10", today: "2026-11-10") == "Ma")
        #expect(PAlvasText.napDay("2026-11-09", today: "2026-11-10") == "Tegnap")
        #expect(PAlvasText.napDay("2026-11-08", today: "2026-11-10") == "November 8., vasárnap")
        #expect(PAlvasText.napTimes(.init(date: "2026-11-10", start: "13:10", end: "14:05", totalMin: 50)) == "13:10 és 14:05 között")
        #expect(PAlvasText.symbol(.init(kind: "nap", time: "13:10", title: "Nappali alvás", text: "")) == "sun.max.fill")
        #expect(PAlvasText.symbol(.init(kind: "nap", time: "21:30", title: "Esti alvás", text: "")) == "moon.zzz.fill")
    }

    @Test func anEveningSleepIsNotCalledADaytimeOne() {
        func nap(_ start: String) -> DaytimeSleep { .init(date: "2026-11-10", start: start, end: "23:40", totalMin: 40) }
        #expect(PAlvasText.napsHead([nap("17:59")]).title == "Alvás napközben")
        #expect(PAlvasText.napsHead([nap("18:00")]).title == "Alvás este")
        #expect(PAlvasText.napsHead([nap("21:30"), nap("13:10")]).title == "Alvás napközben és este")
    }

    @Test func theQuestionCarriesTheNight() {
        #expect(PAlvasText.question(night, targetMin: 480)
            == "Beszéljük meg a mai alvásomat! 6 óra 11 percet aludtam, 00:35-kor feküdtem le és 07:10-kor keltem. Miért lett ilyen rövid, és mit tegyek ma este?")
        #expect(PAlvasText.question(night, targetMin: 380).hasSuffix("Mi segített, és mire figyeljek ma este?"))
        #expect(PAlvasText.question(Night(date: "2026-11-10", totalMin: 420), targetMin: nil).hasPrefix("Beszéljük meg a mai alvásomat! 7 órát aludtam."))
        // his own need is not known yet: eight hours is the measure
        #expect(PAlvasText.question(night, targetMin: nil).contains("Miért lett ilyen rövid"))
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
        #expect(t?.state == held("Ma 1~óra 30~perc, átlagosan 1~óra 5~perc."))
        #expect(PAlvasText.trend("deep", icon: "moon", name: "Mély alvás", days: Array(days.prefix(4)), value: \.deepMin, says: PAlvasText.length) == nil)
        let without = days + [NightDay(date: "2026-11-07", night: nil)]
        #expect(PAlvasText.trend("deep", icon: "moon", name: "Mély alvás", days: without, value: \.deepMin, says: PAlvasText.length)?.state == held("Átlagosan 1~óra 5~perc."))
    }

    @Test func aNightWithoutStagesDrawsNoZero() {
        let asleep = Night(date: "2026-11-10", totalMin: 400, deepMin: 0, remMin: 0, lightMin: 400)
        #expect(PAlvasText.stageRows(asleep).isEmpty)
        #expect(PAlvasText.stage(asleep.deepMin, of: asleep) == nil)
        #expect(PAlvasText.stage(night.deepMin, of: night) == 84)
        #expect(PAlvasText.columns([NightDay(date: "2026-11-10", night: asleep)]).first?.stages == nil)
    }

    @Test func thePulseTrendNamesItsUnitOnce() {
        let days = (1...5).map { d in NightDay(date: "2026-11-0\(d)", night: Night(date: "2026-11-0\(d)", totalMin: 400, sleepingHr: 50 + d)) }
        #expect(PAlvasText.trend("hr", icon: "waveform", name: "Éjszakai pulzus", days: days, value: \.sleepingHr, says: { "\($0)" },
                                 unit: " ütés percenként")?.state == "Ma 55, átlagosan 53 ütés percenként.")
    }

    /// mezo-r36n9.628: between what the pulse moved, in one sentence.
    @Test func theNightsPulseSaysItsRange() throws {
        func pulse(_ low: Double, _ high: Double) throws -> NightPulse {
            try #require(NightPulse((0..<12).map { .init(at: Double($0) / 12, bpm: $0 == 2 ? high : $0 == 8 ? low : (low + high) / 2) }))
        }
        let p = try pulse(46.4, 60.7)
        #expect(PAlvasText.pulse(p, average: 52) == "Percenként 46 és 61\u{a0}ütés között mozgott, átlagosan 52\u{a0}volt.")
        #expect(PAlvasText.pulse(p, average: nil) == "Percenként 46 és 61\u{a0}ütés között mozgott, átlagosan 54\u{a0}volt.")
        #expect(PAlvasText.pulse(p, average: 44) == "Percenként 46 és 61\u{a0}ütés között mozgott.")
        #expect(PAlvasText.pulse(try pulse(50, 50.2), average: 50) == "Percenként végig 50\u{a0}ütés volt.")
    }

    @Test func theEveningSaysWhyTheDarknessIsMissing() {
        #expect(PAlvasText.leftOut(nil, darkness: .told) == nil)
        #expect(PAlvasText.leftOut("Nem írtál be étkezést.", darkness: .notAsked) == "Nem írtál be étkezést.")
        #expect(PAlvasText.leftOut("Nem írtál be étkezést.", darkness: .refused)
            == "Nem írtál be étkezést. Azt, hogy mikor sötétedett be, a helyzeted nélkül nem tudom.")
        #expect(PAlvasText.leftOut(nil, darkness: .noPlace)?.contains("merre vagy") == true)
        #expect(PAlvasText.leftOut(nil, darkness: .never)?.contains("nem sötétedik be teljesen") == true)
    }

    @Test func theClosedCardSaysHowMuchItKnows() {
        func evening(_ items: [NightBefore.Item]) -> NightBefore { .init(says: "", items: items) }
        let bed = NightBefore.Item(kind: "bedtime", time: "23:10", title: "Lefekvés", text: "")
        let load = NightBefore.Item(kind: "load", title: "Napi terhelés", text: "")
        #expect(PAlvasText.beforeStatus(evening([bed])) == "Keveset tudok róla")
        #expect(PAlvasText.beforeStatus(evening([load, bed])) == "Nem látok semmi feltűnőt")
        #expect(PAlvasText.beforeStatus(evening([load, .init(kind: "meal", time: "22:40", title: "", text: "", notable: true), bed])) == "1 dolog számíthatott")
    }
}
