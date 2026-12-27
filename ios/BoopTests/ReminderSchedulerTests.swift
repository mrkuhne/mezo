import Foundation
import SwiftUI
import Testing
import BoopCore
@testable import Boop

fileprivate final class FakeAlarms: AlarmScheduling, @unchecked Sendable {
    var auth: AlarmAuth
    var grants = true
    var requests = 0
    /// What the system holds, by alarm id.
    var held: [String: ReminderOccurrence] = [:]
    var scheduled: [ReminderOccurrence] { held.values.sorted { ($0.fireAt, $0.key) < ($1.fireAt, $1.key) } }
    var scheduleCalls = 0
    var cancelled: [String] = []
    /// Ids ringing right now.
    var alerting: Set<String> = []
    var failWith: AlarmArmError?
    var active = 0
    var overlapped = false
    var delay: Duration = .zero
    var losesAll = false
    var unreadable = false
    init(_ auth: AlarmAuth = .allowed) { self.auth = auth }

    func authorization() async -> AlarmAuth { auth }
    func requestAuthorization() async -> AlarmAuth {
        requests += 1
        auth = grants ? .allowed : .denied
        return auth
    }
    func schedule(_ o: ReminderOccurrence, title: String, secondaryTitle: String, tint: Color) async throws {
        active += 1
        if active > 1 { overlapped = true }
        defer { active -= 1 }
        if delay > .zero { try? await Task.sleep(for: delay) }
        if let failWith { throw failWith }
        scheduleCalls += 1
        held[o.alarmId.uuidString] = o
    }
    func cancel(id: String) async {
        active += 1
        if active > 1 { overlapped = true }
        defer { active -= 1 }
        if delay > .zero { try? await Task.sleep(for: delay) }
        cancelled.append(id)
        held[id] = nil
    }
    func scheduledIds() async -> Set<String>? {
        if unreadable { return nil }
        return losesAll ? [] : Set(held.keys).union(alerting)
    }
    func alertingIds() async -> Set<String> { alerting }
}

fileprivate final class SchedCenter: ReminderCenter, @unchecked Sendable {
    var permission: ReminderPermission
    var requests: [(id: String, day: DateComponents, hour: Int, minute: Int, route: String)] = []
    var cancelled: [String] = []
    var pending: Set<String> = []
    var removedDeliveredPrefixes: [String] = []
    init(_ p: ReminderPermission = .allowed) { permission = p }
    func status() async -> ReminderPermission { permission }
    func request() async -> Bool { permission = .allowed; return true }
    func schedule(id: String, hour: Int, minute: Int, title: String, body: String) async throws {}
    func scheduleOnce(id: String, on day: DateComponents, hour: Int, minute: Int, title: String, body: String, route: String) async throws {
        requests.append((id, day, hour, minute, route))
        pending.insert(id)
    }
    func cancel(id: String) { cancelled.append(id); pending.remove(id) }
    func isPending(id: String) async -> Bool { pending.contains(id) }
    func pendingIds(withPrefix prefix: String) async -> [String] { pending.filter { $0.hasPrefix(prefix) }.sorted() }
    func removeDelivered(ids: [String]) {}
    func removeDelivered(withPrefix prefix: String) { removedDeliveredPrefixes.append(prefix) }
}

