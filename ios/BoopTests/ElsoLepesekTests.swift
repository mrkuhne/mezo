import Foundation
import Testing
@testable import Boop

/// The first days on the Ma page (plan Task 7, spec §11): the first steps card and the waiting plan.
@MainActor
struct ElsoLepesekTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    func day(_ d: Int, _ h: Int = 12) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))! }
    func of(_ finished: Date?, now: Date, skipped: Bool = false, weight: Bool = true, meal: Bool = false, checkIn: Bool = false,
            close: Bool = false, remembered: Set<ElsoLepesek.Step> = []) -> ElsoLepesek? {
        ElsoLepesek.of(finishedAt: finished, now: now, calendar: cal, skippedWeight: skipped, hasWeight: weight,
                       hasMeal: meal, hasCheckIn: checkIn, hasClose: close, remembered: remembered)
    }

    @Test func noCardWithoutTheNewFlow() {
        #expect(of(nil, now: day(20)) == nil)
    }

    @Test func threeStepsThenGoneAfterTheThirdDay() {
        let start = day(20, 21)
        #expect(of(start, now: day(20, 22))?.steps == [.etkezes, .checkin, .zaras])
        #expect(of(start, now: day(23, 23)) != nil)
        #expect(of(start, now: day(24, 0)) == nil)
    }

    @Test func theWeighInComesFirstForSomeoneWhoSkippedIt() {
        let card = of(day(20), now: day(20, 13), skipped: true, weight: false)
        #expect(card?.steps == [.merleg, .etkezes, .checkin, .zaras])
        #expect(of(day(20), now: day(20, 13), skipped: true, weight: true)?.done.contains(.merleg) == true)
    }

    @Test func aDoneStepStaysDone() {
        let card = of(day(20), now: day(21), meal: false, remembered: [.etkezes])
        #expect(card?.done == [.etkezes])
        #expect(of(day(20), now: day(21), meal: true)?.done == [.etkezes])
    }

    @Test func goneWhenAllDone() {
        #expect(of(day(20), now: day(21), meal: true, checkIn: true, close: true) == nil)
        #expect(of(day(20), now: day(21), skipped: true, weight: false, meal: true, checkIn: true, close: true) != nil)
    }

    @Test func theWaitingPlanIsAppliedExactlyOnce() async {
        let name = "elso-\(UUID().uuidString)"
        let store = UserDefaults(suiteName: name)!
        defer { store.removePersistentDomain(forName: name) }
        let mem = IndulasMemory(userId: UUID(), store: store)
        mem.waitingPlan = IndulasWaitingPlan(trajectory: "cut", targetKg: 60, tempo: 1, wake: true, anchorMinute: 390)
        var applied = 0
        #expect(await applyWaitingPlan(memory: mem, hasWeight: false) { _ in applied += 1 } == false)
        #expect(applied == 0 && mem.waitingPlan != nil)
        struct Boom: Error {}
        #expect(await applyWaitingPlan(memory: mem, hasWeight: true) { _ in throw Boom() } == false)
        #expect(mem.waitingPlan != nil)
        #expect(await applyWaitingPlan(memory: mem, hasWeight: true) { _ in applied += 1 } == true)
        #expect(await applyWaitingPlan(memory: mem, hasWeight: true) { _ in applied += 1 } == false)
        #expect(applied == 1 && mem.waitingPlan == nil)
    }
}
