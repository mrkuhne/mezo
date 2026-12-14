import Foundation
import Testing
@testable import BoopCore

/// The bell's rules (mezo-r36n9.460): which to-dos are open now. Invented dates around Mon 2026-12-14.
struct CsengoRulesTests {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; c.firstWeekday = 2
        return c
    }()
    static func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    static func menu(_ status: String = "proposed", week: String = "2026-12-21", day: Int? = 5) -> EvadMenuStatus {
        EvadMenuStatus(weekStart: week, weekId: "w1", status: status, menuDay: day, menuTime: "18:00")
    }
    static func inputs(menu: EvadMenuStatus? = nil, hetedOpen: Bool = false, hetedMonday: String? = nil,
                       eveningDone: Bool? = nil, weighIns: [String] = ["2026-12-14", "2026-12-15"]) -> CsengoInputs {
        CsengoInputs(menu: menu, hetedOpen: hetedOpen, hetedMonday: hetedMonday, eveningDone: eveningDone,
                     weighInDates: weighIns)
    }
    static func ids(_ i: CsengoInputs, _ now: Date) -> [String] { csengoOpen(i, now: now, calendar: cal).map(\.id) }

    @Test func menuCardWhileProposedFromMenuDay() {
        let i = Self.inputs(menu: Self.menu())
        #expect(Self.ids(i, Self.at(2026, 12, 19, 19)).contains("menu-2026-12-21"))
        #expect(!Self.ids(i, Self.at(2026, 12, 18, 19)).contains("menu-2026-12-21"))
        #expect(!Self.ids(i, Self.at(2026, 12, 21, 8)).contains("menu-2026-12-21"), "the week has started")
    }

    @Test func menuCardGoneWhenApproved() throws {
        let i = Self.inputs(menu: Self.menu("approved"))
        let now = Self.at(2026, 12, 19, 19)
        #expect(Self.ids(i, now).isEmpty)
        let list = try #require(csengoListReady(Self.menu("approved"), now: now, calendar: Self.cal))
        #expect(list.id == "lista-2026-12-21" && list.kind == .lista)
        #expect(csengoListReady(Self.menu("proposed"), now: now, calendar: Self.cal) == nil)
        #expect(csengoListReady(Self.menu("approved"), now: Self.at(2026, 12, 21, 8), calendar: Self.cal) == nil)
    }

    @Test func hetedCardFollowsStore() {
        let now = Self.at(2026, 12, 14, 10)
        #expect(Self.ids(Self.inputs(hetedOpen: true, hetedMonday: "2026-12-07"), now) == ["heted-2026-12-07"])
        #expect(Self.ids(Self.inputs(hetedOpen: false, hetedMonday: "2026-12-07"), now).isEmpty)
        #expect(Self.ids(Self.inputs(hetedOpen: true, hetedMonday: nil), now).isEmpty)
    }

    @Test func esteOpensAt18() {
        #expect(Self.ids(Self.inputs(eveningDone: false), Self.at(2026, 12, 14, 17, 59)).isEmpty)
        #expect(Self.ids(Self.inputs(eveningDone: false), Self.at(2026, 12, 14, 18)) == ["este-2026-12-14"])
        #expect(Self.ids(Self.inputs(eveningDone: true), Self.at(2026, 12, 14, 20)).isEmpty)
        #expect(Self.ids(Self.inputs(eveningDone: nil), Self.at(2026, 12, 14, 20)).isEmpty, "ledger unknown: no card")
    }

    @Test func weighInOnlyWedToSatEveningsWhenShort() {
        func needs(_ dates: [String], _ now: Date) -> Bool {
            csengoNeedsWeighIn(dates: dates, min: 2, now: now, calendar: Self.cal)
        }
        let one = ["2026-12-14"]
        #expect(needs(one, Self.at(2026, 12, 16, 18)))
        #expect(!needs(one, Self.at(2026, 12, 15, 18)), "Tuesday is too early")
        #expect(!needs(one, Self.at(2026, 12, 16, 17, 59)))
        #expect(!needs(one, Self.at(2026, 12, 20, 18)), "Sunday: tomorrow is next week")
        #expect(needs(one, Self.at(2026, 12, 19, 21)), "Saturday evening")
        #expect(!needs(["2026-12-14", "2026-12-16"], Self.at(2026, 12, 17, 18)), "two days: enough")
        #expect(needs(["2026-12-14", "2026-12-14"], Self.at(2026, 12, 17, 18)), "one day twice counts once")
        #expect(needs(["2026-12-10", "2026-12-11"], Self.at(2026, 12, 17, 18)), "last week's do not count")
    }

    @Test func meresIdIsToday() {
        let ids = Self.ids(Self.inputs(weighIns: []), Self.at(2026, 12, 16, 18, 30))
        #expect(ids == ["meres-2026-12-16"])
    }

    @Test func orderIsMenuHetedEsteMeres() {
        let i = Self.inputs(menu: Self.menu(day: 2), hetedOpen: true, hetedMonday: "2026-12-07", eveningDone: false, weighIns: [])
        #expect(Self.ids(i, Self.at(2026, 12, 16, 19)) == ["menu-2026-12-21", "heted-2026-12-07", "este-2026-12-16", "meres-2026-12-16"])
    }
}
