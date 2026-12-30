import Foundation
import Testing
@testable import BoopCore

/// „Mozgást észleltem" (`mezo-r36n9.547`): when a question is asked, and above all when it is not.
struct MovementDetectorTests {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    /// Age 40, resting 60 → the bar is 60 + 40 % × 120 = 108.
    let body = MovementDetector.Body(age: 40, restingHr: 60)
    var now: Date { at(20, 0) }

    func at(_ h: Int, _ m: Int, day: Int = 27, month: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: month, day: day, hour: h, minute: m))!
    }
    /// `count` minutes from `start`, the pulse read every `every` minutes (a ring reads about every five).
    func run(_ start: Date, _ count: Int, hr: Double?, steps: Double, every: Int = 1, kcal: Double = 5) -> [MovementMinute] {
        (0..<count).map { i in
            MovementMinute(start: start.addingTimeInterval(Double(i) * 60), steps: steps, hr: i % every == 0 ? hr : nil, kcal: kcal)
        }
    }
    func open(_ minutes: [MovementMinute], body: MovementDetector.Body? = nil, workouts: [MovementBlock] = [],
              busy: [DateInterval] = [], sleep: [DateInterval] = [], answered: [DateInterval] = [], now: Date? = nil) -> DetectedMovement? {
        MovementDetector.waiting(minutes: minutes, body: body ?? self.body, blocks: workouts, busy: busy, sleep: sleep,
                              answered: answered, now: now ?? self.now, calendar: cal).first
    }
    func block(_ kind: MovementBlock.Kind, _ start: Date, _ minutes: Int, activity: String? = nil, avgHr: Int? = nil,
               kcal: Int? = nil, end: Bool = true) -> MovementBlock {
        MovementBlock(id: "\(kind)-\(start.timeIntervalSince1970)", kind: kind, activity: activity, startAt: start,
                      endAt: end ? start.addingTimeInterval(Double(minutes) * 60) : nil, minutes: minutes,
                      energy: kcal.map { .init(kcal: $0, source: .watch) }, avgHr: avgHr)
    }

    // MARK: - What is noticed

    @Test func aWalkWithRaisedPulseAndStepsIsNoticedOnce() throws {
        let m = try #require(open(run(at(17, 0), 40, hr: 118, steps: 100)))
        #expect(m == DetectedMovement(start: at(17, 0), end: at(17, 40), guess: .walking, avgHr: 118, kcal: 200))
        #expect(m.minutes == 40)
    }

    @Test func from140StepsAMinuteItIsARun() {
        #expect(open(run(at(17, 0), 20, hr: 150, steps: 160))?.guess == .running)
        #expect(open(run(at(17, 0), 20, hr: 150, steps: 139))?.guess == .walking)
    }

    @Test func aRingsSparsePulseStillCoversTheWalk() {
        #expect(open(run(at(17, 0), 40, hr: 118, steps: 100, every: 5))?.minutes == 40)
        // one reading at the start says nothing about the half hour after it
        #expect(open(run(at(17, 0), 40, hr: 118, steps: 100, every: 40)) == nil)
    }

    @Test func aGapUpToThreeMinutesIsBridgedALongerOneEndsIt() {
        let first = run(at(17, 0), 12, hr: 118, steps: 100)
        let bridged = first + run(at(17, 12), 3, hr: 90, steps: 0) + run(at(17, 15), 12, hr: 118, steps: 100)
        #expect(open(bridged)?.start == at(17, 0))
        #expect(open(bridged)?.end == at(17, 27))
        let split = first + run(at(17, 12), 4, hr: 90, steps: 0) + run(at(17, 16), 12, hr: 118, steps: 100)
        #expect(open(split)?.start == at(17, 0))    // the earliest one first
    }

    @Test func nineMinutesIsNotEnough() {
        #expect(open(run(at(17, 0), 9, hr: 118, steps: 100)) == nil)
        #expect(open(run(at(17, 0), 10, hr: 118, steps: 100)) != nil)
        // short bursts bridged together are not ten minutes of movement
        let bursts = (0..<6).flatMap { run(at(17, 4 * $0), 1, hr: 118, steps: 100) + run(at(17, 4 * $0 + 1), 3, hr: 90, steps: 0) }
        #expect(open(bursts) == nil)
    }

    @Test func stepsWithoutARaisedPulseNeverAsk() {
        #expect(open(run(at(17, 0), 40, hr: 107, steps: 100)) == nil)     // under the bar
        #expect(open(run(at(17, 0), 40, hr: 108, steps: 100)) != nil)
        #expect(open(run(at(17, 0), 40, hr: nil, steps: 100)) == nil)
    }

    // MARK: - Raised pulse without steps (`mezo-r36n9.587`): skiing, cycling, rowing, before the ring's workout arrives

    @Test func twentyMinutesOfRaisedPulseWithoutStepsAsksWhatItWas() throws {
        let m = try #require(open(run(at(14, 0), 60, hr: 125, steps: 3)))
        #expect(m == DetectedMovement(start: at(14, 0), end: at(15, 0), guess: .other, avgHr: 125, kcal: 300))
        #expect(open(run(at(14, 0), 20, hr: 125, steps: 0)) != nil)
        #expect(open(run(at(14, 0), 15, hr: 125, steps: 0)) == nil)       // a stair climb, a quarrel
        #expect(open(run(at(14, 0), 60, hr: 107, steps: 0)) == nil)       // under the bar
        // two single readings of a sparse pulse (two stair climbs) are not twenty minutes
        let climbs = run(at(14, 0), 1, hr: 125, steps: 0) + run(at(14, 15), 1, hr: 125, steps: 0) + run(at(15, 0), 1, hr: 80, steps: 0)
        #expect(open(climbs) == nil)
    }

    @Test func aRingsFiveMinutePulseIsEnough() {
        #expect(open(run(at(14, 0), 60, hr: 125, steps: 0, every: 5))?.minutes == 60)
    }

    @Test func aLiftBetweenTwoRunsIsBridgedButMostOfTheTimeMustBeRaised() {
        let two = run(at(14, 0), 20, hr: 125, steps: 0) + run(at(14, 20), 10, hr: 90, steps: 0) + run(at(14, 30), 20, hr: 125, steps: 0)
        #expect(open(two)?.start == at(14, 0) && open(two)?.end == at(14, 50))
        let apart = run(at(14, 0), 20, hr: 125, steps: 0) + run(at(14, 20), 15, hr: 90, steps: 0) + run(at(14, 35), 20, hr: 125, steps: 0)
        #expect(open(apart)?.end == at(14, 20))
        // five raised minutes in every quarter of an hour are no movement
        let flicker = (0..<8).flatMap { run(at(14, 0).addingTimeInterval(Double($0) * 900), 5, hr: 125, steps: 0)
            + run(at(14, 5).addingTimeInterval(Double($0) * 900), 10, hr: 90, steps: 0) }
        #expect(open(flicker) == nil)
    }

    /// The ring's pulse arrives in batches: the newest reading may be the middle of the movement.
    @Test func aStillRunningOneWaitsForACalmReadingOrTwoHours() {
        let skiing = run(at(14, 0), 60, hr: 125, steps: 0)
        #expect(open(skiing, now: at(15, 30)) == nil)
        #expect(open(skiing + run(at(15, 0), 20, hr: 85, steps: 0), now: at(15, 30)) != nil)
        #expect(open(skiing + run(at(15, 0), 10, hr: 85, steps: 0), now: at(15, 30)) == nil)
        #expect(open(skiing, now: at(17, 0)) != nil)
    }

    @Test func aWalkIsStillOneQuestionWithItsOwnKind() {
        // the pulse stays up for ten minutes after it
        let walk = run(at(17, 0), 40, hr: 118, steps: 100) + run(at(17, 40), 10, hr: 112, steps: 0)
        let asked = MovementDetector.waiting(minutes: walk, body: body, blocks: [], busy: [], sleep: [], answered: [], now: now, calendar: cal)
        #expect(asked.map(\.guess) == [.walking] && asked.first?.end == at(17, 40))
    }

    @Test func aFewStepsInALongOneAreNotASecondQuestion() {
        let day = run(at(14, 0), 12, hr: 118, steps: 80) + run(at(14, 12), 78, hr: 125, steps: 0)
        let asked = MovementDetector.waiting(minutes: day, body: body, blocks: [], busy: [], sleep: [], answered: [], now: now, calendar: cal)
        #expect(asked.count == 1 && asked.first?.guess == .other && asked.first?.minutes == 90)
    }

    /// The walk to the lift is noticed first; the ring hands the rest of the day over hours later.
    @Test func aShortWalkAtItsStartDoesNotSilenceTheDay() {
        let walk = run(at(9, 0), 12, hr: 118, steps: 80), day = walk + run(at(9, 12), 228, hr: 125, steps: 0)
        let early = DateInterval(start: at(9, 0), end: at(9, 12))
        #expect(open(walk, now: at(9, 40))?.guess == .walking)
        #expect(open(day, now: at(13, 20)).map { $0.guess == .walking && $0.minutes == 12 } == true, "until the long one is over")
        let calm = day + run(at(13, 0), 20, hr: 85, steps: 0)
        for m in [open(calm, now: at(13, 30)), open(calm, answered: [early]), open(calm, workouts: [block(.sport, at(9, 0), 12, activity: "walking")]),
                  open(calm, busy: [early]), open(calm, workouts: [block(.health, at(9, 0), 12, activity: "walking", avgHr: 118)])] {
            #expect(m?.start == at(9, 0) && m?.end == at(13, 0) && m?.guess == .other)
        }
    }

    @Test func oneQuestionForOneTimeAlsoWithTheRingsWorkoutInside() {
        let day = run(at(9, 0), 240, hr: 125, steps: 0) + run(at(13, 0), 20, hr: 85, steps: 0)
        func asked(_ b: MovementBlock) -> [DetectedMovement] {
            MovementDetector.waiting(minutes: day, body: body, blocks: [b], busy: [], sleep: [], answered: [], now: now, calendar: cal)
        }
        #expect(asked(block(.health, at(9, 0), 12, activity: "walking", avgHr: 118)).map(\.minutes) == [240])
        // a sport the ring named inside it names the whole
        let named = asked(block(.health, at(9, 30), 30, activity: "skiing"))
        #expect(named.map(\.minutes) == [240] && named.first?.guess == .skiing)
        #expect(asked(block(.health, at(9, 30), 90, activity: "skiing")).map(\.minutes) == [90])
    }

    /// He logged the warm-up and the ring filed it too: known once, not twice.
    @Test func theSameKnownTimeCountsOnce() {
        let hour = run(at(14, 0), 60, hr: 125, steps: 0), warmUp = [block(.sport, at(14, 0), 10), block(.health, at(14, 0), 10, activity: "rowing")]
        #expect(open(hour, workouts: warmUp, busy: [DateInterval(start: at(14, 0), end: at(14, 10))])?.minutes == 60)
    }

    /// The ring filed only the first quarter of a brisk walk: the whole is still a walk (it raises no food budget).
    @Test func aWalkTheRingFiledInPartKeepsItsKind() {
        let walk = run(at(17, 0), 45, hr: 118, steps: 100)
        let m = open(walk, workouts: [block(.health, at(17, 0), 15, activity: "walking", avgHr: 95)])
        #expect(m?.guess == .walking && m?.start == at(17, 0) && m?.end == at(17, 45))
        // but a walk he logged, however short he said it was, does not come back as raised pulse
        #expect(open(walk, workouts: [block(.sport, at(17, 0), 10, activity: "walking")]) == nil)
    }

    @Test func aWalkHomeFromALoggedSessionIsStillNoticed() {
        let gym = run(at(16, 0), 60, hr: 125, steps: 0), home = run(at(17, 5), 25, hr: 118, steps: 100)
        let asked = open(gym + home, workouts: [block(.gym, at(16, 0), 60)])
        #expect(asked?.start == at(17, 5) && asked?.guess == .walking)
    }

    /// The ring files short calm walks by itself, also between two runs on the slope.
    @Test func aRingsOwnStrollInsideALongOneDoesNotSilenceIt() {
        let skiing = run(at(14, 0), 90, hr: 125, steps: 0)
        #expect(open(skiing, workouts: [block(.health, at(14, 40), 10, activity: "walking", avgHr: 95)])?.minutes == 90)
        #expect(open(skiing, workouts: [block(.health, at(14, 5), 60, activity: "walking", avgHr: 95)]) == nil)
    }

    @Test func whatIsKnownSilencesThePulseToo() {
        let skiing = run(at(14, 0), 60, hr: 125, steps: 0)
        #expect(open(skiing, workouts: [block(.sport, at(14, 10), 40, activity: "skiing")]) == nil)
        #expect(open(skiing, busy: [DateInterval(start: at(14, 30), end: at(15, 0))]) == nil)
        #expect(open(skiing, sleep: [DateInterval(start: at(14, 30), end: at(15, 0))]) == nil)
        #expect(open(skiing, answered: [DateInterval(start: at(14, 0), end: at(14, 40))]) == nil)
        #expect(open(skiing, body: .init(age: nil, restingHr: 60)) == nil)
        // the ring's own workout, once it is there, asks instead with its own name and times
        let named = open(skiing, workouts: [block(.health, at(14, 5), 50, activity: "skiing")])
        #expect(named?.guess == .skiing && named?.start == at(14, 5))
        // and it never asks again about the time he already answered
        #expect(open(skiing, workouts: [block(.health, at(14, 5), 50, activity: "skiing")],
                     answered: [DateInterval(start: at(14, 0), end: at(15, 0))]) == nil)
    }

    @Test func withoutEnergyThereIsNoInventedNumber() {
        #expect(open(run(at(17, 0), 20, hr: 118, steps: 100, kcal: 0))?.kcal == nil)
    }

    /// What the server accepts: 1–5000 kcal, at most 600 minutes. A refused answer would be lost for good.
    @Test func theSavedNumbersStayWithinWhatTheServerTakes() {
        let small = DetectedMovement(start: at(17, 0), end: at(17, 40), guess: .walking, kcal: 20)
        #expect(small.kcal(for: 5) == nil && small.kcal(for: 40) == 20)
        let long = DetectedMovement(start: at(6, 0), end: at(18, 0), guess: .hike, kcal: 6000)
        #expect(long.loggedMinutes == 600 && long.kcal(for: 720) == 5000)
    }

    // MARK: - When it stays silent

    @Test func itWaitsTwentyMinutesAfterTheEnd() {
        let walk = run(at(17, 0), 40, hr: 118, steps: 100)
        #expect(open(walk, now: at(17, 59)) == nil)
        #expect(open(walk, now: at(18, 0)) != nil)
        #expect(open([], workouts: [block(.health, at(17, 0), 40, activity: "volleyball")], now: at(17, 59)) == nil)
    }

    @Test func unknownAgeOrPulseSilencesOnlyTheDetectedOne() {
        let walk = run(at(17, 0), 40, hr: 118, steps: 100)
        #expect(open(walk, body: .init(age: nil, restingHr: 60)) == nil)
        #expect(open(walk, body: .init(age: 40, restingHr: nil)) == nil)
        #expect(open(walk, body: .init(age: nil, restingHr: nil),
                     workouts: [block(.health, at(9, 0), 30, activity: "swimming")])?.guess == .swim)
    }

    @Test func anythingAlreadyKnownInThatTimeSilencesIt() {
        let walk = run(at(17, 0), 40, hr: 118, steps: 100)
        #expect(open(walk, workouts: [block(.gym, at(16, 30), 45)]) == nil)
        #expect(open(walk, workouts: [block(.sport, at(17, 30), 60, end: false)]) == nil)   // no end: start + minutes
        #expect(open(walk, busy: [DateInterval(start: at(17, 20), end: at(23, 0))]) == nil)  // a workout running or queued
        #expect(open(walk, sleep: [DateInterval(start: at(17, 35), end: at(18, 30))]) == nil)
        #expect(open(walk, workouts: [block(.gym, at(15, 0), 60)]) != nil)
    }

    @Test func anAnsweredOneNeverComesBackEvenIfTheRingSeesItLonger() {
        let answered = [DateInterval(start: at(17, 0), end: at(17, 40))]
        #expect(open(run(at(17, 2), 40, hr: 118, steps: 100), answered: answered) == nil)
        #expect(open([], workouts: [block(.health, at(16, 55), 95, activity: "walking")], answered: answered) == nil)
        // a few shared minutes are not the same movement
        #expect(open(run(at(17, 35), 40, hr: 118, steps: 100), answered: answered) != nil)
    }

    // MARK: - Imported workouts

    @Test func anUnloggedHealthWorkoutAsksWithItsOwnKind() throws {
        let m = try #require(open([], workouts: [block(.health, at(7, 5), 45, activity: "cycling", avgHr: 131, kcal: 340)]))
        #expect(m == DetectedMovement(start: at(7, 5), end: at(7, 50), guess: .bike, avgHr: 131, kcal: 340))
        #expect(open([], workouts: [block(.health, at(7, 5), 9, activity: "cycling")]) == nil)
        #expect(open([], workouts: [block(.health, at(7, 5), 45, activity: "strength")])?.guess == .other)
        #expect(open([], workouts: [block(.sport, at(7, 5), 45, activity: "cycling")]) == nil)
    }

    /// A ring files every short stroll as a workout by itself: without a sport's name it asks only with a raised pulse.
    @Test func aRingsOwnStrollAsksOnlyWithARaisedPulse() {
        func asks(_ activity: String?, _ hr: Int?, body: MovementDetector.Body? = nil) -> Bool {
            open([], body: body, workouts: [block(.health, at(17, 0), 25, activity: activity, avgHr: hr)]) != nil
        }
        for name in ["walking", "other", nil] {
            #expect(!asks(name, 107))
            #expect(asks(name, 108))
            #expect(asks(name, nil))    // nothing measured: not a reason to stay silent
            #expect(asks(name, 90, body: .init(age: nil, restingHr: 60)))
        }
        #expect(asks("cycling", 90))    // a named sport is a sport at any pulse
        #expect(asks("yoga", 70))
        // sports the app has no kind for are still named ones
        for name in ["traditionalStrengthTraining", "functionalStrengthTraining", "highIntensityIntervalTraining"] {
            #expect(asks(name, 90))
        }
    }

    @Test func aSilentStrollIsNotNoticedASecondTimeFromItsSteps() {
        let stroll = block(.health, at(17, 0), 40, activity: "walking", avgHr: 100)
        #expect(open(run(at(17, 0), 15, hr: 118, steps: 100), workouts: [stroll]) == nil)
    }

    @Test func theImportedOneReplacesTheDetectedOneForTheSameTime() {
        let m = open(run(at(17, 0), 40, hr: 118, steps: 100),
                     workouts: [block(.health, at(17, 3), 41, activity: "hiking")])
        #expect(m?.guess == .hike)
        #expect(m?.start == at(17, 3))
    }

    @Test func theServersNamesBecomeKinds() {
        for (name, kind) in [("walking", SportKind.walking), ("running", .running), ("cycling", .bike), ("swimming", .swim),
                             ("hiking", .hike), ("soccer", .football), ("football", .football), ("basketball", .basketball),
                             ("tennis", .tennis), ("volleyball", .volleyball), ("yoga", .yoga), ("skiing", .skiing), ("snowboarding", .other), ("hiit", .other), ("other", .other)] {
            #expect(MovementDetector.kind(ofActivity: name) == kind, "\(name)")
        }
        #expect(MovementDetector.kind(ofActivity: nil) == .other)
    }

    // MARK: - Days

    @Test func onlyTodayAndYesterday() {
        #expect(open(run(at(0, 5, day: 26), 30, hr: 118, steps: 100)) != nil)
        #expect(open(run(at(23, 50, day: 25), 30, hr: 118, steps: 100)) == nil)   // it started the day before yesterday
        #expect(open([], workouts: [block(.health, at(18, 0, day: 25), 60, activity: "tennis")]) == nil)
    }

    @Test func aWalkOverMidnightIsOne() {
        let m = open(run(at(23, 45, day: 26), 40, hr: 118, steps: 100))
        #expect(m?.start == at(23, 45, day: 26))
        #expect(m?.minutes == 40)
    }

    @Test func theLongAutumnDayKeepsItsMinutes() {
        // 2026-10-25: 03:00 → 02:00; the walk runs over the repeated hour, yesterday starts at its own midnight
        let start = at(1, 40, day: 25, month: 10)
        let m = open(run(start, 90, hr: 118, steps: 100), now: at(12, 0, day: 26, month: 10))
        #expect(m?.minutes == 90)
        #expect(open(run(at(23, 50, day: 24, month: 10), 30, hr: 118, steps: 100), now: at(12, 0, day: 26, month: 10)) == nil)
    }

    @Test func theCardSaysTheDayAndTheClock() {
        let m = DetectedMovement(start: at(9, 5), end: at(10, 0), guess: .other)
        #expect(m.shownDay(now: now, calendar: cal) == "Ma, december 27." && m.shownClock(calendar: cal) == "9:05–10:00")
        #expect(m.shownDay(now: at(8, 0, day: 28), calendar: cal) == "Tegnap, december 27.")
        // an older one left on screen is not called yesterday
        #expect(m.shownDay(now: at(8, 0, day: 29), calendar: cal) == "December 27.")
        #expect(m.spokenWhen(now: at(8, 0, day: 29), calendar: cal).hasPrefix("december 27., "))
        // over midnight it belongs to the day it began on
        let late = DetectedMovement(start: at(23, 40), end: at(0, 20, day: 28), guess: .other)
        #expect(late.shownDay(now: at(8, 0, day: 28), calendar: cal) == "Tegnap, december 27.")
        #expect(late.shownClock(calendar: cal) == "23:40–0:20")
    }

    @Test func ageAndRestingPulse() {
        #expect(MovementDetector.Body(birthDate: "1986-12-28", pulses: [58, nil, 62, 60], on: at(12, 0), calendar: cal)
                == .init(age: 39, restingHr: 60))
        #expect(MovementDetector.Body(birthDate: "1986-12-27", pulses: [], on: at(12, 0), calendar: cal)
                == .init(age: 40, restingHr: nil))
        #expect(MovementDetector.Body(birthDate: nil, pulses: [58], on: at(12, 0), calendar: cal) == .init(age: nil, restingHr: 58))
    }
}