@MainActor
struct ReminderSchedulerTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.current
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()
    var now: Date { cal.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 6))! }

    func store() -> ReminderStore {
        let n = now
        return ReminderStore(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("rsch-\(UUID().uuidString)/reminders.json"), clock: { n }, calendar: cal)
    }

    fileprivate func scheduler(_ s: ReminderStore, _ a: FakeAlarms, _ c: SchedCenter) -> ReminderScheduler {
        let n = now
        return ReminderScheduler(store: s, alarms: a, center: c, clock: { n }, calendar: cal)
    }

    func alarmReminder(hour: Int = 8) -> Reminder {
        Reminder(title: "Ébresztő", hour: hour, minute: 0, repeats: .daily, strength: .alarm)
    }
    func noteReminder() -> Reminder { Reminder(title: "Víz", hour: 9, minute: 0, repeats: .daily) }

    @Test func refreshClearsAndReaddsTheFamily() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder(), n = noteReminder()
        s.upsert(r); s.upsert(n)
        c.pending = ["boop.rem.stale.2026-01-01", "other.keep"]
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        await sch.refresh(askPermission: false)
        #expect(a.scheduled.count == 7)
        #expect(c.cancelled.contains("boop.rem.stale.2026-01-01"))
        #expect(!c.cancelled.contains("other.keep"))
        #expect(c.pending.filter { $0.hasPrefix("boop.rem.") }.count == 3)
        #expect(c.requests.first?.id == "boop.rem.\(n.id.uuidString).2026-11-26")
        #expect(c.requests.first?.route == "boop://emlekeztetok")
        #expect(c.requests.first?.hour == 9)
        if case .armed(let until) = sch.state[r.id] { #expect(until != nil) } else { Issue.record("alarm not armed") }
    }

    /// Emlékeztetők hidden (`mezo-r36n9.288.3`): nothing is armed, and what the family armed before is cleared.
    @Test func schedulesNothingWhileHidden() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder()); s.upsert(noteReminder())
        c.pending = ["boop.rem.stale.2026-01-01", "other.keep"]
        let n = now
        let sch = ReminderScheduler(store: s, alarms: a, center: c, clock: { n }, calendar: cal, hidden: true)
        await sch.refresh(askPermission: true)
        #expect(a.scheduled.isEmpty && a.requests == 0)
        #expect(c.requests.isEmpty)
        #expect(c.cancelled.contains("boop.rem.stale.2026-01-01") && !c.cancelled.contains("other.keep"))
        #expect(sch.state.isEmpty)
    }

    /// Emlékeztetők back (`mezo-r36n9.421.78`): a scheduler that was hidden cleared the family; the next one, not
    /// hidden, arms what the same store still holds.
    @Test func aStoredReminderArmsAgainOnceTheAreaIsBack() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder(), note = noteReminder()
        s.upsert(r); s.upsert(note)
        let n = now
        await ReminderScheduler(store: s, alarms: a, center: c, clock: { n }, calendar: cal, hidden: true)
            .refresh(askPermission: false)
        #expect(a.scheduled.isEmpty && c.requests.isEmpty)
        let back = ReminderScheduler(store: s, alarms: a, center: c, clock: { n }, calendar: cal, hidden: false)
        await back.refresh(askPermission: false)
        #expect(a.scheduled.count == 7)
        #expect(c.pending.filter { $0.hasPrefix("boop.rem.") }.count == 3)
        if case .armed = back.state[r.id] {} else { Issue.record("the stored alarm did not arm again") }
        #expect(s.file.reminders.map(\.id) == [r.id, note.id])
    }

    /// What really un-hides the ringing: the live hub's parts take the flag from the one guard, and it is off.
    @Test func theHubsSchedulerIsNotHidden() {
        let parts = ReminderHub.Parts(store: store(), alarms: FakeAlarms(), center: SchedCenter(), book: .inMemory())
        #expect(!parts.hidden)
        #expect(!HiddenAreas.isHidden(.emlekeztetok))
    }

    @Test func alarmPermissionAskedOnlyWhenAskPermission() async {
        let s = store(), a = FakeAlarms(.notDetermined), c = SchedCenter()
        s.upsert(alarmReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        #expect(a.requests == 0)
        await sch.refresh(askPermission: true)
        #expect(a.requests == 1)
        #expect(a.scheduled.count == 7)
    }

    @Test func deniedAlarmsFallBackAndSayIt() async {
        let s = store(), a = FakeAlarms(.denied), c = SchedCenter()
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        #expect(sch.state[r.id] == .fellBackToNotification)
        #expect(a.scheduled.isEmpty)
        #expect(c.requests.count == 3)
    }

    @Test func limitErrorMarksTheRow() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        a.failWith = .limit
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        if case .failed = sch.state[r.id] {} else { Issue.record("expected failed, got \(String(describing: sch.state[r.id]))") }
    }

    @Test func lostAlarmsAreMarkedAfterTheCompare() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        a.losesAll = true
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        if case .failed = sch.state[r.id] {} else { Issue.record("expected failed") }
    }

    @Test func tickedTodayIsNotArmed() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder()
        s.upsert(r)
        s.tick("\(r.id.uuidString)|2026-11-26")
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        #expect(a.scheduled.count == 6)
        #expect(!a.scheduled.contains { $0.day == "2026-11-26" })
    }

    @Test func notificationsDeniedIsSaid() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter(.denied)
        let n = noteReminder()
        s.upsert(n)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: true)
        #expect(sch.state[n.id] == .notificationsDenied)
        #expect(c.requests.isEmpty)
    }

    @Test func signOutCancelsEverything() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder()); s.upsert(noteReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        c.pending.insert("other.keep")
        await sch.signedOut()
        #expect(a.scheduled.isEmpty)
        #expect(c.pending == ["other.keep"])
        #expect(sch.state.isEmpty)
        #expect(c.removedDeliveredPrefixes == ["boop.rem."])   // what already rang leaves Notification Center too
    }

    // MARK: after sign-out (final review I3)

    @Test func aSignedOutSchedulerNeverArmsAgain() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder()); s.upsert(noteReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        await sch.signedOut()
        // a press or a trigger that still holds the old instance
        await sch.refresh(askPermission: false)
        #expect(a.scheduled.isEmpty)
        #expect(a.scheduleCalls == 7)
        #expect(c.pending.isEmpty)
    }

    @Test func aRefreshAlreadyQueuedBehindTheSignOutDoesNothing() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        a.delay = .milliseconds(3)
        s.upsert(alarmReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        sch.retire()                                  // what the hub does at once on sign-out
        let late = sch.scheduleRefresh(askPermission: false)
        await sch.signedOut()
        await late.value
        #expect(a.scheduled.isEmpty)
    }

    @Test func refreshesNeverOverlap() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        a.delay = .milliseconds(3)
        s.upsert(alarmReminder())
        let sch = scheduler(s, a, c)
        async let one: Void = sch.refresh(askPermission: false)
        async let two: Void = sch.refresh(askPermission: false)
        _ = await (one, two)
        #expect(!a.overlapped)
        #expect(a.scheduled.count == 7)
    }

    @Test func revokedLaterFallsBackOnNextRefresh() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        if case .armed = sch.state[r.id] {} else { Issue.record("expected armed") }
        a.auth = .denied
        await sch.refresh(askPermission: false)
        #expect(sch.state[r.id] == .fellBackToNotification)
        #expect(a.scheduled.isEmpty)
        #expect(c.requests.count == 3) // the first refresh armed alarms only
    }

    // MARK: a ringing alarm (final review I1)

    @Test func aRefreshNeverCancelsTheAlarmRingingNow() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        // today's ring is sounding, and an unrelated edit (or a Health wake) refreshes the family
        let ringing = a.scheduled[0].alarmId.uuidString
        a.alerting = [ringing]
        s.upsert(noteReminder())
        await sch.refresh(askPermission: false)
        #expect(!a.cancelled.contains(ringing))
        #expect(a.held[ringing] != nil)
    }

    @Test func aRingingAlarmLeftOutOfThePlanStaysUntilSilenced() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        let today = a.scheduled[0]
        a.alerting = [today.alarmId.uuidString]
        s.tick(today.key)            // today's ring left the plan (as when its moment has passed)
        await sch.refresh(askPermission: false)
        #expect(!a.cancelled.contains(today.alarmId.uuidString))
        a.alerting = []              // silenced: the next refresh tidies it away
        await sch.refresh(askPermission: false)
        #expect(a.cancelled.contains(today.alarmId.uuidString))
    }

    @Test func anUnchangedPlanLeavesTheStandingAlarmsAlone() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        await sch.refresh(askPermission: false)
        #expect(a.cancelled.isEmpty)
        #expect(a.scheduleCalls == 7)
    }

    @Test func aMovedTimeReArmsEveryRing() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        var r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        r.hour = 9
        s.upsert(r)
        await sch.refresh(askPermission: false)
        #expect(a.cancelled.count == 7)
        #expect(a.scheduled.count == 7 && a.scheduled.allSatisfy { cal.component(.hour, from: $0.fireAt) == 9 })
    }

    @Test func anAlarmTheSystemLostIsArmedAgain() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        let lost = a.scheduled[3].alarmId.uuidString
        a.held[lost] = nil
        await sch.refresh(askPermission: false)
        #expect(a.held[lost] != nil)
        #expect(a.scheduled.count == 7)
    }

    // MARK: the 24-request cap (final review I5)

    @Test func remindersTheCapCutTodayAreToldAndTheOverflowIsKept() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        let many = (0..<30).map { Reminder(title: "R\($0)", hour: 9, minute: 0, repeats: .daily) }
        many.forEach { s.upsert($0) }
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        let failedToday = many.filter { sch.state[$0.id] == .failed("Ma már nem fér több értesítés") }
        #expect(failedToday.count == 6)
        #expect(sch.todayOverflow)
        #expect(c.requests.count == 24)
    }

    @Test func theHorizonIsKeptPerKind() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        s.upsert(alarmReminder()); s.upsert(noteReminder())
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        #expect(sch.horizon.alarms == cal.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 8)))
        #expect(sch.horizon.notifications == cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 9)))
        #expect(!sch.todayOverflow)
    }

    @Test func unreadableSystemListDoesNotFailRows() async {
        let s = store(), a = FakeAlarms(), c = SchedCenter()
        a.unreadable = true
        let r = alarmReminder()
        s.upsert(r)
        let sch = scheduler(s, a, c)
        await sch.refresh(askPermission: false)
        if case .armed = sch.state[r.id] {} else { Issue.record("expected armed") }
    }
}

