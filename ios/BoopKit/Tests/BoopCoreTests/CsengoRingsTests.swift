import Foundation
import Testing
@testable import BoopCore

/// When the phone rings for the bell's two loud to-dos (mezo-r36n9.460): the menu and the weigh-in.
struct CsengoRingsTests {
    static let cal = CsengoRulesTests.cal
    static func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date { CsengoRulesTests.at(y, m, d, h, min) }
    static func rings(menu: EvadMenuStatus? = nil, weighIns: [String] = ["2026-12-14", "2026-12-15"], wall: Date? = nil,
                      now: Date) -> [CsengoRing] {
        csengoRings(menu: menu, weighInDates: weighIns, minWeighInDays: 2, wallMenuRing: wall, now: now, calendar: cal)
    }

    @Test func menuRingsMenuTimePlus30() throws {
        let r = Self.rings(menu: CsengoRulesTests.menu("none"), now: Self.at(2026, 12, 14, 10))
        let ring = try #require(r.first)
        #expect(r.count == 1)
        #expect(ring.id == "csengo-menu-2026-12-21" && ring.at == Self.at(2026, 12, 19, 18, 30))
        #expect(ring.title == "Kész a jövő heti menü" && ring.body == "Nézd át, és hagyd jóvá." && ring.route == "csengo:menu")
    }

    @Test func noMenuRingWhenApprovedOrPast() {
        #expect(Self.rings(menu: CsengoRulesTests.menu("approved"), now: Self.at(2026, 12, 14, 10)).isEmpty)
        #expect(Self.rings(menu: CsengoRulesTests.menu("proposed"), now: Self.at(2026, 12, 19, 19)).isEmpty, "already rang")
        #expect(Self.rings(menu: CsengoRulesTests.menu("none", day: nil), now: Self.at(2026, 12, 14, 10)).isEmpty)
    }

    @Test func menuRingSkippedNearWallRing() {
        let m = CsengoRulesTests.menu("none")
        #expect(Self.rings(menu: m, wall: Self.at(2026, 12, 19, 19), now: Self.at(2026, 12, 14, 10)).isEmpty)
        #expect(Self.rings(menu: m, wall: Self.at(2026, 12, 20, 21), now: Self.at(2026, 12, 14, 10)).count == 1)
    }

    @Test func weighInRingsTonightAt20() throws {
        let r = Self.rings(weighIns: ["2026-12-14"], now: Self.at(2026, 12, 16, 10))
        let first = try #require(r.first)
        #expect(first.id == "csengo-meres-2026-12-16" && first.at == Self.at(2026, 12, 16, 20) && first.route == "csengo:suly")
        #expect(first.title == "Holnap reggel mérj" && first.body == "A heti tanuláshoz még kell egy mérés.")
    }

    @Test func weighInPreSchedulesRemainingEvenings() {
        let r = Self.rings(weighIns: [], now: Self.at(2026, 12, 14, 10))
        #expect(r.map(\.at) == [16, 17, 18, 19].map { Self.at(2026, 12, $0, 20) })
    }

    @Test func weighInNowPlusMinuteBefore22() {
        #expect(Self.rings(weighIns: [], now: Self.at(2026, 12, 16, 20, 30)).first?.at == Self.at(2026, 12, 16, 20, 31))
        #expect(Self.rings(weighIns: [], now: Self.at(2026, 12, 16, 22)).first?.at == Self.at(2026, 12, 17, 20))
        #expect(Self.rings(weighIns: [], now: Self.at(2026, 12, 20, 10)).isEmpty, "Sunday: nothing left this week")
    }

    @Test func noWeighInRingWhenEnough() {
        #expect(Self.rings(now: Self.at(2026, 12, 16, 10)).isEmpty)
    }
}
