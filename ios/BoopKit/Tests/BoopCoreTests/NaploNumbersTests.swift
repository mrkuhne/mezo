import Foundation
import Testing
@testable import BoopCore

/// The Napló tab's day markers and „Mai számok" (`mezo-r36n9.288.5`).
final class NaploNumbersTests {
    let stub = StubTransport()
    let dir = temporaryDirectory()
    deinit { try? FileManager.default.removeItem(at: dir) }
    var file: URL { dir.appendingPathComponent("day-marks.json") }

    private func checkIn(_ minute: Int, _ values: [String: Int]) -> LedgerCheckIn {
        LedgerCheckIn(id: UUID(), slot: "s\(minute)", capturedAt: Date(timeIntervalSince1970: TimeInterval(1_800_000_000 + minute * 60)), values: values)
    }

    // MARK: - Mai számok

    @Test func missingValuesStayMissingNeverZero() {
        let n = NaploNumbers(kaja: nil, stressToday: nil, stressHistory: [5, 5, 5], gymMinutes: nil, sportMinutes: [],
                             steps: nil, stepsGoal: 8000)
        #expect(n.kaja == nil && n.stress == nil && n.edzes == nil && n.kardio == nil && n.steps == nil)
        // a zero-minute workout or sport is no workout
        let z = NaploNumbers(kaja: nil, stressToday: nil, stressHistory: [], gymMinutes: 0, sportMinutes: [0], steps: 0, stepsGoal: 8000)
        #expect(z.edzes == nil && z.kardio == nil)
        #expect(z.steps == 0)   // a measured zero is a value
    }

    @Test func stressToneFollowsHisOwnAverageHigherIsWorse() {
        let worse = NaploNumbers(kaja: nil, stressToday: 7, stressHistory: [4, 5, 6], gymMinutes: nil, sportMinutes: [], steps: nil, stepsGoal: 1)
        #expect(worse.stress == .init(value: 7, tone: .worse, baseline: 5))
        let better = NaploNumbers(kaja: nil, stressToday: 3, stressHistory: [4, 5, 6], gymMinutes: nil, sportMinutes: [], steps: nil, stepsGoal: 1)
        #expect(better.stress?.tone == .better)
        let same = NaploNumbers(kaja: nil, stressToday: 6, stressHistory: [4, 5, 6], gymMinutes: nil, sportMinutes: [], steps: nil, stepsGoal: 1)
        #expect(same.stress?.tone == .neutral)
        // too few days: shown, but not coloured
        let early = NaploNumbers(kaja: nil, stressToday: 9, stressHistory: [2, 2], gymMinutes: nil, sportMinutes: [], steps: nil, stepsGoal: 1)
        #expect(early.stress == .init(value: 9, tone: .neutral, baseline: nil))
    }

    @Test func latestStressIsTheLastAnswerOfTheDay() {
        let day = [checkIn(10, ["stress": 3]), checkIn(300, ["stress": 8]), checkIn(500, ["energy": 6])]
        #expect(NaploNumbers.latestStress(day) == 8)
        #expect(NaploNumbers.latestStress([checkIn(1, ["energy": 4])]) == nil)
        #expect(NaploNumbers.latestStress([]) == nil)
    }

    @Test func trainingAndSportMinutesComeFromFinishedOnesOnly() {
        var s = Brief.Session(title: "Felsőtest", time: "17:00", plannedTime: "17:00", minutes: 60, exercises: [])
        #expect(NaploNumbers.gymMinutes(s) == nil)
        s.done = true
        #expect(NaploNumbers.gymMinutes(s) == 60)
        s.doneMinutes = 52
        #expect(NaploNumbers.gymMinutes(s) == 52)
        let sport = [Brief.Sport(sport: "Futás", time: "07:00", minutes: 30, done: true, doneMinutes: 34),
                     Brief.Sport(sport: "Röplabda", time: "19:00", minutes: 90),
                     Brief.Sport(sport: "Séta", time: "12:00", minutes: 20, done: true)]
        #expect(NaploNumbers.sportMinutes(sport) == [34, 20])
    }

    /// The Sport row names what he moved that day (`mezo-r36n9.581`), in order of the day; a plan alone is not named.
    @Test func theSportRowNamesTheDaysFinishedSports() {
        let ski = Brief.Sport(sport: "skiing", time: "12:25", minutes: 70, done: true, doneMinutes: 71)
        let ball = Brief.Sport(sport: "volleyball", time: "18:00", minutes: 120)
        let walk = Brief.Sport(sport: "walking", time: "09:00", minutes: 35, done: true)
        let bare = Brief.Sport(sport: "yoga", time: "20:00", done: true)
        #expect(NaploNumbers.sportNames([]) == [] && NaploNumbers.sportNames([ball]) == [])
        #expect(NaploNumbers.sportNames([ski, ball]) == ["Síelés"])
        #expect(NaploNumbers.sportNames([bare, ski, walk, ski]) == ["Séta", "Síelés", "Jóga"])
        let n = NaploNumbers(kaja: 71, stressToday: nil, stressHistory: [], gymMinutes: 52, sportMinutes: [34, 20], steps: 6400, stepsGoal: 8000)
        #expect(n.kardio == 54 && n.edzes == 52 && n.kaja == 71)
    }