@MainActor @Suite(.serialized)
struct ReminderHubTests {
    let a = UUID(), b = UUID()
    func me(_ id: UUID) -> Me { Me(id: id, name: "T", email: "x@y.z", onboarded: true, timezone: "Europe/Budapest") }

    @Test func rules() {
        #expect(ReminderHub.action(for: .offline, current: a) == .keep)
        #expect(ReminderHub.action(for: .loading, current: a) == .keep)
        #expect(ReminderHub.action(for: .signedOut, current: a) == .deactivate)
        #expect(ReminderHub.action(for: .signedOut, current: nil) == .keep)
        #expect(ReminderHub.action(for: .ready(me(b)), current: a) == .activate(b))
        #expect(ReminderHub.action(for: .ready(me(a)), current: a) == .keep)
        #expect(ReminderHub.action(for: .ready(me(a)), current: nil) == .activate(a))
    }

    @Test func switchCancelsTheOldUsersAlarms() async {
        ReminderHub.deactivate()
        let alarmsA = FakeAlarms(), alarmsB = FakeAlarms()
        let center = SchedCenter()
        func make(_ id: UUID) -> ReminderHub.Parts {
            let st = ReminderStore(fileURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("hub-\(UUID().uuidString)/reminders.json"))
            st.upsert(Reminder(title: "x", hour: 23, minute: 59, repeats: .daily, strength: .alarm))
            return ReminderHub.Parts(store: st, alarms: id == a ? alarmsA : alarmsB, center: center, book: .inMemory(),
                                     hidden: false)
        }
        ReminderHub.activate(for: a, make: make)
        await ReminderHub.scheduler!.refresh(askPermission: false)
        #expect(!alarmsA.scheduled.isEmpty)
        ReminderHub.activate(for: b, make: make)
        await ReminderHub.scheduler!.refresh(askPermission: false)
        #expect(alarmsA.scheduled.isEmpty && !alarmsA.cancelled.isEmpty)
        #expect(!alarmsB.scheduled.isEmpty)
        // offline keeps B's alarms
        ReminderHub.apply(.offline)
        await ReminderHub.scheduler!.refresh(askPermission: false)
        #expect(!alarmsB.scheduled.isEmpty)
        ReminderHub.apply(.signedOut)
        #expect(ReminderHub.scheduler == nil)
        ReminderHub.deactivate()
    }

