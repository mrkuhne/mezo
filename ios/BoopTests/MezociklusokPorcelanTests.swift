import Foundation
import Testing
@testable import BoopCore
@testable import Boop

/// The words and doors of the rebuilt block pages (mezo-r36n9.421.60).
@MainActor
struct MezociklusokPorcelanTests {
    private let phases = ["Alap", "Építés", "Építés", "Csúcs", "Pihenőhét"]

    private func card(_ kind: MezoCard.Kind, week: Int = 2, weeks: Int = 5, days: [MezoDayPeek] = [], start: String? = nil,
                      pausedWeek: Int? = nil, phases: [String]? = nil) -> MezoCard {
        MezoCard(id: "c", kind: kind, title: "Minta", dateText: "", split: nil, weeks: weeks, currentWeek: week,
                 loads: [0.5, 0.7, 0.7, 1, 0.3], phases: phases ?? self.phases, heat: [:], runCount: 0, hasReport: false,
                 adherence: nil, templateId: nil, blockId: nil, days: days, startDate: start, pausedWeek: pausedWeek)
    }

    private let day = { (n: String, c: Int) in MezoDayPeek(name: n, focus: "", exerciseCount: c) }

    private func date(_ iso: String) throws -> Date { try Date(iso + "T12:00:00Z", strategy: .iso8601) }

    @Test func standingSaysWhereTheBlockIs() throws {
        let today = try date("2026-12-23")
        #expect(PMcWords.standing(.running(card(.running)), today: today) == "A 2. hétben jársz az 5-ből.")
        #expect(PMcWords.standing(.running(card(.running, week: 1)), today: today) == "Az 1. hétben jársz az 5-ből.")
        #expect(PMcWords.standing(.paused(card(.paused, pausedWeek: 3), days: 0), today: today)
                == "Ma állítottad meg, a 3. hétnél. Ott folytatod, ahol abbahagytad.")
        #expect(PMcWords.standing(.paused(card(.paused, pausedWeek: 3), days: 16), today: today).contains("a 3. hétnél"))
        #expect(PMcWords.standing(.plannedOnly(card(.planned, start: "2026-12-23")), today: today) == "Ma indul.")
        #expect(PMcWords.standing(.plannedOnly(card(.planned, start: "2027-01-05")), today: today).hasPrefix("13 nap múlva indul: "))
    }

    @Test func weekTitleKnowsPastNowAndLight() {
        let run = card(.running)
        #expect(PMcWords.weekTitle(run, 1, now: 2) == "1. hét, kész")
        #expect(PMcWords.weekTitle(run, 2, now: 2) == "2. hét, most")
        #expect(PMcWords.weekTitle(run, 3, now: 2) == "3. hét")
        #expect(PMcWords.weekTitle(run, 5, now: 2) == "5. hét, könnyítő")
        #expect(PMcWords.weekTitle(run, 5, now: 5) == "5. hét, most, könnyítő")
        #expect(PMcWords.weekTitle(card(.paused), 3, now: 3) == "3. hét, itt állt meg")
        #expect(PMcWords.weekTitle(card(.planned), 1, now: 0) == "1. hét")
    }

    @Test func weekLineCountsOnlyTrainingDays() {
        let c = card(.running, days: [day("Hét", 6), day("Kedd", 4), day("Sze", 0), day("Csü", 2)])
        #expect(PMcWords.weekLine(c, 1) == "Alapozó hét. 3 edzés, 12 gyakorlat: hétfő, kedd és csütörtök.")
        #expect(PMcWords.weekLine(c, 5).hasPrefix("Harminc százalékkal kevesebb terhelés"))
        // no phase curve and no days: nothing is made up
        #expect(PMcWords.weekLine(card(.running, phases: []), 1) == "")
    }

    @Test func newBlockDoorsAreGoneWhileTheRutinIsOn() {
        #expect(PMcWords.newBlockDoors(canCreate: true, rutin: true) == false)
        #expect(PMcWords.newBlockDoors(canCreate: true, rutin: false))
        #expect(PMcWords.newBlockDoors(canCreate: false, rutin: false) == false)
    }

    @Test func changesReadAsWholeValues() {
        #expect(PMcChange(.sets(from: 2, to: 3)).to == "3 sorozat")
        #expect(PMcChange(.weight(from: 62.5, to: 65)).from == "62,5 kg")
        #expect(PMcChange(.reps(from: 11, to: 12)).to == "12 ismétlés")
    }

    @Test func everyMuscleHasAScene() {
        #expect(PMc.scene("back") == "hat")
        #expect(PMc.scene("something-new") == "torzs")
    }
}
