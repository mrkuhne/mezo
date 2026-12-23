import Foundation
import Testing
@testable import BoopCore

// The rule-based advice and live effects of the exercise drawer (mezo-r36n9.421.63). Fixture: Monday row 4 × 6–10 · 2
// (stable) and curl 3 × 10–15, Thursday free press 3 × 6–10 and cable row 3 × 8–12 with a technique. Back week = 7.

@Suite("PlanAdvisor — what fits the plan")
struct PlanAdvisorTests {
    private func context(day: Int = 0, row: Int = 0, _ edit: (inout BlockDraft) -> Void = { _ in },
                         _ set: (inout AdvisorContext) -> Void = { _ in }) -> AdvisorContext {
        var d = PlanFixtures.draft
        edit(&d)
        var c = AdvisorContext(exercise: d.days[day].exercises[row], dayIndex: day, days: d.days)
        set(&c)
        return c
    }

    @Test func followsTheEvaluatorsOwnEdit() {
        let a = PlanAdvisor.advice(context { _ in } _: { $0.band = 10...16; $0.proposed = 1; $0.tier = .grow })
        #expect(a.sets == 5)
        #expect(a.reasons.first == "Az építéshez heti 10–16 sorozat kell, most 7 van. Itt fér el a legjobban.")
        let down = PlanAdvisor.advice(context { _ in } _: { $0.band = 3...5; $0.proposed = -2; $0.tier = .maintain })
        #expect(down.sets == 2)
    }

    @Test func missingSetsThatBelongElsewhereAreNotAskedHere() {
        let a = PlanAdvisor.advice(context { _ in } _: { $0.band = 10...16; $0.proposedElsewhere = "Cable Row, csütörtök" })
        #expect(a.sets == 4)
        #expect(a.reasons.first == "A hiányzó 3 sorozat jobb helyen van itt: Cable Row, csütörtök.")
        let none = PlanAdvisor.advice(context { _ in } _: { $0.band = 10...16 })
        #expect(none.sets == 4 && none.reasons.first?.contains("új gyakorlat") == true)
    }

    @Test func aGoodRowIsLeftAlone() {
        let c = context { _ in } _: { $0.band = 6...12 }
        let a = PlanAdvisor.advice(c)
        #expect(a.matches(c.exercise))
        #expect(a.reasons == ["Ezzel heti 7 sorozat jut rá, ez a 6–12 közötti sávban van."])
    }

    /// Applying the advice must not produce another one.
    @Test func theAdviceSettles() {
        for band in [1...3, 6...12, 10...16] {
            var d = PlanFixtures.draft
            d.setRepRange(day: 0, at: 0, min: 20, max: 30)
            d.setReserve(day: 0, at: 0, 4)
            var c = AdvisorContext(exercise: d.days[0].exercises[0], dayIndex: 0, days: d.days, style: .balanced, band: band)
            let a = PlanAdvisor.advice(c)
            d.step(day: 0, exercise: 0, by: a.sets - c.exercise.sets)
            d.setRepRange(day: 0, at: 0, min: a.repMin, max: a.repMax)
            d.setReserve(day: 0, at: 0, a.reserve)
            c.exercise = d.days[0].exercises[0]; c.days = d.days
            #expect(PlanAdvisor.advice(c).matches(c.exercise))
        }
    }

    @Test func theDaysTimeTakesASetOnlyInsideTheBand() {
        let long = PlanAdvisor.advice(context { _ in } _: { $0.band = 6...12; $0.minutes = 70; $0.minutesTarget = 60 })
        #expect(long.sets == 3)
        #expect(long.reasons.first?.hasPrefix("A nap 10 perccel hosszabb") == true)
        let edge = PlanAdvisor.advice(context { _ in } _: { $0.band = 7...12; $0.minutes = 70; $0.minutesTarget = 60 })
        #expect(edge.sets == 4, "one less would leave the band")
    }