    // MARK: one headless scheduler, chained before the live one (final review I4, I6)

    func headlessParts(_ id: UUID) -> HeadlessContext.Parts {
        HeadlessContext.parts(userId: id, base: FileManager.default.temporaryDirectory.appendingPathComponent("hub-headless-\(UUID().uuidString)"))!
    }

    @Test func headlessPressesShareOneScheduler() {
        ReminderHub.deactivate()
        let p = headlessParts(a)
        let one = HeadlessContext.scheduler(for: p, alarms: FakeAlarms(), center: SchedCenter(), book: .inMemory())
        let two = HeadlessContext.scheduler(for: p, alarms: FakeAlarms(), center: SchedCenter(), book: .inMemory())
        #expect(one === two)
        HeadlessContext.invalidate()
    }

    @Test func theLiveSchedulerStartsAfterTheHeadlessOnesWork() async {
        ReminderHub.deactivate()
        let alarms = FakeAlarms()          // the same system alarms for both: an overlap would show here
        alarms.delay = .milliseconds(3)
        let center = SchedCenter()
        let p = headlessParts(a)
        p.store.upsert(Reminder(title: "x", hour: 23, minute: 59, repeats: .daily, strength: .alarm))
        let headless = HeadlessContext.scheduler(for: p, alarms: alarms, center: center, book: .inMemory())
        let pressed = headless.scheduleRefresh(askPermission: false)      // an alarm's „Kész” still re-arming
        ReminderHub.activate(for: a) { _ in
            ReminderHub.Parts(store: p.store, alarms: alarms, center: center, book: .inMemory())
        }
        await ReminderHub.scheduler!.refresh(askPermission: false)
        await pressed.value
        #expect(!alarms.overlapped)
        ReminderHub.deactivate()
    }