@MainActor
struct MovementStoreTests {
    let health = MinuteHealth()
    let defaults = UserDefaults(suiteName: "MovementStoreTests-\(UUID().uuidString)")!
    let user = UUID()
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    func at(_ h: Int, _ m: Int, day: Int = 27) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))! }

    func make(now: Date? = nil, blocks: [String: [MovementBlock]] = [:], fails: Bool = false) -> MovementStore {
        let clock = now ?? at(20, 0)
        return MovementStore(health: health, answers: MovementAnswers(store: defaults, userId: user), clock: { clock }, calendar: cal) { day in
            if fails { throw TrainFetchError.offline }
            return blocks[day] ?? []
        }
    }
    let ready = MovementStore.Context(body: .init(age: 40, restingHr: 60), busy: [])
    func walk() { health.minutes = (0..<40).map { MovementMinute(start: at(17, $0), steps: 100, hr: 118, kcal: 5) } }

    @Test func aWalkIsOfferedAndADismissedOneNeverReturnsAlsoAfterARestart() async {
        walk()
        let store = make()
        await store.refresh(ready)
        #expect(store.movement?.start == at(17, 0))
        store.close(store.movement!)
        #expect(store.movement == nil)
        await store.refresh(ready)
        #expect(store.movement == nil)
        let restarted = make(now: at(21, 0))
        await restarted.refresh(ready)
        #expect(restarted.movement == nil)
    }

    @Test func aRefreshCutOffMidwayKeepsTheQuestion() async {
        walk()
        let store = make()
        await store.refresh(ready)
        health.fails = true
        let cut = Task { await store.refresh(ready) }
        cut.cancel()
        _ = await cut.value
        #expect(store.movement != nil)
    }

    /// Locked meanwhile, Health answers nothing: that is not „nothing waits" (the notification would leave).
    @Test func anUnreadableHealthOrServerIsNoAnswer() async {
        walk()
        let store = make()
        #expect(await store.refresh(ready))
        health.fails = true
        #expect(await store.refresh(ready) == false)
        #expect(await make(fails: true).refresh(ready) == false)
    }

    /// A day on the slopes opened in the evening: morning first, the next one right after each answer.
    @Test func severalAreAskedInTheOrderOfTheDay() async throws {
        let runs = [(15, 0), (9, 30), (11, 0)].map { h, m in
            MovementBlock(id: "\(h)", kind: .health, activity: "skiing", startAt: at(h, m), endAt: at(h, m + 40), minutes: 40, avgHr: 90)
        }
        let store = make(blocks: ["2026-12-27": runs])
        await store.refresh(ready)
        let first = try #require(store.movement)
        #expect(first.start == at(9, 30))
        store.close(first)
        #expect(store.movement?.start == at(11, 0))
        store.reopen(first)
        #expect(store.movement?.start == at(9, 30))
        store.close(first)
        store.close(try #require(store.movement))
        store.close(try #require(store.movement))
        #expect(store.movement == nil)
    }

    @Test func undoBringsItBack() async throws {
        walk()
        let store = make()
        await store.refresh(ready)
        let m = try #require(store.movement)
        store.close(m)
        store.reopen(m)
        #expect(store.movement == m)
        await store.refresh(ready)
        #expect(store.movement == m)
    }

    @Test func anotherAccountHasItsOwnAnswers() async {
        walk()
        let store = make()
        await store.refresh(ready)
        store.close(store.movement!)
        #expect(MovementAnswers(store: defaults, userId: UUID()).intervals(now: at(20, 0)).isEmpty)
        #expect(MovementAnswers(store: defaults, userId: user).intervals(now: at(20, 0)).count == 1)
        #expect(MovementAnswers(store: defaults, userId: user).intervals(now: at(20, 0).addingTimeInterval(15 * 86_400)).isEmpty)
    }

    @Test func noQuestionWhenThePageMayNotAsk() async {
        walk()
        let store = make()
        await store.refresh(ready)
        #expect(store.movement != nil)
        await store.refresh(nil)   // kímélő mód, the switch off, or the day not read yet
        #expect(store.movement == nil)
    }

    @Test func withoutTheServersDayItNeitherAsksNorTakesTheQuestionAway() async {
        walk()
        let blind = make(fails: true)
        await blind.refresh(ready)
        #expect(blind.movement == nil)
    }

    @Test func unreadableHealthLeavesTheImportedOne() async {
        health.fails = true
        let ride = MovementBlock(id: "h", kind: .health, activity: "cycling", startAt: at(7, 0), endAt: at(7, 45), minutes: 45)
        let store = make(blocks: ["2026-12-27": [ride]])
        await store.refresh(ready)
        #expect(store.movement?.guess == .bike)
    }

    @Test func aLoggedSessionWithoutAClockTimeSilencesItsDayOnly() async {
        walk()
        let untimed = MovementBlock(id: "s", kind: .sport, activity: "volleyball", minutes: 60)
        let today = make(blocks: ["2026-12-27": [untimed]])
        await today.refresh(ready)
        #expect(today.movement == nil)
        let yesterday = make(blocks: ["2026-12-26": [untimed]])
        await yesterday.refresh(ready)
        #expect(yesterday.movement != nil)
    }

    @Test func aLogStillOnThePhoneCountsAsKnown() {
        let timed = SportSessionPayload(sport: "running", date: "2026-12-27", time: "17:05", durationMinutes: 30, rpe: 6)
        let untimed = SportSessionPayload(sport: "running", date: "2026-12-26", durationMinutes: 30, rpe: 6)
        func item(_ p: SportSessionPayload) -> OutboxItem {
            OutboxItem(kind: .sportSession, date: p.date, capturedAt: at(18, 0), payload: TrainPayloadCodec.encode(p))
        }
        let planned = WorkoutAsPlannedPayload(templateSessionId: UUID(), date: "2026-12-27", startedAt: at(9, 0), overrides: [])
        let other = OutboxItem(kind: .journal, date: "2026-12-27", capturedAt: at(18, 0), payload: Data())
        let queue = [item(timed), item(untimed), other,
                     OutboxItem(kind: .workoutAsPlanned, date: "2026-12-27", capturedAt: at(9, 0), payload: TrainPayloadCodec.encode(planned))]
        #expect(MovementStore.Context.queued(queue, calendar: cal) == [
            DateInterval(start: at(17, 5), end: at(17, 35)),
            DateInterval(start: at(0, 0, day: 26), end: at(0, 0)),
            DateInterval(start: at(9, 0), end: at(10, 30)),
        ])
    }

    @Test func theCalibrationSaysOnlyCounts() async throws {
        walk()
        let ride = MovementBlock(id: "h", kind: .health, activity: "cycling", startAt: at(7, 0, day: 20), endAt: at(7, 45, day: 20), minutes: 45)
        let line = try await make(blocks: ["2026-12-20": [ride]]).calibration(ready)
        // the walk's 118 is 48 % of the way from 60 to 180
        #expect(line == "days=14 body=true untimedDays=0 stepMinutes=40 pulseMinutes=40 imported+detected: 30%=1+1 40%=1+1 50%=1+0 60%=1+0")
    }

    @Test func itReadsYesterdayAndTodayAndTheSleepBetween() async {
        walk()
        health.sleep = [SleepSample(start: at(17, 30), end: at(18, 0), stage: .core, source: "x")]
        let store = make()
        await store.refresh(ready)
        #expect(store.movement == nil)
        health.sleep = [SleepSample(start: at(17, 30), end: at(18, 0), stage: .inBed, source: "x")]
        await store.refresh(ready)
        #expect(store.movement != nil)
        #expect(health.asked!.start < at(0, 0, day: 26))
    }
}

/// Only what the detector reads; everything else is empty.
final class MinuteHealth: HealthReader, @unchecked Sendable {
    var minutes: [MovementMinute] = []
    var sleep: [SleepSample] = []
    var fails = false
    private(set) var asked: DateInterval?
    struct Unreadable: Error {}
    func movementMinutes(from: Date, to: Date) async throws -> [MovementMinute] {
        asked = DateInterval(start: from, end: to)
        if fails { throw Unreadable() }
        return minutes
    }
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] { if fails { throw Unreadable() }; return sleep }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> { .init(added: [], deletedIds: [], anchor: Data()) }
    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] { [] }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> { .init(added: [], deletedIds: [], anchor: Data()) }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> {
        .init(added: [], deletedIds: [], anchor: Data())
    }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] { [] }
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? { nil }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] { [] }
}