    @Test func theCapCountsATechniqueSetTwice() {
        let a = PlanAdvisor.advice(context(day: 1, row: 1, { $0.step(day: 1, exercise: 1, by: 2) }) { $0.band = 6...20 })
        #expect(a.sets == 4)
    }

    @Test func whatTheStyleSetIsNotArguedWith() {
        let c = context { _ in } _: { $0.style = .heavy }
        let a = PlanAdvisor.advice(c)
        #expect(a.repMin == 6 && a.repMax == 10 && a.reserve == 2)
    }

    @Test func hisOwnRangeIsMeasuredOnTheStyle() {
        let far = PlanAdvisor.advice(context { $0.setRepRange(day: 0, at: 0, min: 20, max: 30) } _: { $0.style = .balanced })
        #expect(far.repMin == 6 && far.repMax == 10)
        #expect(far.reasons.contains { $0.contains("Több izmot mozgat") })
        let near = PlanAdvisor.advice(context { $0.setRepRange(day: 0, at: 0, min: 6, max: 8) } _: { $0.style = .balanced })
        #expect(near.repMin == 6 && near.repMax == 8, "6–8 lies inside 6–10")
    }

    @Test func reserveFollowsTheStyleAndTheNeighbours() {
        let own = context { $0.setReserve(day: 0, at: 0, 0) } _: { $0.style = .balanced }
        #expect(PlanAdvisor.advice(own).reserve == 1, "a stable compound")
        var sport = own; sport.sportLoads = true
        #expect(PlanAdvisor.advice(sport).reserve == 2)
        var next = own; next.heavyNeighbour = "Kedd"
        #expect(PlanAdvisor.advice(next).reasons.last == "Kedden is sokat kap ez az izom, ezért hagyj benne 2 ismétlést.")
        #expect(PlanAdvisor.baseReserve(style: .heavy, exercise: context(row: 1).exercise) == 1)
        #expect(PlanAdvisor.baseReserve(style: .allout, exercise: context(day: 1).exercise) == 1, "a free press never to failure")
    }

    @Test func withoutAStyleOneAwayIsStillRight() {
        #expect(PlanAdvisor.advice(context()).reserve == 2)
    }

    @Test func effectsAreOneSentenceEach() {
        var c = context { $0.step(day: 0, exercise: 0, by: 1) } _: { $0.band = 6...12; $0.minutes = 64; $0.minutesTarget = 60 }
        let e = PlanAdvisor.effects(c)
        #expect(e.map(\.title) == ["Hát: heti 8 sorozat, a sávban", "Az edzés 64 perc, 4 perccel több az idődnél", "Izmot épít, mérsékelt fáradással"])
        #expect(e.map(\.attention) == [false, true, false])
        c.band = nil; c.minutes = nil
        #expect(PlanAdvisor.effects(c).map(\.topic) == [.effort], "a custom workout has no week")
    }

    @Test func tooMuchForTheMuscleInOneDayIsItsOwnLine() {
        let c = context { $0.step(day: 0, exercise: 0, by: 4); $0.insert(day: 0, $0.days[0].exercises[0], at: 1) } _: { $0.band = 10...30 }
        #expect(PlanAdvisor.effects(c).contains { $0.topic == .day && $0.attention && $0.title.hasPrefix("Hát hétfőn: 16 sorozat") })
    }

    @Test func theWeightComesFromTheLastSet() {
        var c = context()   // 6–10 with 2 in reserve = 10 reps of effort
        #expect(PlanAdvisor.weight(c) == nil)
        c.last = RecordSet(weightKg: 60, reps: 10, date: "2026-08-10")
        #expect(PlanAdvisor.weight(c) == 60)
        c.last = RecordSet(weightKg: 60, reps: 15, date: "2026-08-10")
        #expect(PlanAdvisor.weight(c) == nil, "past the estimate's 12 reps")
    }
}