    @Test func aColdWakeRefreshesThroughTheHeadlessScheduler() async {
        ReminderHub.deactivate()
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("hub-wake-\(UUID().uuidString)")
        let p = HeadlessContext.parts(userId: a, base: base)!
        let cached = HeadlessContext.scheduler(for: p, alarms: FakeAlarms(), center: SchedCenter(), book: .inMemory())
        #expect(HeadlessContext.activeScheduler(userId: a, base: base) === cached)
        #expect(HeadlessContext.activeScheduler(userId: nil, base: base) == nil)   // nobody signed in: nothing
        HeadlessContext.invalidate()
    }

    @Test func signOutRetiresTheOldScheduler() async {
        ReminderHub.deactivate()
        let alarms = FakeAlarms()
        func make(_ id: UUID) -> ReminderHub.Parts {
            let st = ReminderStore(fileURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("hub-retire-\(UUID().uuidString)/reminders.json"))
            st.upsert(Reminder(title: "x", hour: 23, minute: 59, repeats: .daily, strength: .alarm))
            return ReminderHub.Parts(store: st, alarms: alarms, center: SchedCenter(), book: .inMemory())
        }
        ReminderHub.activate(for: a, make: make)
        let old = ReminderHub.scheduler!
        await old.refresh(askPermission: false)
        let armed = alarms.scheduleCalls
        alarms.held = [:]                             // as if the sign-out's clear had already run
        ReminderHub.deactivate()
        await old.refresh(askPermission: false)      // e.g. ReminderActions.done captured it before the sign-out
        #expect(alarms.scheduleCalls == armed)
        #expect(alarms.scheduled.isEmpty)
    }
}

@MainActor
struct AlarmIdBookTests {
    @Test func theOldListIsMigratedAndKept() {
        let suite = "alarm-book-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        defer { d.removePersistentDomain(forName: suite) }
        d.set(["A", "B"], forKey: "boop.rem.alarmIds.u1")
        let book = AlarmIdBook(userKey: "u1", defaults: d)
        #expect(book.entries == ["A": "", "B": ""])
        #expect(d.object(forKey: "boop.rem.alarmIds.u1") == nil)
        // two books over the same user see each other's changes at once
        let other = AlarmIdBook(userKey: "u1", defaults: d)
        other.remember("C", fingerprint: "x")
        book.forget("A")
        #expect(other.entries == ["B": "", "C": "x"])
    }
}
