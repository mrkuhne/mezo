import Foundation
import Testing
@testable import Boop

/// The new first run's order and branches (`mezo-r36n9.421.18`), on the sample driver without waiting.
@MainActor @Suite struct IndulasModelTests {
    private func model(start: IndulasPage = .nem, done: @escaping @MainActor () -> Void = {}) -> IndulasModel {
        IndulasModel(name: "Minta Anna", driver: IndulasSample(pace: 0), start: start, onDone: done)
    }

    @Test func pathDropsWhatDoesNotApply() {
        let all = IndulasPage.path(maintain: false, healthSkipped: false, importEmpty: false)
        #expect(all == IndulasPage.allCases)
        #expect(!IndulasPage.path(maintain: true, healthSkipped: false, importEmpty: false).contains(.tempo))
        let noHealth = IndulasPage.path(maintain: false, healthSkipped: true, importEmpty: false)
        #expect(!noHealth.contains(.behuzas) && !noHealth.contains(.latom) && noHealth.contains(.naptar))
        let empty = IndulasPage.path(maintain: false, healthSkipped: false, importEmpty: true)
        #expect(empty.contains(.behuzas) && !empty.contains(.latom))
    }

    @Test func chaptersFillPageByPage() {
        let path = IndulasPage.allCases
        let first = IndulasPage.mark(of: .nem, on: path)
        #expect(first.chapter == 0 && first.chapters == 4 && first.fraction == 0.2 && first.name == "Rólad")
        #expect(IndulasPage.mark(of: .miert, on: path).fraction == 1)
        #expect(IndulasPage.mark(of: .rutin, on: path).chapter == 3)
        // Tartás has five pages in „A célod" (no tempo): the plan is the fourth, the showcase page closes it
        let maintain = IndulasPage.path(maintain: true, healthSkipped: false, importEmpty: false)
        #expect(IndulasPage.mark(of: .terv, on: maintain).fraction == 0.8)
        #expect(IndulasPage.mark(of: .osszerak, on: maintain).fraction == 1)
    }

    @Test func walksToThePlanAndBack() async {
        let m = model()
        #expect(!m.canGoBack)
        m.pick(sex: "F"); m.next()
        #expect(m.page == .szuletes)
        m.next()
        await m.saveProfile()
        #expect(m.page == .suly)
        m.weightKg = 80
        await m.logWeight()
        #expect(m.page == .miert && m.hasWeight && m.targetKg == 76)
        m.next(); m.next()
        #expect(m.page == .tempo)
        await m.loading?.value
        #expect(m.offers.count == 3)
        m.next()
        await m.saveLifestyle()
        #expect(m.page == .alvas)
        m.next()
        await m.loading?.value
        #expect(m.page == .terv && m.plan != nil)
        m.back()
        #expect(m.page == .alvas)
    }

    @Test func aLoggedWeightIsNotLoggedTwice() async {
        let m = model(start: .suly)
        await m.logWeight()
        m.back()
        #expect(m.page == .suly && m.hasWeight)
        await m.logWeight()   // „Tovább" on the logged page
        #expect(m.page == .miert)
    }

    @Test func editingFromThePlanComesBackToIt() async {
        let m = model(start: .suly)
        await m.logWeight()
        m.next(); m.next(); m.next()
        await m.saveLifestyle()
        m.next()
        await m.loading?.value
        #expect(m.page == .terv)
        m.edit(.eletmod)
        #expect(m.page == .eletmod && m.editing)
        await m.saveLifestyle()
        #expect(m.page == .terv && !m.editing)
        // a changed goal passes the tempo on its way back; Tartás has none
        m.edit(.cel); m.next()
        #expect(m.page == .tempo)
        m.next()
        #expect(m.page == .terv)
        m.edit(.cel); m.pick(trajectory: .maintain); m.next()
        #expect(m.page == .terv)
        m.edit(.alvas); m.back()
        #expect(m.page == .terv && !m.editing)
    }

    @Test func withoutAWeightThePlanWaits() async {
        let m = model(start: .suly)
        m.skipWeight()
        #expect(m.page == .miert && !m.hasWeight)
        m.next(); m.next(); m.next()
        await m.saveLifestyle()
        m.next()
        await m.loading?.value
        #expect(m.page == .terv && m.plan == nil && m.problem == nil)
        await m.acceptPlan()
        #expect(m.page == .osszerak)
        m.next()
        #expect(m.page == .egeszseg)
    }

    @Test func healthSkippedGoesStraightToTheCalendar() {
        let m = model(start: .egeszseg)
        m.skipHealth()
        #expect(m.page == .naptar)
        m.back()
        #expect(m.page == .egeszseg)
    }

    @Test func healthConnectedImportsAndShowsInsights() async {
        let m = model(start: .egeszseg)
        await m.connectHealth()
        #expect(m.page == .behuzas && m.imp.state == .done && m.imp.nights == 58)
        #expect(m.insights.count == 3)
        m.next()
        #expect(m.page == .latom)
    }

    @Test func theEndCallsDoneOnce() async {
        var done = 0
        let m = model(start: .naptar) { done += 1 }
        await m.connectCalendar()
        #expect(m.page == .emlek)
        m.next()
        await m.meetAtlas()
        #expect(m.page == .beszel)
        m.next()
        #expect(m.page == .rutin)
        await m.finish()
        #expect(done == 1)
    }

    @Test func copyNeverSaysTheOldNames() {
        for s in PAuthCopy.all { #expect(!s.contains("Mezo") && !s.contains("Boop")) }
        #expect(piThousands(2050) == "2\u{00A0}050" && piThousands(850) == "850" && piThousands(12345) == "12\u{00A0}345")
    }
}