    // MARK: - Day marks

    @Test func aTapShowsAtOnceAndSurvivesARelaunch() {
        let store = DayMarksStore(fileURL: file)
        store.set(day: "2026-12-07", kind: .caffeine, count: 2)
        store.set(day: "2026-12-07", kind: .alcohol, count: 40)
        #expect(DayMarksStore(fileURL: file).counts(day: "2026-12-07") == [.caffeine: 2, .alcohol: 30])
        #expect(store.counts(day: "2026-12-06").isEmpty)
    }

    @Test func serverReadReplacesAllButPendingKinds() {
        let store = DayMarksStore(fileURL: file)
        store.set(day: "2026-12-07", kind: .caffeine, count: 3)   // still queued
        store.set(day: "2026-12-07", kind: .alcohol, count: 1)    // sent, but the server says otherwise
        store.set(day: "2026-12-05", kind: .alcohol, count: 2)    // the server no longer has it
        store.merge(server: [DayMarkerPayload(day: "2026-12-07", kind: .caffeine, count: 1),
                             DayMarkerPayload(day: "2026-12-07", kind: .alcohol, count: 0),
                             DayMarkerPayload(day: "2026-12-06", kind: .caffeine, count: 4)],
                    days: ["2026-12-05", "2026-12-06", "2026-12-07"],
                    pending: [DayMarksStore.key("2026-12-07", .caffeine)])
        #expect(store.counts(day: "2026-12-07") == [.caffeine: 3, .alcohol: 0])
        #expect(store.counts(day: "2026-12-06") == [.caffeine: 4])
        #expect(store.counts(day: "2026-12-05").isEmpty)
    }

    @Test func pendingKeysComeFromQueuedMarkersOnly() {
        let a = DayMarkerPayload(day: "2026-12-07", kind: .alcohol, count: 1).item(capturedAt: Date())
        let other = OutboxItem(kind: .journal, date: "2026-12-07", capturedAt: Date(), payload: Data())
        #expect(DayMarksStore.pendingKeys([a, other]) == ["2026-12-07|ALCOHOL"])
    }

    @Test func markersOfOneDayAndKindQueueInTapOrder() {
        let a = DayMarkerPayload(day: "2026-12-07", kind: .alcohol, count: 1).item(capturedAt: Date())
        let b = DayMarkerPayload(day: "2026-12-07", kind: .caffeine, count: 1).item(capturedAt: Date())
        #expect(Outbox.group(of: a).key == "daymark|2026-12-07|ALCOHOL" && Outbox.group(of: a).waits)
        #expect(Outbox.group(of: a).key != Outbox.group(of: b).key)
    }

    // MARK: - Wire

    @Test func senderPutsTheWholeCount() async throws {
        stub.on("setDayMarker", .json(200, #"{"date":"2026-12-07","kind":"CAFFEINE","count":3}"#))
        let ritmus = RitmusClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), audioDirectory: dir)
        let result = await ritmus.send(DayMarkerPayload(day: "2026-12-07", kind: .caffeine, count: 3).item(capturedAt: Date()))
        #expect(result == .sent(nil))
        #expect(stub.ops == ["setDayMarker"])
        #expect(stub.sent.first?.path.contains("/api/day-markers/2026-12-07/CAFFEINE") == true)
        #expect(stub.sent.first?.body?.replacingOccurrences(of: " ", with: "").contains(#""count":3"#) == true)
    }

    @Test func senderRefusalWaitsForRetry() async {
        stub.on("setDayMarker", .json(400, #"{"messages":[]}"#))
        let ritmus = RitmusClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), audioDirectory: dir)
        let result = await ritmus.send(DayMarkerPayload(day: "2026-12-07", kind: .caffeine, count: 3).item(capturedAt: Date()))
        #expect(result == .failed("HTTP 400"))
    }

    @Test func fetchReadsTheRange() async throws {
        stub.on("listDayMarkers", .json(200, #"{"items":[{"date":"2026-12-06","kind":"ALCOHOL","count":2},{"date":"2026-12-06","kind":"SUGAR","count":1}]}"#))
        let ritmus = RitmusClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), audioDirectory: dir)
        let got = try await ritmus.fetchDayMarkers(from: "2026-11-24", to: "2026-12-07")
        #expect(got == [DayMarkerPayload(day: "2026-12-06", kind: .alcohol, count: 2)])
    }
}
