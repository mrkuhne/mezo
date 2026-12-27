import SwiftUI
import Testing
import BoopCore
@testable import Boop

/// Zárás Z2–Z4 (`mezo-r36n9.421.76`): the states of the Porcelán connect steps and the Health row say what the old
/// ones said.
struct PConnectTests {
    @Test func theBackfillPageFollowsTheSync() {
        #expect(PBackfillStep.face(.idle) == .running(0))
        #expect(PBackfillStep.face(.running(progress: 0.4)) == .running(0.4))
        let some = HealthSync.Summary(nights: 3, days: 5, workouts: 1, events: 0)
        #expect(PBackfillStep.face(.done(some)) == .done(some))
        // a finished sync that brought nothing is its own page, with the way to switch sharing on
        #expect(PBackfillStep.face(.done(HealthSync.Summary(nights: 0, days: 0, workouts: 0, events: 4))) == .empty)
        #expect(PBackfillStep.face(.failed(.offline)) == .failed(.offline))
    }

    @Test func onlyTheRunningPagePromisesAFewMinutes() {
        #expect(PBackfillStep.why(.running(0.2)) != nil)
        #expect(PBackfillStep.why(.empty) == nil)
        #expect(PBackfillStep.why(.failed(.server)) == nil)
        #expect(PBackfillStep.title(.running(0)) == "Behúzom az elmúlt 60 napot")
        #expect(PBackfillStep.title(.failed(.server)) == "Megakadtam")
    }

    @Test func aRefusedCalendarIsSaidInWords() {
        #expect(PPermissionsStep.calendarLine(.denied).contains("nincs engedély"))
        #expect(!PPermissionsStep.calendarLine(.granted).contains("nincs engedély"))
    }

    @Test func onlyTheNothingIsMissingStatesWearTheTick() {
        #expect(PRoomWaiting<EmptyView>.done(napCopy(.ready)))
        #expect(PRoomWaiting<EmptyView>.done(napCopy(.noCalendar)))
        #expect(!PRoomWaiting<EmptyView>.done(napCopy(.notConnected)))
        #expect(!PRoomWaiting<EmptyView>.done(loadingCopy))
    }

    @Test func theHealthRowNamesItsAction() {
        #expect(PConnectRow.title(connected: true) == "Beérkezett adatok")
        #expect(PConnectRow.title(connected: false) == "Kössük össze az Egészséget és a naptárat")
    }
}
