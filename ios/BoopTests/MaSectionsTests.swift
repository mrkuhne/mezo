import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Ma page order in the page rhythm (mezo-r36n9.342).
struct MaSectionsTests {
    @Test func todayRunningRutin() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: true, rutin: .active(week: 7, weeks: 12), hasProblem: false)
                == [.boop, .tanulas, .rutinScene, .napCarousel, .timeline])
    }
    @Test func todayRutinNotRunning() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: true, rutin: .planned(start: "2026-12-14"), hasProblem: false)
                == [.rutinCard, .boop, .tanulas, .napCarousel, .timeline])
    }
    @Test func rutinOffShowsNoRutin() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: false, rutin: nil, hasProblem: false)
                == [.boop, .napCarousel, .timeline])
    }
    @Test func pastDayOrder() {
        #expect(maSections(isToday: false, hasBrief: true, hasTanulasCard: true, rutin: .active(week: 7, weeks: 12), hasProblem: false)
                == [.boop, .napCarousel, .timeline])
    }
    @Test func noBrief() {
        #expect(maSections(isToday: true, hasBrief: false, hasTanulasCard: true, rutin: RutinCardState.none, hasProblem: false) == [.rutinCard, .tanulas])
    }
    @Test func runningRutinShowsWithoutBrief() {
        #expect(maSections(isToday: true, hasBrief: false, hasTanulasCard: false, rutin: .active(week: 7, weeks: 12), hasProblem: false)
                == [.rutinScene])
    }
    @Test func problemNoteRightBeforeBoop() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: false, rutin: .ended, hasProblem: true)
                == [.rutinCard, .problem, .boop, .napCarousel, .timeline])
    }
}

struct MaHeadDateTests {
    @Test func monthAndDayCapitalised() {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 10; c.hour = 12
        let d = Calendar(identifier: .gregorian).date(from: c)!
        #expect(maHeadDate(d) == "Dec. 10., Csütörtök")
    }
}
