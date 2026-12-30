import Foundation
import Testing
import BoopCore
@testable import Boop

private final class FakeRinger: MovementRinger, @unchecked Sendable {
    var permission = true, fails = false, posted: [String] = [], cleared = 0
    struct Refused: Error {}
    func allowed() async -> Bool { permission }
    func post(title: String, body: String) async throws { if fails { throw Refused() }; posted.append(body) }
    func clear() { cleared += 1 }
}

private final class Clock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

/// „Mozgást észleltem" on the lock screen (`mezo-r36n9.587`).
@MainActor
struct MovementNotifierTests {
    private let ringer = FakeRinger()
    let defaults = UserDefaults(suiteName: "MovementNotifierTests-\(UUID().uuidString)")!
    let user = UUID()
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    func at(_ h: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: h, minute: m))! }

    func ride(_ h: Int) -> MovementBlock {
        MovementBlock(id: "\(h)", kind: .health, activity: "cycling", startAt: at(h, 0), endAt: at(h, 45), minutes: 45)
    }
    func check(_ rides: [MovementBlock], at now: Date? = nil, offline: Bool = false, busy: [DateInterval] = []) async {
        let clock = now ?? at(16, 0)
        let store = MovementStore(health: PreviewHealthReader(), answers: MovementAnswers(store: defaults, userId: user), clock: { clock }, calendar: cal) { day in
            if offline { throw TrainFetchError.offline }
            return day == "2026-12-27" ? rides : []
        }
        await notifier(clock).check(store: store) { busy }
    }
    func notifier(_ now: Date) -> MovementNotifier {
        MovementNotifier(userId: user, ringer: ringer, defaults: defaults, clock: { now }, calendar: cal)
    }
    func ready(resting: Bool = false) {
        MovementBasis(body: .init(age: 40, restingHr: 60), resting: resting, savedAt: at(8, 0)).save(user, in: defaults)
    }

    @Test func aNewMovementIsToldOnce() async {
        ready()
        await check([ride(14)])
        await check([ride(14)], at: at(17, 0))
        #expect(ringer.posted == ["Ma 14:00 és 14:45 között. Mi volt ez?"])
        await check([ride(14), ride(17)], at: at(19, 0))
        #expect(ringer.posted.count == 2)
    }

    @Test func itStaysSilentWhenItMayNotAsk() async {
        await check([ride(14)])                              // Ma has not looked on this phone yet
        ready(resting: true)
        await check([ride(14)])                              // kímélő mód
        ready()
        await check([ride(14)], at: at(21, 30))              // the evening
        await check([ride(14)], busy: [DateInterval(start: at(14, 0), end: at(15, 0))])
        ringer.permission = false
        await check([ride(14)])
        ringer.permission = true
        defaults.set(false, forKey: MovementNotifier.switchKey)
        await check([ride(14)])
        #expect(ringer.posted.isEmpty)
        defaults.set(true, forKey: MovementNotifier.switchKey)
        await check([ride(14)])
        #expect(ringer.posted.count == 1, "nothing silent above counts as told")
    }

    @Test func aRefusedOneIsTriedAgain() async {
        ready()
        ringer.fails = true
        await check([ride(14)])
        ringer.fails = false
        await check([ride(14)])
        #expect(ringer.posted.count == 1)
    }

    /// The system may freeze a check and let it go on hours later.
    @Test func aCheckThatEndsInTheEveningStaysSilent() async {
        ready()
        let time = Clock(at(20, 50))
        let store = MovementStore(health: PreviewHealthReader(), answers: MovementAnswers(store: defaults, userId: user), clock: { time.now }, calendar: cal) { day in
            day == "2026-12-27" ? [ride(14)] : []
        }
        await MovementNotifier(userId: user, ringer: ringer, defaults: defaults, clock: { time.now }, calendar: cal).check(store: store) {
            time.now = at(23, 0)
            return []
        }
        #expect(ringer.posted.isEmpty)
        await check([ride(14)], at: at(20, 55))
        #expect(ringer.posted.count == 1, "it was not counted as told")
    }

    /// Frozen and let go on later, the world may have changed: the app is open, somebody else is signed in, kímélő mód is on.
    @Test func aCheckThatNoLongerAppliesSaysNothingAndCountsAsNothing() async {
        func run(allowed: Bool = true, meanwhile: @escaping () -> Void = {}) async {
            let now = at(16, 0)
            let store = MovementStore(health: PreviewHealthReader(), answers: MovementAnswers(store: defaults, userId: user), clock: { now }, calendar: cal) { day in
                day == "2026-12-27" ? [ride(14)] : []
            }
            await MovementNotifier(userId: user, ringer: ringer, defaults: defaults, clock: { now }, calendar: cal, applies: { allowed })
                .check(store: store) { meanwhile(); return [] }
        }
        ready()
        await run(allowed: false)
        await run { ready(resting: true) }
        ready()
        await run { defaults.set(false, forKey: MovementNotifier.switchKey) }
        defaults.set(true, forKey: MovementNotifier.switchKey)
        #expect(ringer.posted.isEmpty && ringer.cleared == 0)
        await run()
        #expect(ringer.posted.count == 1, "it was not counted as told")
    }

    @Test func whatHeSawOnMaIsNotTold() async {
        ready()
        notifier(at(15, 30)).seen([DetectedMovement(start: at(14, 0), end: at(14, 45), guess: .bike)])
        await check([ride(14)])
        #expect(ringer.posted.isEmpty && ringer.cleared == 1)
    }

    @Test func anAnsweredOneIsTakenOffTheLockScreenButNotForAFailedRead() async {
        ready()
        await check([ride(14)])
        await check([], offline: true)
        #expect(ringer.cleared == 0)
        await check([])
        #expect(ringer.cleared == 1)
    }

    @Test func aTapOpensMa() {
        _ = RitmusRouter.shared.takeDestination()
        ReminderPresenter.shared.handleTap(route: MovementNotifier.route)
        #expect(RitmusRouter.shared.takeDestination() == .nap(.ma))
        #expect(ReminderPresenter.presentation(for: MovementNotifier.id) == [])
    }
}
