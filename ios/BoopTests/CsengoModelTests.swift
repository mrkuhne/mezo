import Foundation
import Testing
import BoopCore
@testable import Boop

/// The bell's model (mezo-r36n9.460): live state in, cards and the count out.
/// Its first answer is slow, so two syncs overlap unless the model runs them one at a time.
private final class SlowCsengoRinger: CsengoRinger, @unchecked Sendable {
    var calls = 0
    var pending: [String] = []
    func status() async -> ReminderPermission {
        calls += 1
        if calls == 1 { try? await Task.sleep(for: .milliseconds(150)) }
        return .allowed
    }
    func schedule(_ ring: CsengoRing) async throws { pending.append(ring.id) }
    func pendingIds(withPrefix prefix: String) async -> [String] { pending.filter { $0.hasPrefix(prefix) } }
    func cancel(ids: [String]) { pending.removeAll { ids.contains($0) } }
}

@MainActor
struct CsengoModelTests {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; c.firstWeekday = 2
        return c
    }()
    static let saturday = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 19))!
    static func model() -> CsengoModel {
        CsengoModel(state: CsengoState(url: nil, clock: { saturday }, calendar: cal), notifier: nil, clock: { saturday }, calendar: cal)
    }
    /// No weigh-in rule in these (Saturday 19:00 with no weigh-ins would add the „mérj" card).
    static func inputs(menu: EvadMenuStatus? = nil, hetedOpen: Bool = false, hetedMonday: String? = nil) -> CsengoInputs {
        CsengoInputs(menu: menu, hetedOpen: hetedOpen, hetedMonday: hetedMonday, minWeighInDays: 0)
    }
    static func menu(_ status: String) -> EvadMenuStatus {
        EvadMenuStatus(weekStart: "2026-12-21", weekId: "w1", status: status, menuDay: 5, menuTime: "18:00")
    }

    @Test func noStoresNoCards() async {
        let m = Self.model()
        await m.refresh(evad: nil, aHeted: nil, ritmus: nil, suly: nil, testadatok: nil)
        #expect(m.cards.isEmpty && m.count == 0 && m.earlier.isEmpty)
    }

    @Test func approvedMenuLeavesAtOnce() async {
        let m = Self.model()
        await m.update(Self.inputs(menu: Self.menu("proposed")))
        #expect(m.count == 1 && m.cards.first?.screen == "menu" && m.cards.first?.when == "ma 18:00")
        await m.update(Self.inputs(menu: Self.menu("approved")))
        #expect(m.count == 0 && m.cards.isEmpty)
        #expect(m.earlier.map(\.id).contains("lista-2026-12-21"))
        #expect(m.earlier.map(\.id).contains("menu-2026-12-21"), "the menu it saw open is handled now")
    }

    @Test func laterDropsCount() async {
        let m = Self.model()
        await m.update(Self.inputs(menu: Self.menu("proposed"), hetedOpen: true, hetedMonday: "2026-12-07"))
        #expect(m.count == 2)
        m.later("menu-2026-12-21")
        #expect(m.count == 1 && m.cards.map(\.screen) == ["a_heted"])
    }

    @Test func pressedCardLeavesTheList() async {
        let m = Self.model()
        await m.update(Self.inputs(hetedOpen: true, hetedMonday: "2026-12-07"))
        m.handle("heted-2026-12-07")
        #expect(m.count == 0 && m.earlier.map(\.id) == ["heted-2026-12-07"])
    }

    @Test func markAllSeenKeepsCount() async {
        let m = Self.model()
        await m.update(Self.inputs(menu: Self.menu("proposed")))
        #expect(m.cards.first?.new == true)
        m.markAllSeen()
        #expect(m.cards.first?.new == false && m.count == 1)
    }

    @Test func overlappingSyncsLeaveNoStaleRing() async {
        let ringer = SlowCsengoRinger()
        let early = Self.cal.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10))!
        let m = CsengoModel(state: CsengoState(url: nil, clock: { early }, calendar: Self.cal),
                            notifier: CsengoNotifier(ringer: ringer), clock: { early }, calendar: Self.cal)
        let first = Task { await m.update(Self.inputs(menu: Self.menu("proposed"))) }
        try? await Task.sleep(for: .milliseconds(20))
        await m.update(Self.inputs(menu: Self.menu("approved")))
        await first.value
        #expect(ringer.pending.isEmpty, "approved: no menu ring may stay armed")
    }
}
