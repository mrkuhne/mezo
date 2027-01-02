import Foundation
import Testing
@testable import BoopCore

private func nightRow(_ date: String, bed: String? = "23:05", wake: String? = "06:17", total: Int = 398, stages: Bool = true) -> String {
    let clock = "\(bed.map { #""bedtime":"\#($0)","# } ?? "")\(wake.map { #""wakeup":"\#($0)","# } ?? "")"
    let parts = stages ? #""deepMin":80,"remMin":88,"lightMin":230,"awakeMin":34,"sleepingHr":52,"# : ""
    let steps = stages ? #"{"stage":2,"minutes":230},{"stage":3,"minutes":80},{"stage":0,"minutes":34},{"stage":1,"minutes":88}"# : ""
    return #"{"date":"\#(date)",\#(clock)\#(parts)"totalMin":\#(total),"hypnogram":[\#(steps)]}"#
}

private func nightJSON(date: String = "2026-11-10", state: String = "ready", headline: String = "Nyugodt éjszaka", ai: Bool = true) -> String {
    #"""
    {"date":"\#(date)","daytime":[{"date":"2026-11-09","start":"13:10","end":"14:05","totalMin":50}],
     "nights":[\#(nightRow("2026-11-08", bed: nil, wake: nil, total: 420, stages: false)),\#(nightRow(date))],
     "reviewState":"\#(state)",
     "review":{"headline":"\#(headline)","paragraphs":["Első.","Második."],"tonight":"Ma este 22:30-kor feküdj le.","aiWords":\#(ai)},
     "before":{"says":"Későn értél haza.","items":[{"kind":"load","title":"Napi terhelés","text":"Könnyű napod volt.","notable":false},
       {"kind":"bedtime","time":"23:05","title":"Lefekvés","text":"Később a szokásosnál.","notable":true}],"notSeen":"Nem írtál be étkezést."}}
    """#
}

private final class PulseReader: HealthReader, @unchecked Sendable {
    var asked: [DateInterval] = []
    /// How many reads bring nothing first (Health is locked, the page was left).
    var empty = 0
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] { [] }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] { [] }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? { nil }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] { [] }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] {
        asked.append(DateInterval(start: from, end: to))
        if asked.count <= empty { return [] }
        return (0..<60).map { i in
            let s = from.addingTimeInterval(Double(i) * 300)
            return HeartRateBucket(start: s, end: s.addingTimeInterval(300), avg: i == 30 ? 46 : 54, min: 44, max: 60)
        }
    }
}

@MainActor
struct NightStoreTests {
    private let stub = StubTransport()
    private let reader = PulseReader()
    private final class Count { var signedOut = 0 }
    private let count = Count()
    private var budapest: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }

    private func store(cache: ServerCache? = nil) -> NightStore {
        let c = count
        return NightStore(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), reader: reader, cache: cache,
                          calendar: budapest, pause: { _ in }, onUnauthorized: { c.signedOut += 1 })
    }

    /// `mezo-r36n9.634`: the page tells the short rule words from Atlas's own, kept while newer ones are made.
    @Test func tellsTheRuleWordsFromTheWrittenOnes() async throws {
        stub.on("getBoopNight", .json(200, nightJSON(state: "ready", ai: false)))
        let rule = store()
        await rule.load(day: "2026-11-10")
        #expect(rule.page?.review?.aiWords == false)

        stub.on("getBoopNight", .json(200, nightJSON(state: "ready")))
        let written = store()
        await written.load(day: "2026-11-10")
        #expect(written.page?.review?.aiWords == true)
    }

    /// Offline nothing is being written that he could wait for: the saved words show, not the sign.
    @Test func aFailedAskingIsNotTakenForWriting() async throws {
        #expect(NightStore.beingWritten(writing: true, asking: true, failed: false))
        #expect(!NightStore.beingWritten(writing: true, asking: true, failed: true))
        #expect(!NightStore.beingWritten(writing: true, asking: false, failed: false))   // the asking ran out
        #expect(!NightStore.beingWritten(writing: false, asking: true, failed: false))

        let cache = ServerCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent("night-\(UUID().uuidString)"))
        for _ in 0...NightStore.waits.count { stub.on("getBoopNight", .json(200, nightJSON(state: "writing", ai: false))) }
        await store(cache: cache).load(day: "2026-11-10")
        for _ in 0...NightStore.waits.count { stub.on("getBoopNight", .fail(URLError(.notConnectedToInternet))) }
        let offline = store(cache: cache)
        await offline.load(day: "2026-11-10")
        #expect(offline.page?.writing == true && offline.failed)
        #expect(!offline.beingWritten && !offline.firstAnswerComing)
    }

    @Test func readsTheNightsTheReviewAndThePulse() async throws {
        stub.on("getBoopNight", .json(200, nightJSON()))
        let s = store()
        await s.load(day: "2026-11-10")
        let page = try #require(s.page)
        #expect(page.nights.map(\.date) == ["2026-11-08", "2026-11-10"])
        #expect(page.daytime == [DaytimeSleep(date: "2026-11-09", start: "13:10", end: "14:05", totalMin: 50)])
        #expect(page.night?.deepMin == 80)
        #expect(page.review?.paragraphs == ["Első.", "Második."])
        #expect(page.review?.tonight == "Ma este 22:30-kor feküdj le.")
        #expect(page.before?.says == "Későn értél haza." && page.before?.notSeen == "Nem írtál be étkezést.")
        #expect(page.before?.items.map(\.time) == [nil, "23:05"] && page.before?.notableCount == 1)
        #expect(!s.failed && !s.loading && !s.waiting)
        // the pulse is asked for this night alone: 23:05 the evening before to 06:17
        #expect(reader.asked.count == 1)
        #expect(reader.asked.first?.duration == 25_920.0)   // 7 h 12 min
        #expect(reader.asked.first?.end == budapest.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 6, minute: 17)))
        #expect(s.pulse?.lowest?.bpm == 44)   // the lowest reading, not the lowest average
    }

    @Test func asksAgainWhileTheEvaluationIsBeingWritten() async {
        stub.on("getBoopNight", .json(200, nightJSON(state: "writing", headline: "Rövid szavak")))
        stub.on("getBoopNight", .json(200, nightJSON(state: "writing", headline: "Rövid szavak")))
        stub.on("getBoopNight", .json(200, nightJSON(headline: "Hosszú értékelés")))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(stub.ops.count == 3)
        #expect(s.page?.review?.headline == "Hosszú értékelés")
        #expect(!s.waiting)
        #expect(reader.asked.count == 1)   // the same night's pulse is read once
    }

    @Test func theShortWordsStayWhenTheEvaluationNeverComes() async {
        for _ in 0...NightStore.waits.count { stub.on("getBoopNight", .json(200, nightJSON(state: "writing", headline: "Rövid szavak"))) }
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(stub.ops.count == NightStore.waits.count + 1)
        #expect(s.page?.review?.headline == "Rövid szavak")
        #expect(!s.waiting && !s.loading)
    }

    @Test func oneLostRequestDoesNotEndTheAsking() async {
        stub.on("getBoopNight", .json(200, nightJSON(state: "writing", headline: "Rövid szavak")))
        stub.on("getBoopNight", .fail(URLError(.networkConnectionLost)))
        stub.on("getBoopNight", .json(200, nightJSON(headline: "Hosszú értékelés")))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(s.page?.review?.headline == "Hosszú értékelés")
        #expect(!s.failed && !s.waiting)
    }

    @Test func aPulseThatDidNotComeIsAskedForAgain() async {
        reader.empty = 1
        stub.on("getBoopNight", .json(200, nightJSON()))
        stub.on("getBoopNight", .json(200, nightJSON()))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(s.pulse == nil)
        await s.load(day: "2026-11-10")
        #expect(s.pulse?.lowest?.bpm == 44)   // the lowest reading, not the lowest average
    }

    @Test func aNewLoadForgetsTheLastFailure() async {
        stub.on("getBoopNight", .fail(URLError(.notConnectedToInternet)))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(s.failed)
        stub.on("getBoopNight", .json(200, nightJSON()))
        await s.load(day: "2026-11-10")
        #expect(!s.failed && s.page != nil)
    }

    @Test func anUnknownStateIsReadAsReady() async {
        stub.on("getBoopNight", .json(200, nightJSON(state: "valami-uj")))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(stub.ops.count == 1)
        #expect(s.page?.writing == false)
    }

    @Test func theSavedDayShowsWhenTheServerIsAway() async {
        let cache = ServerCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent("night-\(UUID().uuidString)"))
        stub.on("getBoopNight", .json(200, nightJSON()))
        await store(cache: cache).load(day: "2026-11-10")
        stub.on("getBoopNight", .fail(URLError(.notConnectedToInternet)))
        let next = store(cache: cache)
        await next.load(day: "2026-11-10")
        #expect(next.page?.night?.totalMin == 398)
        #expect(next.failed)
        // another day's saved page is not today's
        stub.on("getBoopNight", .fail(URLError(.notConnectedToInternet)))
        await next.load(day: "2026-11-11")
        #expect(next.page == nil && next.pulse == nil)
    }

    @Test func anExpiredSignInHandsOver() async {
        stub.on("getBoopNight", .status(401))
        let s = store()
        await s.load(day: "2026-11-10")
        #expect(count.signedOut == 1)
        #expect(s.page == nil && !s.failed)
    }

    @Test func anOlderNightsPulseIsReadOnItsOwnAndLeavesLastNightsAlone() async throws {
        stub.on("getBoopNight", .json(200, nightJSON()))
        let s = store()
        await s.load(day: "2026-11-10")
        let last = s.pulse
        let older = await s.pulse(of: Night(date: "2026-11-05", bedtime: "23:30", wakeup: "06:30", totalMin: 400))
        #expect(older != nil && s.pulse == last)
        #expect(reader.asked.last?.end == budapest.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 6, minute: 30)))
        #expect(await s.pulse(of: Night(date: "2026-11-05", totalMin: 400)) == nil)   // no clock times, nothing to ask
        #expect(reader.asked.count == 2)
    }
}

struct NightChartTests {
    private func night(_ date: String, _ bed: String?, _ wake: String?, _ total: Int = 400) -> Night {
        Night(date: date, bedtime: bed, wakeup: wake, totalMin: total)
    }

    @Test func theSpanCrossesMidnight() {
        #expect(night("2026-11-10", "23:05", "06:17").spanMin == 432)
        #expect(night("2026-11-10", "00:35", "07:10").spanMin == 395)
        #expect(night("2026-11-10", nil, "07:10").spanMin == nil)
    }

    @Test func stagesComeFromTheSumsOrTheSteps() {
        #expect(Night(date: "d", totalMin: 400, deepMin: 80, remMin: 90, lightMin: 230, awakeMin: 20).stageMinutes == [20, 90, 230, 80])
        let steps = Night(date: "d", totalMin: 100, hypnogram: [.init(stage: 2, minutes: 60), .init(stage: 0, minutes: 5), .init(stage: 3, minutes: 40)])
        #expect(steps.stageMinutes == [5, 0, 60, 40])
        // a night written in by hand has none, even when the awake minutes are known
        #expect(Night(date: "d", totalMin: 400).stageMinutes == nil)
        #expect(Night(date: "d", totalMin: 400, awakeMin: 12).stageMinutes == nil)
        // „asleep" alone, which a device without stages sends as light sleep, is no stage
        #expect(Night(date: "d", totalMin: 400, deepMin: 0, remMin: 0, lightMin: 400, awakeMin: 12).stageMinutes == nil)
        #expect(Night(date: "d", totalMin: 100, hypnogram: [.init(stage: 2, minutes: 60), .init(stage: 0, minutes: 5), .init(stage: 2, minutes: 40)]).stageMinutes == nil)
    }

    @Test func theNightsRealLengthCountsTheClockChange() throws {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest")!
        func hours(_ date: String, _ bed: String, _ wake: String) throws -> Double {
            try #require(nightInterval(night(date, bed, wake), calendar: c)).duration / 3600
        }
        #expect(try hours("2026-10-25", "23:00", "07:00") == 9)    // the clock went back
        #expect(try hours("2026-03-29", "23:00", "07:00") == 7)    // and forward
        #expect(try hours("2026-11-01", "23:00", "07:00") == 8)    // over the end of a month
        #expect(try hours("2026-11-10", "00:35", "07:05") == 6.5)
        #expect(nightInterval(night("2026-11-10", nil, "07:05"), calendar: c) == nil)
    }

    @Test func theAxisLeavesRoomForTheBedAndWakeTimes() {
        let t = NightAxis.ticks(bedtime: "23:05", minutes: 432)
        #expect(t.map(\.label) == ["02:00", "04:00"])   // the middle of the night, not its first half
        #expect(t.allSatisfy { $0.at > 0.22 && $0.at < 0.78 })
        #expect(NightAxis.ticks(bedtime: "00:35", minutes: 395).map(\.label) == ["03:00", "05:00"])
        #expect(NightAxis.ticks(bedtime: "21:30", minutes: 660).map(\.label) == ["00:00", "03:00", "06:00"])
        #expect(NightAxis.ticks(bedtime: "02:00", minutes: 300).map(\.label) == ["04:00", "05:00"])
        #expect(NightAxis.ticks(bedtime: "02:50", minutes: 30).count <= 1)
        #expect(NightAxis.ticks(bedtime: "xx", minutes: 400).isEmpty)
    }

    @Test func everyDayHasItsPlace() {
        let days = nightDays([night("2026-11-08", "23:00", "07:00"), night("2026-11-10", "23:00", "07:00")], endingOn: "2026-11-10", count: 4)
        #expect(days.map(\.date) == ["2026-11-07", "2026-11-08", "2026-11-09", "2026-11-10"])
        #expect(days.map { $0.night != nil } == [false, true, false, true])
        #expect(averageSleep(days) == nil)   // two nights are no average
        // over a month's end and the clock change
        #expect(nightDays([], endingOn: "2026-11-01", count: 3).map(\.date) == ["2026-10-30", "2026-10-31", "2026-11-01"])
        #expect(nightDays([], endingOn: "2026-10-26", count: 3).map(\.date) == ["2026-10-24", "2026-10-25", "2026-10-26"])
    }

    @Test func theRhythmPutsBothSidesOfMidnightOnOneScale() throws {
        let days = nightDays([night("2026-11-08", "23:20", "06:50"), night("2026-11-09", "00:40", "07:30"), night("2026-11-10", "23:00", "06:40")],
                             endingOn: "2026-11-10", count: 5)
        let r = try #require(NightRhythm(days, target: "22:30"))
        #expect(r.top == 600)       // 22:00
        #expect(r.bottom == 1200)   // 08:00
        #expect(r.averageBed == "23:40")
        #expect(r.marks.first?.label == "22:00")
        #expect(r.fraction(NightRhythm.afterNoon("03:00")!) == 0.5)
        #expect(NightRhythm(nightDays([night("2026-11-10", nil, nil)], endingOn: "2026-11-10", count: 5), target: "22:30") == nil)
    }

    @Test func aFewReadingsAreNoCurve() {
        #expect(NightPulse((0..<11).map { .init(at: Double($0) / 11, bpm: 50) }) == nil)
        #expect(NightPulse((0..<12).map { .init(at: Double($0) / 12, bpm: 50) })?.average == 50)
    }

    private func pulse(_ low: Double, _ high: Double) throws -> NightPulse {
        try #require(NightPulse((0..<24).map { .init(at: Double($0) / 24, bpm: $0 == 3 ? high : $0 == 15 ? low : (low + high) / 2) }))
    }

    /// mezo-r36n9.628: the pulse chart carries numbers; a few round ones, whatever the night's range.
    @Test func thePulseStandsOnAScaleOfRoundNumbers() throws {
        #expect(try pulse(46, 61).scale.ticks == [50, 55, 60])
        #expect(try pulse(48, 73).scale.ticks == [50, 60, 70])
        #expect(try pulse(44, 101).scale.ticks == [60, 80, 100])
        #expect(try pulse(46, 61).scale.low == 46)
        #expect(try pulse(46, 61).scale.high == 61)
        // a flat night is not blown up to a mountain: it runs in the middle of its own scale
        let flat = try pulse(50, 52).scale
        #expect(flat.low == 45 && flat.high == 57)
        #expect(flat.ticks == [45, 50, 55])
        for low in stride(from: 38.0, through: 70, by: 1.3) {
            for span in stride(from: 0.0, through: 90, by: 3.7) {
                #expect((2...4).contains(try pulse(low, low + span).scale.ticks.count), "\(low) + \(span)")
            }
        }
    }

    /// The curve is a five-minute average; its two ends are readings, also when both fell in the same five minutes.
    @Test func theRangeIsWhatWasMeasured() throws {
        let from = Date(timeIntervalSince1970: 1_800_000_000), to = from.addingTimeInterval(20 * 300)
        func buckets(_ low: Int, _ high: Int) -> [HeartRateBucket] {
            (0..<20).map { i in
                let s = from.addingTimeInterval(Double(i) * 300)
                return HeartRateBucket(start: s, end: s.addingTimeInterval(300), avg: 50, min: i == low ? 43 : 49, max: i == high ? 71 : 51)
            }
        }
        for (low, high) in [(4, 12), (7, 7), (0, 19), (19, 0)] {
            let p = try #require(NightPulse(buckets(low, high), from: from, to: to))
            #expect(p.lowest?.bpm == 43 && p.highest?.bpm == 71 && p.average == 50)
            #expect(p.points.count == 22)
            #expect(p.points.map(\.at) == p.points.map(\.at).sorted() && p.points.allSatisfy { (0...1).contains($0.at) })
        }
        // one reading in every five minutes (a ring): the curve as it is
        let ring = (0..<20).map { i in
            let s = from.addingTimeInterval(Double(i) * 300)
            return HeartRateBucket(start: s, end: s.addingTimeInterval(300), avg: 50 + Double(i % 3), min: 50 + Double(i % 3), max: 50 + Double(i % 3))
        }
        #expect(NightPulse(ring, from: from, to: to)?.points.count == 20)
        #expect(NightPulse(Array(buckets(1, 2).prefix(11)), from: from, to: to) == nil)
    }

    @Test func theEndsOfTheNightsPulseAreItsOwnPoints() throws {
        let p = try pulse(46.4, 60.7)
        #expect(p.lowest == .init(at: 15.0 / 24, bpm: 46.4))
        #expect(p.highest == .init(at: 3.0 / 24, bpm: 60.7))
    }
}
