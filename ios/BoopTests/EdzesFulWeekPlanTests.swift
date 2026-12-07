import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Heti terv and Egyedi edzés builders (`mezo-r36n9.288.6`). Invented values only.
@Suite struct EdzesFulWeekPlanTests {
    private let overview = SportOverview(weekStart: "2026-12-07", weekEnd: "2026-12-13", today: "2026-12-10", days: [
        SportWeekDay(date: "2026-12-07", gym: [SportLaneItem(layer: "GYM", label: "Felsőtest A", time: "07:00",
                                                             durationMin: 60, state: "DONE")]),
        SportWeekDay(date: "2026-12-08", sport: [SportLaneItem(layer: "SPORT", label: nil, time: "19:00",
                                                               durationMin: 90, state: "DONE")]),
    ])

    @Test func thisWeekTakesTheMezoSessionsAndTheSports() {
        let m = EdzesFulBuild.weekPlan(offset: 0, today: "2026-12-10", overview: overview,
                                       gymSlots: [WireGymSlot(id: "g1", dayOfWeek: 0, time: "17:30"),
                                                  WireGymSlot(id: "g2", dayOfWeek: 2, time: "17:30")],
                                       sportSlots: [SportSlot(id: "s1", dayOfWeek: 1, time: "19:00", durationMin: 90)],
                                       events: [SportEvent(id: "e1", date: "2026-12-12", time: "10:00", durationMin: 120,
                                                           kind: "match", sport: "football")],
                                       mezo: nil, gymDone: [])
        #expect(m.weekTitle == "Ez a hét" && m.weekRange == "december 7–13.")
        #expect(m.days.count == 7 && m.days[0].title == "Hétfő" && m.days[3].isToday && m.days[1].isPast)
        // Monday: the mezociklus's session wins over the weekly gym time.
        #expect(m.days[0].items.map(\.source) == ["mezociklus"] && m.days[0].items[0].done)
        // Wednesday: no mezo session that day → the weekly gym time.
        #expect(m.days[2].items.first?.title == "Edzőterem" && m.days[2].items.first?.source == "minden héten")
        #expect(m.days[1].items.first?.title == "Röplabda" && m.days[1].items.first?.done == true)
        #expect(m.days[5].items.first?.title == "Foci" && m.days[5].items.first?.source == "csak ezen a héten")
        #expect(m.summary == "2 edzés · 2 sport")
        #expect(m.gymTimes == "H, Sze · 17:30")
    }

    @Test func otherWeeksUseOnlyTheWeeklyRhythm() {
        let m = EdzesFulBuild.weekPlan(offset: 1, today: "2026-12-10", overview: nil,
                                       gymSlots: [WireGymSlot(id: "g1", dayOfWeek: 0, time: "17:30")],
                                       sportSlots: [], events: [], mezo: nil, gymDone: [])
        #expect(m.weekTitle == "Jövő hét" && m.days.first?.date == "2026-12-14")
        #expect(m.days[0].items.map(\.title) == ["Edzőterem"] && !m.days[0].isPast)
        let empty = EdzesFulBuild.weekPlan(offset: -1, today: "2026-12-10", overview: nil, gymSlots: [],
                                           sportSlots: [], events: [], mezo: nil, gymDone: [])
        #expect(empty.summary == "Még üres a hét" && empty.weekTitle == "Múlt hét")
        #expect(EdzesFulBuild.weekRange(EdzesFulBuild.weekDates(of: "2026-12-02")) == "november 30 – december 6.")
    }

    @Test func gymTimesWithDifferentHours() {
        #expect(EdzesFulBuild.gymTimesLine([WireGymSlot(id: "a", dayOfWeek: 4, time: "18:00"),
                                            WireGymSlot(id: "b", dayOfWeek: 1, time: "07:00")]) == "K 07:00 · P 18:00")
        #expect(EdzesFulBuild.gymTimesLine([]) == nil)
    }

    @Test func customWorkoutCard() throws {
        let json = #"[{"id":"w1","name":"Gyors felsőtest","exercises":[{"name":"Fekvenyomás","muscle":"chest","workingSets":3},{"name":"Húzódzkodás","muscle":"lats","workingSets":4}]},{"id":"w2","exercises":[]}]"#
        let ws = try JSONDecoder().decode([WireCustomWorkout].self, from: Data(json.utf8))
        let a = EdzesFulBuild.customWorkout(ws[0])
        #expect(a.name == "Gyors felsőtest" && a.detail == "2 gyakorlat · 7 sorozat" && a.muscles == "Mell, hát")
        let b = EdzesFulBuild.customWorkout(ws[1])
        #expect(b.name == "Saját edzés" && b.detail == "Még nincs benne gyakorlat")
    }
}

@Suite struct EdzesFulRecoveryTests {
    @Test func groupsTakeTheirMostTiredMuscleAndItsSplit() {
        let r = WireSportRecovery(muscles: [
            WireMuscleRecovery(muscle: "quad", fatigue: 0.9, gymPart: 0.3, sportPart: 0.6),
            WireMuscleRecovery(muscle: "ham", fatigue: 0.4, gymPart: 0.4, sportPart: 0),
            WireMuscleRecovery(muscle: "biceps-long", fatigue: 0.25, gymPart: 0.25, sportPart: 0),
        ])
        let m = EdzesFulBuild.muscles(recovery: r)
        #expect(m.count == 8)
        let comb = m.first { $0.name == "Comb" }
        #expect(comb?.level == 0.9 && comb?.gymShare == 33 && comb?.sportShare == 67)
        #expect(m.first { $0.name == "Bicepsz" }?.level == 0.25)
        #expect(m.first { $0.name == "Mell" }?.level == 0 && m.first { $0.name == "Mell" }?.gymShare == 0)
        #expect(EdzesFulBuild.muscles(recovery: WireSportRecovery(muscles: [])).allSatisfy { $0.level == 0 })
    }
}
