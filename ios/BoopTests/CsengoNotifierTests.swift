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

    // Review fixes (final review 2026-12-14)

    static func meres(in seconds: TimeInterval) -> CsengoRing {
        CsengoRing(id: "csengo-meres-2026-12-16", at: Date().addingTimeInterval(seconds), title: "t", body: "b", route: CsengoRoute.suly)
    }

    @Test func catchUpRingsOnceEvenAfterRelaunch() async {
        let fake = FakeCsengoRinger()
        let book = CsengoState(url: nil)
        await CsengoNotifier(ringer: fake).sync([Self.meres(in: 60)], book: book)
        fake.pending.removeAll()   // it rang
        await CsengoNotifier(ringer: fake).sync([Self.meres(in: 60)], book: book)
        #expect(fake.scheduled.count == 1, "a ring that already went off is not armed again")
    }

    @Test func pendingCatchUpIsNotPushedLater() async {
        let fake = FakeCsengoRinger()
        let book = CsengoState(url: nil)
        let n = CsengoNotifier(ringer: fake)
        await n.sync([Self.meres(in: 60)], book: book)
        await n.sync([Self.meres(in: 110)], book: book)
        #expect(fake.scheduled.count == 1)
    }

    @Test func unknownKindKeepsItsPendingRing() async {
        let fake = FakeCsengoRinger()
        fake.pending = ["csengo-menu-2026-12-21"]
        await CsengoNotifier(ringer: fake).sync([], unknown: [.menu], book: nil)
        #expect(fake.cancelled.isEmpty)
    }

    @Test func clearAllCancelsOnlyOwn() async {
        let fake = FakeCsengoRinger()
        fake.pending = ["csengo-menu-2026-12-21", "wall-x"]
        await CsengoNotifier(ringer: fake).clearAll()
        #expect(fake.cancelled == ["csengo-menu-2026-12-21"])
    }
}
