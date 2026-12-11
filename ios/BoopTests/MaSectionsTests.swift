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

/// The Szakértők row (mezo-r36n9.362): right under Boop's message, today only, only when the server has experts.
struct MaSzakertokSectionTests {
    @Test func testSections_insertsSzakertokAfterBoop_whenTodayAndAvailable() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: true, rutin: nil, hasProblem: false, hasSzakertok: true)
                == [.boop, .szakertok, .tanulas, .napCarousel, .timeline])
    }
    @Test func testSections_noSzakertok_onPastDay() {
        #expect(maSections(isToday: false, hasBrief: true, hasTanulasCard: false, rutin: nil, hasProblem: false, hasSzakertok: true)
                == [.boop, .napCarousel, .timeline])
    }
    @Test func testSections_noSzakertok_whenUnavailable() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: false, rutin: nil, hasProblem: false, hasSzakertok: false)
                == [.boop, .napCarousel, .timeline])
    }
    @Test func testSections_szakertokShowsWithoutBrief() {
        #expect(maSections(isToday: true, hasBrief: false, hasTanulasCard: false, rutin: nil, hasProblem: false, hasSzakertok: true)
                == [.szakertok])
    }
}

struct MaHeadDateTests {
    @Test func monthAndDayCapitalised() {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 10; c.hour = 12
        let d = Calendar(identifier: .gregorian).date(from: c)!
        #expect(maHeadDate(d) == "Dec. 10., Csütörtök")
    }
}

struct MaSzokasokSectionTests {
    @Test func szokasokSitsUnderSzakertok() {
        #expect(maSections(isToday: true, hasBrief: true, hasTanulasCard: true, rutin: nil, hasProblem: false,
                           hasSzakertok: true, hasSzokasok: true)
                == [.boop, .szakertok, .szokasok, .tanulas, .napCarousel, .timeline])
        #expect(maSections(isToday: true, hasBrief: false, hasTanulasCard: false, rutin: nil, hasProblem: false,
                           hasSzokasok: true) == [.szokasok])
    }
    @Test func szokasokTodayOnly() {
        #expect(!maSections(isToday: false, hasBrief: true, hasTanulasCard: false, rutin: nil, hasProblem: false,
                            hasSzokasok: true).contains(.szokasok))
    }
}
