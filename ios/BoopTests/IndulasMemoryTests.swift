import Foundation
import Testing
@testable import Boop

/// The device memory of the new first run (plan Task 4, spec §10): per user, where the flow reopens, the waiting plan.
@MainActor
struct IndulasMemoryTests {
    let store: UserDefaults = {
        let name = "indulas-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }()
    let me = UUID(), other = UUID()

    func saved(_ page: IndulasPage, weightLogged: Bool = true, planApplied: Bool = false) -> IndulasSaved {
        IndulasSaved(page: page, sex: "F", birth: Date(timeIntervalSince1970: 631_152_000), heightCm: 168, weightKg: 64,
                     weightLogged: weightLogged, weightSkipped: false, trajectory: "cut", targetKg: 60, tempo: 1, activity: "MIXED",
                     wake: true, anchorMinute: 390, healthSkipped: false, planApplied: planApplied)
    }

    @Test func roundTripsPerUser() {
        let mine = IndulasMemory(userId: me, store: store)
        mine.saved = saved(.terv)
        #expect(mine.saved == saved(.terv))
        #expect(IndulasMemory(userId: other, store: store).saved == nil)
        #expect(IndulasMemory(userId: me, store: store).saved?.page == .terv)
    }

    @Test func startIsNemWithoutAProfileEvenWithMemory() {
        #expect(indulasStart(saved: saved(.atlas), hasProfile: false, hasWeight: true, hasGoal: true) == .nem)
    }

    @Test func startHonoursMemoryWithinWhatTheServerHas() {
        #expect(indulasStart(saved: saved(.suly, weightLogged: false), hasProfile: true, hasWeight: false, hasGoal: false) == .suly)
        #expect(indulasStart(saved: saved(.terv), hasProfile: true, hasWeight: true, hasGoal: false) == .terv)
        #expect(indulasStart(saved: saved(.behuzas, planApplied: true), hasProfile: true, hasWeight: true, hasGoal: true) == .behuzas)
        #expect(indulasStart(saved: saved(.atlas, planApplied: true), hasProfile: true, hasWeight: true, hasGoal: true) == .atlas)
    }

    @Test func startWithoutMemoryFollowsTheServer() {
        #expect(indulasStart(saved: nil, hasProfile: true, hasWeight: false, hasGoal: false) == .suly)
        #expect(indulasStart(saved: nil, hasProfile: true, hasWeight: true, hasGoal: false) == .cel)
        #expect(indulasStart(saved: nil, hasProfile: true, hasWeight: true, hasGoal: true) == .egeszseg)
    }

    @Test func memoryPastTheServerIsClamped() {
        #expect(indulasStart(saved: saved(.terv), hasProfile: true, hasWeight: false, hasGoal: false) == .suly)
        #expect(indulasStart(saved: saved(.naptar, planApplied: true), hasProfile: true, hasWeight: true, hasGoal: false) == .terv)
    }

    @Test func theWaitingPlanSurvivesTheFlowsEnd() {
        let m = IndulasMemory(userId: me, store: store)
        m.saved = saved(.rutin, weightLogged: false)
        m.waitingPlan = IndulasWaitingPlan(trajectory: "cut", targetKg: 60, tempo: 1, wake: true, anchorMinute: 390)
        m.finishedAt = Date(timeIntervalSince1970: 1_800_000_000)
        m.clearFlow()
        #expect(m.saved == nil)
        #expect(m.waitingPlan?.targetKg == 60)
        #expect(m.finishedAt == Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test func everyMoveIsRemembered() {
        let mem = IndulasMemory(userId: me, store: store)
        let m = IndulasModel(name: "Teszt", driver: IndulasSample(pace: 0), start: .cel, memory: mem, weighed: true, onDone: {})
        m.pick(trajectory: .maintain)
        m.next()
        #expect(mem.saved?.page == m.page && mem.saved?.trajectory == "maintain")
        m.back()
        #expect(mem.saved?.page == .cel)
    }

    @Test func aRememberedFlowComesBackWithItsAnswers() {
        let mem = IndulasMemory(userId: me, store: store)
        mem.saved = saved(.terv)
        let m = IndulasModel(name: "Teszt", driver: IndulasSample(pace: 0), start: .terv, memory: mem, weighed: true, onDone: {})
        #expect(m.sex == "F" && m.heightCm == 168 && m.targetKg == 60 && m.tempo == .kozepes && m.activity == .mixed && m.hasWeight)
    }

    @Test func skippingTheWeighInKeepsAWaitingPlan() async {
        let mem = IndulasMemory(userId: me, store: store)
        let m = IndulasModel(name: "Teszt", driver: IndulasSample(pace: 0), start: .terv, memory: mem, weighed: false, onDone: {})
        m.targetKg = 62
        await m.acceptPlan()
        #expect(mem.waitingPlan?.targetKg == 62 && mem.waitingPlan?.trajectory == "cut")
    }

    @Test func theMarkIsSetOnlyAtTheEnd() async {
        let d = ScriptedDriver()
        let mem = IndulasMemory(userId: me, store: store)
        var done = 0
        let m = IndulasModel(name: "Teszt", driver: d, start: .naptar, memory: mem, weighed: true) { done += 1 }
        await m.connectCalendar(); m.next()
        await m.meetAtlas(); m.next()
        #expect(m.page == .rutin && d.finishes == 0 && mem.finishedAt == nil)
        await m.finish()
        #expect(d.finishes == 1 && done == 1 && mem.finishedAt != nil && mem.saved == nil)
    }
}
