import Foundation
import Testing
@testable import BoopCore

/// Anchored-read semantics: a nil anchor returns everything (`nights`, `workoutList`, `samples`), a
/// stored anchor only the `fresh*` additions and the `deleted*` uuids. Every read hands out a new anchor.
final class FakeHealth: HealthReader, @unchecked Sendable {
    var nights: [SleepSample] = []
    var days: [DayTotals] = []
    var workoutList: [WorkoutSample] = []
    var samples: [HealthMetric: [HealthSampleValue]] = [:]
    var freshSleep: [SleepSample] = [], deletedSleep: [UUID] = []
    var freshWorkouts: [WorkoutSample] = [], deletedWorkouts: [UUID] = []
    var freshSamples: [HealthMetric: [HealthSampleValue]] = [:], deletedSamples: [HealthMetric: [UUID]] = [:]
    var buckets: [HeartRateBucket] = []
    var hr: HeartRateStats?
    private(set) var froms: [Date] = []
    private(set) var dayFroms: [Date] = []
    private(set) var bucketFroms: [Date] = []
    private(set) var hrQueries: [[DateInterval]] = []
    private(set) var anchorsIn: [String: [Data?]] = [:]
    private var counter = 0

    private func next<T>(_ key: String, _ anchor: Data?, all: [T], fresh: [T], deleted: [UUID]) -> HealthChange<T> {
        anchorsIn[key, default: []].append(anchor)
        counter += 1
        return HealthChange(added: anchor == nil ? all : fresh, deletedIds: anchor == nil ? [] : deleted,
                            anchor: Data("\(key)-\(counter)".utf8))
    }
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] {
        froms.append(from)
        return (nights + freshSleep).filter { $0.end > from && $0.start < to }    // HealthKit: samples overlapping the window
    }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> {
        next("sleep", anchor, all: nights, fresh: freshSleep, deleted: deletedSleep)
    }
    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] { dayFroms.append(from); return days }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> {
        next("workouts", anchor, all: workoutList, fresh: freshWorkouts, deleted: deletedWorkouts)
    }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> {
        next(metric.rawValue, anchor, all: samples[metric] ?? [], fresh: freshSamples[metric] ?? [], deleted: deletedSamples[metric] ?? [])
    }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] { bucketFroms.append(from); return buckets }
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? { hrQueries.append(intervals); return hr }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] {
        (samples[metric] ?? []).filter { $0.start >= from && $0.start <= to }.sorted { $0.start < $1.start }
    }
}

final class FakeCalendar: CalendarReader, @unchecked Sendable {
    var state: CalendarAccess = .granted
    var list: [CalendarItem] = []
    func access() async -> CalendarAccess { state }
    func requestAccess() async -> CalendarAccess { state }
    private(set) var toDates: [Date] = []
    func items(from: Date, to: Date) async throws -> [CalendarItem] { toDates.append(to); return list }

}

