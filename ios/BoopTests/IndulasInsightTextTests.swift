import Foundation
import Testing
import BoopCore
@testable import Boop

/// The findings in words (spec 2026-12-19-atlas-indulas §7): exact sentences, both directions, the drawings, and the
/// sample data that plays through the same builder.
@MainActor
struct IndulasInsightTextTests {
    let nb = "\u{00A0}"
    func say(_ f: IndulasFinding) -> String { indulasInsight(f, id: 0).sentence }

    @Test func sentenceForWeekend() {
        #expect(say(.weekdayWeekend(weekdayMin: 400, weekendMin: 452, nights: 58)) == "Hétvégén átlagosan 52 perccel többet alszol, mint hétköznap.")
        #expect(say(.weekdayWeekend(weekdayMin: 460, weekendMin: 400, nights: 58)) == "Hétvégén átlagosan 1 órával kevesebbet alszol, mint hétköznap.")
    }
    @Test func sentenceForShortSleep() {
        #expect(say(.shortSleepSteps(limitMin: 360, shortSteps: 6_300, otherSteps: 8_400, shortNights: 11, otherNights: 47))
                == "A 6 óránál rövidebb éjszakáid utáni napokon átlagosan 2\(nb)100 lépéssel kevesebbet mentél.")
        #expect(say(.shortSleepSteps(limitMin: 390, shortSteps: 7_000, otherSteps: 8_000, shortNights: 9, otherNights: 40))
                == "A 6 és fél óránál rövidebb éjszakáid utáni napokon átlagosan 1\(nb)000 lépéssel kevesebbet mentél.")
    }
    @Test func sentenceForTraining() {
        #expect(say(.afterTraining(afterMin: 480, otherMin: 455, workouts: 8)) == "Edzésnapok után átlagosan 25 perccel többet alszol.")
        #expect(say(.afterTraining(afterMin: 440, otherMin: 470, workouts: 8)) == "Edzésnapok után átlagosan 30 perccel kevesebbet alszol.")
    }
    @Test func sentenceForBedtime() {
        #expect(say(.bedtimeSpread(spreadMin: 110, usualMinute: 23 * 60 + 10, nights: 30))
                == "Legtöbbször 23:10 körül fekszel le, és ez 1 óra 50 percen belül mozog.")
        #expect(say(.bedtimeSpread(spreadMin: 120, usualMinute: 0, nights: 30)) == "Legtöbbször 0:00 körül fekszel le, és ez 2 órán belül mozog.")
    }
    @Test func sentenceForPulse() {
        #expect(say(.restingPulse(from: 61, to: 58, series: [], days: 60)) == "A nyugalmi pulzusod két hónap alatt átlagosan 3 ütéssel csökkent: 61 helyett most 58.")
        #expect(say(.restingPulse(from: 58, to: 61, series: [], days: 60)) == "A nyugalmi pulzusod két hónap alatt átlagosan 3 ütéssel nőtt: 58 helyett most 61.")
    }
    @Test func sentenceForWeekday() {
        #expect(say(.activeWeekday(weekday: 6, steps: 11_180, mean: 8_500)) == "A szombatod a legmozgékonyabb: átlagosan 11\(nb)200 lépés.")
        #expect(say(.activeWeekday(weekday: 1, steps: 9_000, mean: 7_000)) == "A hétfőd a legmozgékonyabb: átlagosan 9\(nb)000 lépés.")
    }
    @Test func sentenceForAverages() {
        #expect(say(.averages(sleepMin: 412, steps: 8_340, nights: 30, days: 30)) == "Átlagosan 6 óra 52 percet alszol, és napi 8\(nb)300 lépést mész.")
        #expect(say(.averages(sleepMin: 420, steps: 8_000, nights: 30, days: 30)) == "Átlagosan 7 órát alszol, és napi 8\(nb)000 lépést mész.")
    }

    @Test func drawings() {
        let weekend = indulasInsight(.weekdayWeekend(weekdayMin: 400, weekendMin: 452, nights: 58), id: 1)
        guard case let .columns(cols, marked, badge) = weekend.chart else { Issue.record("no columns"); return }
        #expect(cols.map(\.name) == ["Hétköznap", "Hétvégén"] && marked == 1 && badge == "+52 perc")
        #expect(weekend.basis == "58 éjszaka alapján")
        let bed = indulasInsight(.bedtimeSpread(spreadMin: 110, usualMinute: 23 * 60 + 10, nights: 30), id: 2)
        #expect(bed.chart == .band(fromMinute: 22 * 60 + 15, toMinute: 5, usual: 23 * 60 + 10))
        let pulse = indulasInsight(.restingPulse(from: 61, to: 58, series: [61, nil, 58], days: 60), id: 3)
        #expect(pulse.chart == .line([61, nil, 58], from: "61", to: "58"))
    }

    @Test func sampleDataGivesThreeFindings() {
        let found = indulasFindings(nights: IndulasSampleData.nights(), days: IndulasSampleData.days(), calendar: IndulasSampleData.calendar)
        #expect(found.count == 3)
        guard case .shortSleepSteps = found.first else { Issue.record("first is \(String(describing: found.first))"); return }
    }

    @Test func noSentenceContainsAnArrowOrAdvice() {
        let all: [IndulasFinding] = [
            .weekdayWeekend(weekdayMin: 400, weekendMin: 452, nights: 58),
            .shortSleepSteps(limitMin: 420, shortSteps: 6_300, otherSteps: 8_400, shortNights: 11, otherNights: 47),
            .afterTraining(afterMin: 480, otherMin: 455, workouts: 8),
            .bedtimeSpread(spreadMin: 45, usualMinute: 22 * 60 + 40, nights: 30),
            .restingPulse(from: 61, to: 58, series: [], days: 60),
            .activeWeekday(weekday: 7, steps: 11_180, mean: 8_500),
            .averages(sleepMin: 412, steps: 8_340, nights: 30, days: 30),
        ]
        for f in all {
            let s = say(f)
            for bad in ["→", "↔", "kellene", "érdemes", "miatt", "Mezo", "Boop"] { #expect(!s.contains(bad), "\(s)") }
        }
    }
}
