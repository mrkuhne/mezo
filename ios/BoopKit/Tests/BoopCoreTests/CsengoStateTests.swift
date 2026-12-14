import Foundation
import Testing
@testable import BoopCore

/// The bell's small memory (mezo-r36n9.460): seen, „Később", „Korábban".
@MainActor
struct CsengoStateTests {
    static let cal = CsengoRulesTests.cal
    static func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date { CsengoRulesTests.at(y, m, d, h, min) }
    final class Clock: @unchecked Sendable { var now: Date; init(_ d: Date) { now = d } }
    static func state(_ clock: Clock, url: URL? = nil) -> CsengoState {
        CsengoState(url: url, clock: { clock.now }, calendar: cal)
    }
    static let menu = CsengoTodo(id: "menu-2026-12-21", kind: .menu)
    static let heted = CsengoTodo(id: "heted-2026-12-07", kind: .heted)

    @Test func laterHidesUntilMidnight() {
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let s = Self.state(clock)
        s.later(Self.menu.id)
        clock.now = Self.at(2026, 12, 19, 23, 59)
        #expect(s.waiting([Self.menu, Self.heted]).map(\.id) == [Self.heted.id])
        #expect(s.count([Self.menu, Self.heted]) == 1)
        clock.now = Self.at(2026, 12, 20, 0)
        #expect(s.waiting([Self.menu, Self.heted]).count == 2)
    }

    @Test func laterIsPerPeriod() {
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let s = Self.state(clock)
        s.later(Self.menu.id)
        let next = CsengoTodo(id: "menu-2026-12-28", kind: .menu)
        #expect(s.waiting([next]) == [next])
    }

    @Test func countIgnoresSeen() {
        let s = Self.state(Clock(Self.at(2026, 12, 19, 21)))
        #expect(s.isNew(Self.menu.id))
        s.markAllSeen([Self.menu, Self.heted])
        #expect(!s.isNew(Self.menu.id) && !s.isNew(Self.heted.id))
        #expect(s.count([Self.menu, Self.heted]) == 2)
    }

    @Test func reconcileMovesClosedToEarlier() {
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let s = Self.state(clock)
        s.reconcile([Self.menu, Self.heted])
        clock.now = Self.at(2026, 12, 20, 9)
        s.reconcile([Self.heted])
        let e = s.earlier(extra: [])
        #expect(e.map(\.id) == [Self.menu.id] && e.first?.kind == .menu && e.first?.at == Self.at(2026, 12, 20, 9))
    }

    @Test func handleMovesToEarlierAtOnce() {
        let s = Self.state(Clock(Self.at(2026, 12, 19, 21)))
        s.reconcile([Self.menu])
        s.handle(Self.menu.id)
        #expect(s.earlier(extra: []).map(\.id) == [Self.menu.id])
    }

    @Test func neverSeenNeverInEarlier() {
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let s = Self.state(clock)
        s.reconcile([])
        #expect(s.earlier(extra: []).isEmpty)
    }

    @Test func extraJoinsEarlierNewestFirst() {
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let s = Self.state(clock)
        s.reconcile([Self.heted]); clock.now = Self.at(2026, 12, 19, 22); s.reconcile([])
        let list = CsengoTodo(id: "lista-2026-12-21", kind: .lista, since: Self.at(2026, 12, 20, 8))
        #expect(s.earlier(extra: [list]).map(\.id) == ["lista-2026-12-21", Self.heted.id])
    }

    @Test func pruneAfter14Days() {
        let clock = Clock(Self.at(2026, 12, 1, 9))
        let s = Self.state(clock)
        s.reconcile([Self.heted]); s.reconcile([])
        clock.now = Self.at(2026, 12, 16, 9)
        s.reconcile([])
        #expect(s.earlier(extra: []).isEmpty)
    }

    @Test func roundTripsThroughJSON() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("csengo-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let clock = Clock(Self.at(2026, 12, 19, 21))
        let a = Self.state(clock, url: url)
        a.later(Self.menu.id); a.markAllSeen([Self.heted]); a.reconcile([Self.heted]); a.reconcile([])
        let b = Self.state(clock, url: url)
        #expect(b.waiting([Self.menu]).isEmpty && !b.isNew(Self.heted.id) && b.earlier(extra: []).count == 1)
    }

    // Review fixes (final review 2026-12-14)

    @Test func unknownKindStaysOpen() {
        let s = Self.state(Clock(Self.at(2026, 12, 19, 19)))
        s.reconcile([Self.menu, Self.heted])
        s.reconcile([Self.heted], known: [.heted, .este, .meres, .lista])   // the menu's store has not answered yet
        #expect(s.earlier(extra: []).isEmpty, "not loaded yet is not done")
        s.reconcile([Self.menu, Self.heted])
        #expect(s.count([Self.menu, Self.heted]) == 2)
    }

    @Test func expiredPeriodDroppedSilently() {
        let clock = Clock(Self.at(2026, 12, 17, 19))
        let s = Self.state(clock)
        s.reconcile([CsengoTodo(id: "este-2026-12-17", kind: .este), CsengoTodo(id: "meres-2026-12-17", kind: .meres)])
        clock.now = Self.at(2026, 12, 18, 8)
        s.reconcile([])
        #expect(s.earlier(extra: []).isEmpty, "a day that simply passed is not „Korábban\"")
    }

    @Test func menuGoneAfterItsWeekStartedIsDropped() {
        let clock = Clock(Self.at(2026, 12, 20, 19))
        let s = Self.state(clock)
        s.reconcile([Self.menu])
        clock.now = Self.at(2026, 12, 21, 9)
        s.reconcile([])
        #expect(s.earlier(extra: []).isEmpty)
    }

    @Test func rungRoundTripsThroughJSON() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("csengo-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let clock = Clock(Self.at(2026, 12, 16, 20))
        Self.state(clock, url: url).markRung("csengo-meres-2026-12-16", at: Self.at(2026, 12, 16, 20))
        #expect(Self.state(clock, url: url).rung("csengo-meres-2026-12-16") == Self.at(2026, 12, 16, 20))
    }
}