@MainActor
struct HealthSyncTests {
    let stub = StubTransport()
    let health = FakeHealth()
    let calendarReader = FakeCalendar()
    let store = UserDefaults(suiteName: "HealthSyncTests-\(UUID().uuidString)")!
    let user = UUID()
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    var now: Date { cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 6, minute: 50))! }

    func sync() -> HealthSync {
        let n = now
        for _ in 0..<2 { stub.on("replaceDaytimeSleeps", .status(204)) }   // every run that reads the nights sends it
        return HealthSync(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), health: health,
                          calendar: calendarReader, store: store, userId: user, now: { n }, cal: cal)
    }
    /// One staged night ending on `day` of November.
    func night(_ day: Int) -> [SleepSample] {
        let start = cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: 0, minute: 0))!
            .addingTimeInterval(-20 * 60)
        return [SleepSample(start: start, end: start.addingTimeInterval(7 * 3600), stage: .core, source: "Sleep Cycle")]
    }
    func nightsBack(_ count: Int) -> [SleepSample] {
        (0..<count).flatMap { i -> [SleepSample] in
            let wake = cal.date(byAdding: .day, value: -i, to: cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 6))!)!
            let start = wake.addingTimeInterval(-7 * 3600)
            return [SleepSample(start: start, end: wake, stage: .core, source: "Sleep Cycle")]
        }
    }
    /// A phone that already synced through `day` (mark + the id sets the totals count).
    func markSynced(_ day: String) {
        store.set(day, forKey: "boop.health.syncedThrough.\(user)")
        store.set(Data(#"{"nights":[],"days":[],"workouts":[]}"#.utf8), forKey: "boop.health.syncedIds.\(user)")
        store.set(true, forKey: "boop.health.v2.\(user)")
        store.set(true, forKey: daytimeKey)
    }
    var daytimeKey: String { "boop.health.daytimeSleeps.\(user)" }
    func anchorKey(_ kind: String) -> String { "boop.health.anchor.\(user).\(kind)" }
    func setAnchor(_ kind: String) { store.set(Data("old-\(kind)".utf8), forKey: anchorKey(kind)) }
    let ok = #"{"inserted":1,"updated":0}"#
    func okEverything() {
        for _ in 0..<5 {
            stub.on("ingestSleepNights", .json(200, ok)); stub.on("ingestDailyMetrics", .json(200, ok)); stub.on("ingestWorkouts", .json(200, ok))
            stub.on("ingestHealthSamples", .json(200, ok)); stub.on("deleteHealthRecords", .json(200, #"{"deleted":1}"#))
            stub.on("replaceCalendarDays", .status(204)); stub.on("replaceDaytimeSleeps", .status(204))
        }
    }
    func nap(_ day: Int) -> [SleepSample] {
        let start = cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: 13, minute: 10))!
        return [SleepSample(start: start, end: start.addingTimeInterval(50 * 60), stage: .core, source: "Oura")]
    }
    func bodies(_ op: String) -> [String] { stub.sent.filter { $0.op == op }.compactMap(\.body).map { $0.filter { !$0.isWhitespace } } }
    func hrv(_ value: Double, _ id: UUID = UUID()) -> HealthSampleValue {
        HealthSampleValue(uuid: id, metric: .hrvSdnn, start: now.addingTimeInterval(-3600), end: now.addingTimeInterval(-3600),
                          value: value, sourceName: "Apple Watch", sourceBundle: "com.apple.health.x", device: "Watch7,1")
    }

    /// The pages hear of a sync whichever client it uploads with: an engine built by a background wake is used on by the
    /// open app. A run that broke off halfway may have sent a part.
    @Test func aRunSaysThatItUploaded() async {
        okEverything()
        store.set(true, forKey: "boop.calendar.backfilled.v2.\(user)")
        health.nights = night(9)
        let s = sync()
        var told = 0
        s.onUploaded = { told += 1 }
        await s.syncAll()
        #expect(told == 1)
        _ = await s.syncIncremental()
        #expect(told == 2)
        await s.syncCalendar()
        #expect(told == 3)
    }

    @Test func aRunThatBrokeOffSaysItToo() async {
        stub.on("ingestSleepNights", .fail(URLError(.networkConnectionLost)))
        health.nights = night(9)
        let s = sync()
        var told = 0
        s.onUploaded = { told += 1 }
        #expect(await s.syncIncremental() == false)
        #expect(told == 1)
    }

    @Test func firstRunReadsSixtyDays() async {
        okEverything()
        await sync().syncAll()
        let expected = cal.date(byAdding: .day, value: -60, to: cal.startOfDay(for: now))!
        #expect(health.froms.first == expected.addingTimeInterval(-18 * 3600))   // sleep: 18 h before the window
    }

    @Test func laterRunOverlapsTwoDays() async {
        markSynced("2026-11-08")
        okEverything()
        await sync().syncAll()
        #expect(health.froms.first == cal.date(from: DateComponents(year: 2026, month: 11, day: 6))!.addingTimeInterval(-18 * 3600))
    }

    // mezo-r36n9.526: a ring that syncs late still lands — the daily rows reach a week behind the mark.
    @Test func laterRunRereadsSevenDaysOfDailyRows() async {
        markSynced("2026-11-08")
        okEverything()
        await sync().syncAll()
        #expect(health.dayFroms.first == cal.date(from: DateComponents(year: 2026, month: 11, day: 1))!)
    }

    @Test func batchesAndProgress() async {
        health.nights = nightsBack(61)
        okEverything()
        let s = sync()
        await s.syncAll()
        #expect(stub.ops.filter { $0 == "ingestSleepNights" }.count == 3)
        #expect(s.phase == .done(.init(nights: 61, days: 0, workouts: 0, events: 0)))
        #expect(s.pending == .init(nights: 61, days: 0, workouts: 0, events: 0))
        #expect(s.lastSummary == .init(nights: 61, days: 0, workouts: 0, events: 0))
        #expect(store.string(forKey: "boop.health.syncedThrough.\(user)") == "2026-11-09")
    }

    @Test func interruptedBackfillStartsOverSafely() async {
        health.nights = nightsBack(61)
        stub.on("ingestSleepNights", .json(200, ok))
        stub.on("ingestSleepNights", .fail(URLError(.notConnectedToInternet)))
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .failed(.offline))
        #expect(store.string(forKey: "boop.health.syncedThrough.\(user)") == nil)
        okEverything()
        await sync().syncAll()
        let expected = cal.date(byAdding: .day, value: -60, to: cal.startOfDay(for: now))!
        #expect(health.froms.last == expected.addingTimeInterval(-18 * 3600))
    }

    // A lost anchor (or a re-send) carries the same night ids: the server never duplicates.
    @Test func rerunSendsSameIdsAgain() async {
        health.nights = night(9)
        okEverything(); okEverything()
        await sync().syncAll()
        store.removeObject(forKey: anchorKey("sleep"))
        await sync().syncAll()
        let bodies = stub.sent.filter { $0.op == "ingestSleepNights" }.compactMap(\.body)
        #expect(bodies.count == 2)
        #expect(bodies[0].contains("hk-night-2026-11-09"))
        #expect(bodies[0] == bodies[1])
    }

    @Test func calendarDeniedStillSyncsHealth() async {
        calendarReader.state = .denied
        health.nights = night(9)
        okEverything()
        let s = sync()
        await s.syncAll()
        #expect(!stub.ops.contains("replaceCalendarDays"))
        #expect(stub.ops.contains("ingestSleepNights"))
        guard case .done = s.phase else { Issue.record("phase \(s.phase)"); return }
    }

    @Test func calendarGrantedSendsTodayAndTomorrow() async {
        calendarReader.list = [CalendarItem(externalId: "ev1|2026-11-09T06:50:00Z", title: "Egyeztetés", start: now.addingTimeInterval(3600), end: now.addingTimeInterval(5400), allDay: false, calendar: "Munka")]
        okEverything()
        let s = sync()
        await s.syncAll()
        let body = bodies("replaceCalendarDays").last ?? ""             // the backfill's last batch ends with today + tomorrow
        #expect(body.contains("2026-11-09") && body.contains("2026-11-10"))
        #expect(s.phase == .done(.init(nights: 0, days: 0, workouts: 0, events: 1)))
    }

    @Test func calendarWindowReachesEightDaysAhead() async {
        okEverything()
        let s = sync()
        await s.syncAll()
        let todayStart = cal.startOfDay(for: now)
        #expect(calendarReader.toDates.last == cal.date(byAdding: .day, value: 9, to: todayStart))
        let body = bodies("replaceCalendarDays").last ?? ""
        #expect(body.contains(dayString(cal.date(byAdding: .day, value: 8, to: todayStart)!, cal)))
        #expect(!body.contains(dayString(cal.date(byAdding: .day, value: 9, to: todayStart)!, cal)))
    }

    // K1 final fix: an install that backfilled under the old key re-sends the 60-day window once (the
    // capacity baseline needs the new event fields), then goes back to yesterday…today+8.
    @Test func oldBackfillKeyReBackfillsOnce() async {
        store.set(true, forKey: "boop.calendar.backfilled.\(user)")
        okEverything()
        let s = sync()
        let todayStart = cal.startOfDay(for: now)
        let sixtyBack = dayString(cal.date(byAdding: .day, value: -60, to: todayStart)!, cal)
        await s.syncAll()
        #expect(bodies("replaceCalendarDays").contains { $0.contains(sixtyBack) })
        #expect(store.bool(forKey: "boop.calendar.backfilled.v2.\(user)"))
        let sentBefore = bodies("replaceCalendarDays").count
        okEverything()
        await s.syncAll()
        let second = Array(bodies("replaceCalendarDays").dropFirst(sentBefore))
        #expect(second.count == 1)
        #expect(!second.contains { $0.contains(sixtyBack) })
    }

    @Test func unauthorizedStops() async {
        health.nights = night(9)
        stub.on("ingestSleepNights", .json(401, #"[{"code":"AUTH_UNAUTHORIZED","type":"REQUEST"}]"#))
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .failed(.unauthorized))
        #expect(stub.ops == ["ingestSleepNights"])
    }

    // Final review C1: the night waking on the window's first day keeps its evening part.
    @Test func windowEdgeNightKeepsItsEvening() async {
        markSynced("2026-11-08")    // window starts 2026-11-06 00:00
        let bed = cal.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 22, minute: 30))!
        let mid = cal.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 0, minute: 30))!
        let wake = cal.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 6, minute: 30))!
        let older = cal.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 6, minute: 0))!
        health.nights = [
            SleepSample(start: older.addingTimeInterval(-7 * 3600), end: older, stage: .core, source: "Sleep Cycle"),
            SleepSample(start: bed, end: mid, stage: .deep, source: "Sleep Cycle"),
            SleepSample(start: mid, end: wake, stage: .core, source: "Sleep Cycle"),
        ]
        okEverything()
        await sync().syncAll()
        let body = (stub.sent.first { $0.op == "ingestSleepNights" }?.body ?? "").filter { !$0.isWhitespace }
        #expect(body.contains("hk-night-2026-11-06"))
        #expect(body.contains(#""bedtime":"22:30""#))
        #expect(body.contains(#""durationH":8"#))
        #expect(!body.contains("hk-night-2026-11-05"))       // before the window: not re-sent half-read
    }

    // Final review I2: a run that read nothing does not use up the 60-day backfill.
    @Test func emptyRunKeepsTheBackfillWindow() async {
        okEverything()
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .done(.init(nights: 0, days: 0, workouts: 0, events: 0)))
        #expect(store.string(forKey: "boop.health.syncedThrough.\(user)") == nil)
        stub.on("replaceCalendarDays", .status(204))
        await s.syncAll()
        #expect(health.dayFroms.last == cal.date(byAdding: .day, value: -60, to: cal.startOfDay(for: now))!)
    }

    // Final review I1: a calendar failure does not undo the Health upload.
    @Test func calendarFailureKeepsHealthResult() async {
        health.nights = night(9)
        stub.on("ingestSleepNights", .json(200, ok))
        stub.on("replaceCalendarDays", .json(400, #"[{"field":"title","message":"x"}]"#))
        calendarReader.list = [CalendarItem(externalId: "ev2|2026-11-09T05:50:00Z", title: "Edzés", start: now, end: now.addingTimeInterval(3600), allDay: false, calendar: "Munka")]
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .done(.init(nights: 1, days: 0, workouts: 0, events: 0)))
        #expect(s.calendarFailed)
        #expect(store.string(forKey: "boop.health.syncedThrough.\(user)") == "2026-11-09")
    }

    // mezo-r36n9.5: the Nap card counts everything synced so far, not just the last refresh.
    @Test func totalsAccumulateAcrossRuns() async {
        health.nights = nightsBack(3)                     // nights waking 11-07, 11-08, 11-09
        okEverything()
        let s = sync()
        await s.syncAll()
        #expect(s.totals == .init(nights: 3, days: 0, workouts: 0, events: 0))
        health.nights = []
        health.freshSleep = nightsBack(2)                 // Health re-wrote 11-08, 11-09: no new nights
        okEverything()
        await s.syncAll()
        #expect(s.lastSummary?.nights == 2)              // the run itself
        #expect(s.totals?.nights == 3)                   // the card: everything so far
    }

    // mezo-r36n9.5: a phone synced before totals existed re-reads the 60 days once to count them.
    @Test func missingTotalsRereadSixtyDaysOnce() async {
        store.set("2026-11-09", forKey: "boop.health.syncedThrough.\(user)")
        health.nights = night(9)
        okEverything()
        let s = sync()
        await s.syncAll()
        let sixty = cal.date(byAdding: .day, value: -60, to: cal.startOfDay(for: now))!
        #expect(health.froms.first == sixty.addingTimeInterval(-18 * 3600))
        #expect(health.dayFroms.first == sixty)
        okEverything()
        await s.syncAll()
        #expect(health.dayFroms.last != sixty)             // afterwards incremental again
    }

    // MARK: - B1: anchors

    @Test func anchorNotSavedOn5xxAndSavedAfter2xx() async {
        health.samples[.hrvSdnn] = [hrv(42)]
        stub.on("ingestHealthSamples", .json(500, "[]"))
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .failed(.server))
        #expect(store.data(forKey: anchorKey("hrv_sdnn")) == nil)
        #expect(store.data(forKey: anchorKey("sleep")) != nil)          // an earlier, acknowledged kind keeps its anchor
        okEverything()
        await s.syncAll()
        guard case .done = s.phase else { Issue.record("phase \(s.phase)"); return }
        #expect(store.data(forKey: anchorKey("hrv_sdnn")) != nil)
    }

    @Test func interruptedRunResendsAndThenSendsNothing() async {
        let id = UUID()
        health.samples[.hrvSdnn] = [hrv(42, id)]
        stub.on("ingestHealthSamples", .fail(URLError(.notConnectedToInternet)))
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .failed(.offline))
        okEverything()
        await s.syncAll()
        let sent = bodies("ingestHealthSamples")
        #expect(sent.count == 2)
        #expect(sent[0] == sent[1])
        #expect(sent[1].contains(id.uuidString.lowercased()))
        okEverything()
        await s.syncAll()                                                  // anchor moved: nothing new to send
        #expect(bodies("ingestHealthSamples").count == 2)
        #expect(health.anchorsIn["hrv_sdnn"]?.last != .some(nil))
    }

    @Test func workoutDeletionsReachTheServer() async {
        setAnchor("workouts")
        let gone = UUID()
        health.deletedWorkouts = [gone]
        okEverything()
        await sync().syncAll()
        let body = bodies("deleteHealthRecords").first ?? ""
        #expect(body.contains("hk-\(gone.uuidString.lowercased())"))
        #expect(store.data(forKey: anchorKey("workouts")) != Data("old-workouts".utf8))
    }

    @Test func sampleDeletionsReachTheServer() async {
        setAnchor("body_mass")
        let gone = UUID()
        health.deletedSamples[.bodyMass] = [gone]
        okEverything()
        await sync().syncAll()
        let body = bodies("deleteHealthRecords").first ?? ""
        #expect(body.contains(#""\#(gone.uuidString.lowercased())""#))
        #expect(!body.contains("hk-"))
    }

    @Test func deletionFailureKeepsTheAnchor() async {
        setAnchor("workouts")
        health.deletedWorkouts = [UUID()]
        stub.on("deleteHealthRecords", .json(503, "[]"))
        await sync().syncAll()
        #expect(store.data(forKey: anchorKey("workouts")) == Data("old-workouts".utf8))
    }

    // MARK: - B1: nights by sleep change

    @Test func noSleepChangeSkipsNights() async {
        markSynced("2026-11-08")
        setAnchor("sleep")
        health.nights = night(9)
        okEverything()
        await sync().syncAll()
        #expect(!stub.ops.contains("ingestSleepNights"))
        #expect(health.froms.isEmpty)
    }

    @Test func addedSleepRebuildsTheRecentWindow() async {
        markSynced("2026-11-08")
        setAnchor("sleep")
        health.freshSleep = night(9)
        okEverything()
        await sync().syncAll()
        #expect(health.froms.last == cal.date(from: DateComponents(year: 2026, month: 11, day: 6))!.addingTimeInterval(-18 * 3600))
        let body = bodies("ingestSleepNights").first ?? ""
        #expect(body.contains("hk-night-2026-11-09"))
        #expect(!body.contains("windowFrom"))
    }

    // MARK: - mezo-r36n9.618: daytime sleeps

    @Test func daytimeSleepsGoApartFromTheNights() async {
        health.nights = night(8) + nap(8) + night(9)
        okEverything()
        await sync().syncAll()
        #expect(bodies("replaceDaytimeSleeps").count == 1)
        let body = bodies("replaceDaytimeSleeps").first ?? ""
        #expect(body.contains(#""from":"2026-09-10""#) && body.contains(#""to":"2026-11-09""#))
        #expect(body.contains(#""start":"13:10""#) && body.contains(#""asleepMin":50"#))
        #expect(bodies("ingestSleepNights").allSatisfy { !$0.contains("13:10") })
    }

    /// The one he deleted from Health goes from the server too: the window is sent even with nothing in it.
    @Test func anEmptyWindowIsSentToo() async {
        markSynced("2026-11-08"); setAnchor("sleep")
        health.nights = night(9)
        health.freshSleep = night(9)
        okEverything()
        await sync().syncAll()
        let body = bodies("replaceDaytimeSleeps").first ?? ""
        #expect(body.contains(#""sleeps":[]"#) && body.contains(#""to":"2026-11-09""#))
    }

    /// An older app sent some of them as nights: the first run that knows better goes over the sixty days once.
    @Test func thePastIsPutRightOnce() async {
        markSynced("2026-11-08"); setAnchor("sleep")
        store.removeObject(forKey: daytimeKey)
        health.nights = nap(1) + night(9)
        okEverything(); okEverything()
        await sync().syncAll()
        #expect(health.froms.first == cal.date(byAdding: .day, value: -60, to: cal.startOfDay(for: now))!.addingTimeInterval(-18 * 3600))
        #expect(bodies("replaceDaytimeSleeps").count == 1)
        #expect(bodies("replaceDaytimeSleeps").first?.contains(#""date":"2026-11-01""#) == true)
        await sync().syncAll()
        #expect(health.froms.count == 1)
        #expect(bodies("replaceDaytimeSleeps").count == 1)
    }

    /// No access to the sleep, or Health has not filled yet: that is no news about the days.
    @Test func anEmptyReadWipesNothing() async {
        okEverything()
        await sync().syncAll()
        #expect(bodies("replaceDaytimeSleeps").isEmpty)
        #expect(!store.bool(forKey: daytimeKey))
    }

    /// The first run that knows of them may meet a deletion: the nights still go as a window, or the deleted one stays.
    @Test func aDeletionOnTheFirstRunStillClearsTheWindow() async {
        markSynced("2026-11-08"); setAnchor("sleep")
        store.removeObject(forKey: daytimeKey)
        health.nights = nap(1) + night(9)
        health.deletedSleep = [UUID()]
        okEverything()
        await sync().syncAll()
        #expect(bodies("ingestSleepNights").first?.contains("windowFrom") == true)
        #expect(bodies("replaceDaytimeSleeps").first?.contains(#""date":"2026-11-01""#) == true)
        #expect(store.bool(forKey: daytimeKey))
    }

    /// An older server must not stop the steps, the workouts and the pulse: it is asked again the next time.
    @Test func aServerWithoutThemHoldsNothingUp() async {
        markSynced("2026-11-08"); setAnchor("sleep")
        health.nights = night(9)
        health.freshSleep = night(9)
        let s = HealthSync(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), health: health,
                           calendar: calendarReader, store: store, userId: user, now: { [now] in now }, cal: cal)
        stub.on("replaceDaytimeSleeps", .status(404))
        okEverything()
        await s.syncAll()
        #expect(s.phase != .failed(.server))
        #expect(store.data(forKey: anchorKey("sleep")) != Data("old-sleep".utf8))
        #expect(!store.bool(forKey: daytimeKey))
    }

    @Test func daytimeFailureKeepsTheAnchorAndRunsAgain() async {
        markSynced("2026-11-08"); setAnchor("sleep")
        store.removeObject(forKey: daytimeKey)
        health.nights = night(9)
        stub.on("ingestSleepNights", .json(200, ok))
        stub.on("replaceDaytimeSleeps", .status(500))
        let s = sync()
        await s.syncAll()
        #expect(s.phase == .failed(.server))
        #expect(store.data(forKey: anchorKey("sleep")) == Data("old-sleep".utf8))
        #expect(!store.bool(forKey: daytimeKey))
        okEverything()
        await sync().syncAll()
        #expect(store.bool(forKey: daytimeKey))
    }

    @Test func addedOldSleepReachesBackToIt() async {
        markSynced("2026-11-08")
        setAnchor("sleep")
        health.freshSleep = night(1)                                      // Sleep Cycle synced a week-old night late
        okEverything()
        await sync().syncAll()
        #expect(health.froms.last == cal.date(from: DateComponents(year: 2026, month: 11, day: 1))!.addingTimeInterval(-18 * 3600))
        #expect((bodies("ingestSleepNights").first ?? "").contains("hk-night-2026-11-01"))
    }

    @Test func sleepDeletionResendsTheSixtyDayWindow() async {
        markSynced("2026-11-08")
        setAnchor("sleep")
        health.nights = nightsBack(40)
        health.deletedSleep = [UUID()]
        okEverything()
        await sync().syncAll()
        let sixty = cal.date(from: DateComponents(year: 2026, month: 9, day: 10))!
        #expect(health.froms.last == sixty.addingTimeInterval(-18 * 3600))
        let sent = bodies("ingestSleepNights")
        #expect(sent.count == 1)                                          // one call: the server spares only that call's nights
        #expect(sent.allSatisfy { $0.contains(#""windowFrom":"2026-09-10""#) && $0.contains(#""windowTo":"2026-11-09""#) })
    }

    @Test func nightCarriesSourceAppAndSleepingHr() async {
        health.nights = night(9)
        health.hr = HeartRateStats(avg: 54.4, max: 71)
        okEverything()
        await sync().syncAll()
        let body = bodies("ingestSleepNights").first ?? ""
        #expect(body.contains(#""sleepingHr":54"#))
        #expect(body.contains(#""sourceApp":"SleepCycle""#))               // whitespace stripped by bodies()
        let s = night(9)[0]
        #expect(health.hrQueries.first == [DateInterval(start: s.start, end: s.end)])
    }

    // MARK: - B1: workouts, heart rate

    @Test func workoutWithoutWriterHeartRateAsksHealth() async {
        let start = now.addingTimeInterval(-5 * 3600)
        health.workoutList = [WorkoutSample(uuid: UUID(), activity: "traditionalStrengthTraining", start: start,
                                            end: start.addingTimeInterval(3600), kcal: 300, avgHr: nil, source: "Huawei Health",
                                            distanceM: nil, bundle: "com.huawei.health")]
        health.hr = HeartRateStats(avg: 118.6, max: 162)
        okEverything()
        await sync().syncAll()
        let body = bodies("ingestWorkouts").first ?? ""
        #expect(body.contains(#""avgHr":119"#))
        #expect(body.contains(#""maxHr":162"#))
        #expect(body.contains(#""sourceBundle":"com.huawei.health""#))
        #expect(health.hrQueries.last == [DateInterval(start: start, end: start.addingTimeInterval(3600))])
    }

    @Test func workoutWithWriterHeartRateKeepsIt() async {
        let start = now.addingTimeInterval(-5 * 3600)
        health.workoutList = [WorkoutSample(uuid: UUID(), activity: "running", start: start, end: start.addingTimeInterval(1800),
                                            kcal: 250, avgHr: 150, source: "Apple Watch", maxHr: 175, distanceM: 5200)]
        okEverything()
        await sync().syncAll()
        let body = bodies("ingestWorkouts").first ?? ""
        #expect(body.contains(#""avgHr":150"#) && body.contains(#""maxHr":175"#) && body.contains(#""distanceM":5200"#))
        #expect(health.hrQueries.isEmpty)
    }

    @Test func heartRateBucketsFirstFourteenDaysThenFromTheirMark() async {
        let b = cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 5, minute: 0))!
        health.buckets = [HeartRateBucket(start: b, end: b.addingTimeInterval(300), avg: 61.24, min: 55, max: 70)]
        okEverything()
        let s = sync()
        await s.syncAll()
        #expect(health.bucketFroms.first == cal.date(from: DateComponents(year: 2026, month: 10, day: 26))!)
        let body = bodies("ingestHealthSamples").first ?? ""
        #expect(body.contains("hr-\(Int(b.timeIntervalSince1970))"))
        #expect(body.contains(#""metric":"heart_rate""#))
        #expect(body.contains(#""value":61.2"#))
        #expect(body.contains(#""min":55"#) && body.contains(#""max":70"#))
        #expect(s.lastSummary?.samples == 1)
        okEverything()
        await s.syncAll()
        #expect(health.bucketFroms.last == cal.date(from: DateComponents(year: 2026, month: 11, day: 7))!)
    }

    // MARK: - B1: calendar history

    @Test func calendarBackfillsSixtyDaysOnceInFortnightBatches() async {
        calendarReader.list = [CalendarItem(externalId: "abc|2026-11-09T08:00:00Z", title: "Egyeztetés",
                                            start: now.addingTimeInterval(3600), end: now.addingTimeInterval(5400), allDay: false, calendar: "Munka")]
        okEverything()
        let s = sync()
        await s.syncAll()
        let first = bodies("replaceCalendarDays")
        #expect(first.count == 5)                                         // 60 past days + today + 8 ahead = 69 days
        let dayCounts = first.map { $0.components(separatedBy: #""date":"#).count - 1 }
        #expect(dayCounts == [14, 14, 14, 14, 13])
        #expect(first[0].contains(#""date":"2026-09-10""#))
        #expect(first[4].contains(#""date":"2026-11-17""#))
        #expect(first.joined().contains(#""externalId":"abc|2026-11-09T08:00:00Z""#))
        #expect(s.lastSummary?.events == 1)
        okEverything()
        await s.syncAll()
        let all = bodies("replaceCalendarDays")
        #expect(all.count == 6)
        #expect(all[5].components(separatedBy: #""date":"#).count - 1 == 10)
        #expect(all[5].contains(#""date":"2026-11-08""#) && all[5].contains(#""date":"2026-11-17""#))
    }

    @Test func interruptedCalendarBackfillRunsAgain() async {
        stub.on("replaceCalendarDays", .status(204))
        stub.on("replaceCalendarDays", .json(500, "[]"))
        let s = sync()
        await s.syncAll()
        #expect(s.calendarFailed)
        okEverything()
        await s.syncAll()
        #expect(bodies("replaceCalendarDays").count == 2 + 5)
    }

    // MARK: - B1: background entry point

    @Test func incrementalReportsSuccessWithoutProgressChurn() async {
        health.samples[.hrvSdnn] = [hrv(40)]
        okEverything()
        let s = sync()
        #expect(await s.syncIncremental())
        guard case .done = s.phase else { Issue.record("phase \(s.phase)"); return }
    }

    @Test func incrementalFailureLeavesThePhase() async {
        health.samples[.hrvSdnn] = [hrv(40)]
        stub.on("ingestHealthSamples", .fail(URLError(.notConnectedToInternet)))
        let s = sync()
        #expect(await s.syncIncremental() == false)
        #expect(s.phase == .idle)
        #expect(store.data(forKey: anchorKey("hrv_sdnn")) == nil)
    }

    @Test func incrementalUnauthorizedSignsOut() async {
        health.nights = night(9)
        stub.on("ingestSleepNights", .json(401, #"[{"code":"AUTH_UNAUTHORIZED","type":"REQUEST"}]"#))
        let s = sync()
        #expect(await s.syncIncremental() == false)
        #expect(s.phase == .failed(.unauthorized))
    }

    @Test func summaryStoredBeforeSamplesStillDecodes() throws {
        let old = Data(#"{"nights":3,"days":2,"workouts":1,"events":4}"#.utf8)
        let s = try JSONDecoder().decode(HealthSync.Summary.self, from: old)
        #expect(s == .init(nights: 3, days: 2, workouts: 1, events: 4, samples: 0))
    }
}
