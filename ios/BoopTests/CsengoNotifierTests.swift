import Foundation
import Testing
import BoopCore
@testable import Boop

private final class FakeCsengoRinger: CsengoRinger, @unchecked Sendable {
    var permission: ReminderPermission = .allowed
    var pending: [String] = []
    var scheduled: [CsengoRing] = []
    var cancelled: [String] = []
    func status() async -> ReminderPermission { permission }
    func schedule(_ ring: CsengoRing) async throws { scheduled.append(ring); pending.append(ring.id) }
    func pendingIds(withPrefix prefix: String) async -> [String] { pending.filter { $0.hasPrefix(prefix) } }
    func cancel(ids: [String]) { cancelled += ids; pending.removeAll { ids.contains($0) } }
}

/// The bell's notifier (mezo-r36n9.460): the waiting `csengo-` requests follow the rules' set.
@MainActor
struct CsengoNotifierTests {
    static func ring(_ id: String) -> CsengoRing {
        CsengoRing(id: "csengo-\(id)", at: Date().addingTimeInterval(3600), title: "t", body: "b", route: CsengoRoute.menu)
    }

    @Test func syncCancelsStaleAndSchedulesNew() async {
        let fake = FakeCsengoRinger()
        fake.pending = ["csengo-menu-2026-12-14", "wall-x"]
        let n = CsengoNotifier(ringer: fake)
        await n.sync([Self.ring("menu-2026-12-21")])
        #expect(fake.cancelled == ["csengo-menu-2026-12-14"], "only its own stale ids; the wall's stay")
        #expect(fake.scheduled.map(\.id) == ["csengo-menu-2026-12-21"])
    }

    @Test func emptySetCancelsEverythingOwn() async {
        let fake = FakeCsengoRinger()
        fake.pending = ["csengo-meres-2026-12-16"]
        await CsengoNotifier(ringer: fake).sync([])
        #expect(fake.cancelled == ["csengo-meres-2026-12-16"])
    }

    @Test func deniedSchedulesNothing() async {
        let fake = FakeCsengoRinger()
        fake.permission = .denied
        await CsengoNotifier(ringer: fake).sync([Self.ring("menu-2026-12-21")])
        #expect(fake.scheduled.isEmpty && fake.cancelled.isEmpty)
    }

    @Test func notDeterminedNeverPrompts() async {
        let fake = FakeCsengoRinger()
        fake.permission = .notDetermined
        await CsengoNotifier(ringer: fake).sync([Self.ring("menu-2026-12-21")])
        #expect(fake.scheduled.isEmpty)
    }
}
