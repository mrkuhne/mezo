import Foundation
import Testing
import BoopCore
@testable import Boop

/// Page 18 opens the Rutin with the first run's answers already in it (plan Task 5).
struct IndulasRutinTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    func at(_ h: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: h, minute: m))! }

    @Test func mapsEveryAnswer() {
        let d = indulasRutinDraft(trajectory: .cut, targetKg: 68.5, tempo: .gyors, activity: .physical, wake: false, anchor: at(22, 45), calendar: cal)
        #expect(d.goal == .cut && d.paceIndex == 2 && d.activity == 2 && d.anchor == "BED" && d.bed == 1365)
        #expect(d.targetWeightKg == 68.5)
        let fresh = RutinDraft()
        #expect(d.gym == fresh.gym && d.weeks == fresh.weeks && d.wake == fresh.wake)
    }

    @Test func wakeAnchorSetsTheWakeTime() {
        let d = indulasRutinDraft(trajectory: .cut, targetKg: 70, tempo: .kimelet, activity: .desk, wake: true, anchor: at(6, 15), calendar: cal)
        #expect(d.anchor == "WAKE" && d.wake == 375 && d.paceIndex == 0 && d.activity == 0)
    }

    @Test func maintainHasNoTarget() {
        let d = indulasRutinDraft(trajectory: .maintain, targetKg: 70, tempo: .gyors, activity: .mixed, wake: true, anchor: at(7, 0), calendar: cal)
        #expect(d.goal == .maintain && d.targetWeightKg == nil && d.paceIndex == 1)
    }

    @Test func bulkIsLeanBulk() {
        let d = indulasRutinDraft(trajectory: .bulk, targetKg: 80, tempo: .kozepes, activity: .mixed, wake: true, anchor: at(7, 0), calendar: cal)
        #expect(d.goal == .leanBulk && d.targetWeightKg == 80)
    }
}
