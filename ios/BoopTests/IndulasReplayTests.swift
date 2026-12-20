import Foundation
import Testing
@testable import Boop

/// „Indulás megnézése" (plan Task 6): the replay walks the whole first run on invented data, with nothing live.
@MainActor
struct IndulasReplayTests {
    @Test func theReplayNeedsNothingLive() async {
        var done = 0
        let m = IndulasModel(name: "Teszt", driver: IndulasSample(pace: 0), start: .nem) { done += 1 }
        var guardSteps = 0
        while m.page != .rutin, guardSteps < 60 {
            guardSteps += 1
            switch m.page {
            case .nem: m.pick(sex: "M"); m.next()
            case .magassag: await m.saveProfile()
            case .suly: await m.logWeight()
            case .eletmod: await m.saveLifestyle()
            case .tempo, .cel, .alvas: await m.loading?.value; m.next()
            case .terv: await m.loading?.value; await m.acceptPlan()
            case .egeszseg: await m.connectHealth()
            case .naptar: await m.connectCalendar()
            case .atlas: await m.meetAtlas()
            default: m.next()
            }
        }
        #expect(m.page == .rutin)
        await m.finish()
        await m.finish()
        #expect(done == 1)
    }

    @Test func theRowSaysWhatItOpens() {
        #expect(PAccountSheet.replayRowTitle == "Indulás megnézése")
    }
}
