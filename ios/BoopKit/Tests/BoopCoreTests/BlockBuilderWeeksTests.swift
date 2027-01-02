import Foundation
import Testing
@testable import BoopCore

// The block builder over a plan that alternates two weeks (mezo-r36n9.593): each week is measured on its own, an edit
// holds on every day of a workout, and the save sends a workout once.

@Suite("BlockBuilderModel — two alternating weeks", .timeLimit(.minutes(1)))
@MainActor
struct BlockBuilderWeeksTests {
    typealias F = AbFixtures

    /// Answers by the asked week, so the two questions may arrive in either order.
    static func evaluations(a: String = F.evaluationJSON(back: 8), b: String = F.evaluationJSON(back: 4, fit: "below")) -> StubTransport.Reply {
        .answer { body in
            let asked = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any]
            return asked?["weekVariant"] as? String == "B" ? b : a
        }
    }

    static func evaluate(_ stub: StubTransport, times: Int = 1, a: String = F.evaluationJSON(back: 8),
                         b: String = F.evaluationJSON(back: 4, fit: "below")) {
        for _ in 0..<(2 * times) { stub.on("evaluateMesoPlan", evaluations(a: a, b: b)) }
    }

    /// Starts today's week at A or B: `startWeeksAgo` 0 = first week (A), 1 = second (B).
    static func start(weeksAgo: Int) -> String {
        var cal = Calendar(identifier: .iso8601); cal.timeZone = TimeZone(identifier: "Europe/Budapest")!
        let monday = cal.dateInterval(of: .weekOfYear, for: Date())!.start
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: cal.date(byAdding: .day, value: -7 * weeksAgo, to: monday)!)
    }

    private func running(_ stub: StubTransport, weeksAgo: Int = 0, status: String = "active", proposals: String = "[]", days: String? = nil,
                         a: String = F.evaluationJSON(back: 8), b: String = F.evaluationJSON(back: 4, fit: "below"),
                         lockedDay: BlockBuilderModel.LockedDay? = nil, coverage: Bool = false) async -> BlockBuilderModel {
        let start = status == "active" ? Self.start(weeksAgo: weeksAgo) : Self.start(weeksAgo: -3)
        stub.on("listMesocycles", .json(200, F.blocksJSON(status: status, start: start, days: days)))
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listWeekProposals", .json(200, proposals))
        Self.evaluate(stub, a: a, b: b)
        let m = BlockBuilderModel(client: PlanFixtures.planClient(stub), source: status == "active" ? .running : .run(id: F.blockId),
                                  debounce: .seconds(30), lockedDay: lockedDay, coverageHints: coverage)
        await m.load()
        return m
    }

    private func template(_ stub: StubTransport, alternating: Bool = false) async -> BlockBuilderModel {
        stub.on("listMesoTemplates", .json(200, F.templatesJSON(alternating: alternating)))
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        if alternating { Self.evaluate(stub) } else { stub.on("evaluateMesoPlan", .json(200, F.evaluationJSON(back: 8))) }
        let m = BlockBuilderModel(client: PlanFixtures.planClient(stub), source: .template(id: F.templateId), debounce: .seconds(30))
        await m.load()
        return m
    }

    private func body(_ sent: StubTransport.Sent?) throws -> [String: Any] {
        let text = try #require(sent?.body)
        return try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }
    private func rows(_ sent: StubTransport.Sent?) throws -> [[String: Any]] {
        let text = try #require(sent?.body)
        return try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]])
    }

    // MARK: the week on screen

    @Test func opensOnTheWeekHeIsInAndMeasuresBoth() async throws {
        let stub = StubTransport()
        let m = await running(stub, weeksAgo: 1)
        #expect(m.shownWeek == .b && m.currentWeek == .b && m.started)
        #expect(m.muscle("back")?.weeklySets == 4, "the numbers are week B's")
        #expect(m.shownDays == Array(5..<10))
        let asked = try stub.sent.filter { $0.op == "evaluateMesoPlan" }.map(body)
        #expect(Set(asked.map { $0["weekVariant"] as? String }) == ["A", "B"])
        #expect(asked.allSatisfy { ($0["days"] as? [Any])?.count == 10 }, "each question carries the whole plan")
    }

    @Test func switchingTheWeekShowsItsOwnNumbersWithoutAsking() async {
        let stub = StubTransport()
        let m = await running(stub)
        #expect(m.shownWeek == .a && m.muscle("back")?.weeklySets == 8 && m.outside.isEmpty)
        #expect(m.otherWeekOutside == 1, "week B is short of back sets, and only week B")
        let asked = stub.ops.count
        m.shownWeek = .b
        #expect(m.muscle("back")?.weeklySets == 4 && m.outside.count == 1 && m.otherWeekOutside == 0)
        #expect(stub.ops.count == asked)
        #expect(m.shownPath.map(\.week) == [2], "only week B's own weeks")
    }

    @Test func aOneWeekBlockHasNoShownWeek() async {
        let stub = StubTransport()
        let m = await template(stub)
        #expect(m.shownWeek == nil && m.currentWeek == nil && !m.started && m.otherWeekOutside == 0)
        #expect(m.shownDays == Array(0..<5) && m.shownPath.count == 3)
        #expect(stub.sent.last { $0.op == "evaluateMesoPlan" }?.body?.contains("weekVariant") == false)
    }

    @Test func aPlannedBlockAndATemplateOpenOnA() async {
        let planned = await running(StubTransport(), status: "planned")
        #expect(planned.shownWeek == .a && planned.currentWeek == nil && !planned.started)
        let stored = await template(StubTransport(), alternating: true)
        #expect(stored.shownWeek == .a && stored.currentWeek == nil && !stored.started)
    }

    @Test func turningTheWeeksOnAndOffMovesTheShownWeek() async {
        let stub = StubTransport()
        let m = await template(stub)
        m.draft?.turnOnWeeks(length: 7)
        #expect(m.shownWeek == .a && m.shownDays == Array(0..<5))
        Self.evaluate(stub)
        await m.evaluateNow()
        m.shownWeek = .b
        #expect(m.muscle("back")?.weeklySets == 4)
        m.draft?.turnOffWeeks()
        #expect(m.shownWeek == nil)
        stub.on("evaluateMesoPlan", .json(200, F.evaluationJSON(back: 9)))
        await m.evaluateNow()
        #expect(m.muscle("back")?.weeklySets == 9 && m.otherWeekOutside == 0)
    }

    @Test func anEditHoldsOnEveryDayOfTheWorkout() async {
        let m = await running(StubTransport())
        m.draft?.step(day: 0, exercise: 0, by: 1)
        #expect([0, 4, 7].allSatisfy { m.draft?.days[$0].exercises[0].sets == 4 }, "Monday, Friday and week B's Wednesday")
        #expect(m.hasChanges)
        m.draft?.step(day: 7, exercise: 0, by: -1)
        #expect(!m.hasChanges, "taken back from the other week")
    }

    @Test func aProposalOnTwoDaysOfOneWorkoutIsAppliedOnce() async {
        let edit = #"[{"dayIndex":0,"exerciseIndex":0,"delta":1}]"#
        let m = await running(StubTransport(), a: F.evaluationJSON(back: 5, fit: "below", proposal: edit))
        m.applyProposal("back")
        #expect([0, 4, 7].allSatisfy { m.draft?.days[$0].exercises[0].sets == 4 })
    }

    // MARK: the running workout, the weekly review

    @Test func todaysOpenWorkoutHoldsEveryDayItStandsOn() async {
        let m = await running(StubTransport(), lockedDay: .init(dayId: F.dayId(0), weekday: nil))
        #expect(m.lockedDayIndex == 0)
        #expect((0..<10).filter(m.isLocked) == [0, 4, 7])
        let byName = await running(StubTransport(), weeksAgo: 1, lockedDay: .init(dayId: nil, weekday: "Hét"))
        #expect(byName.lockedDayIndex == 5, "this week is B: its Monday")
    }

    @Test func aProposalForTheRunningWorkoutIsNotApplied() async {
        let edit = #"[{"dayIndex":4,"exerciseIndex":0,"delta":1}]"#
        let m = await running(StubTransport(), a: F.evaluationJSON(back: 5, fit: "below", proposal: edit),
                              lockedDay: .init(dayId: F.dayId(0), weekday: nil))
        #expect(m.applicableEdits("back").isEmpty && m.proposalOnlyOnLockedDay("back"), "Friday is the same workout")
    }

    private func proposal(week: Int, row: String, note: String? = nil) -> String {
        #"[{"id":"p1","mesocycleId":"\#(F.blockId)","week":\#(week),"kind":"weekly","status":"pending","mode":"manual","createdAt":"2026-11-23T06:00:00Z","decidedAt":null,"lines":[{"id":"L1","exerciseId":"\#(row)","exerciseName":"x","dayIndex":0,"dayName":"Hét","muscleGroup":"back","kind":"sets","from":3,"to":4,"reasons":[]\#(note.map { #","note":"\#($0)""# } ?? "")}],"muscles":[]}]"#
    }

    @Test func theWeeklyReviewSpeaksOfItsOwnWeekAndTheWholeWorkout() async throws {
        let m = await running(StubTransport(), weeksAgo: 1, proposals: proposal(week: 2, row: F.rowId(5, 0), note: "Könnyen ment."))
        #expect(m.pendingReviewDays == [2, 5, 9], "the B workout's days; Monday of week A is not week B's Monday")
        let rowOnFriday = try #require(m.draft?.days[9].exercises[0])
        #expect(m.aiNote(rowOnFriday) == "Könnyen ment.")
        m.draft?.move(day: 2, from: [0], to: 2)
        #expect(m.needsReviewConfirm, "the same workout, whichever day he opens it on")
    }

    // MARK: advice

    @Test func coverageSpeaksOfTheShownWeek() async throws {
        let stub = StubTransport()
        stub.on("getBlockCoverage", .json(200, PlanCoverageTests.coverageJSON))
        let withIds = F.daysJSON().replacingOccurrences(of: #""workingSets""#, with: #""catalogId":"\#(PlanFixtures.catRow)","workingSets""#)
        let m = await running(stub, days: withIds, coverage: true)
        #expect(try (body(stub.sent.last { $0.op == "getBlockCoverage" })["days"] as? [Any])?.count == 5, "one week")
        #expect(m.draftDay(weekday: 3) == 3)
        #expect(m.coverageFinding("back") != nil)
        stub.on("getBlockCoverage", .json(200, #"{"findings":[]}"#))
        m.shownWeek = .b
        #expect(m.draftDay(weekday: 3) == 8 && m.coverageFinding("back") == nil, "week A's hint is not week B's")
        for _ in 0..<200 where stub.ops.filter({ $0 == "getBlockCoverage" }).count < 2 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(stub.ops.filter { $0 == "getBlockCoverage" }.count == 2)
    }

    // MARK: saving a template

    @Test func aTemplateIsSavedWithItsWeeksAndKeepsWhatThePhoneDoesNotEdit() async throws {
        let stub = StubTransport()
        let m = await template(stub)
        m.draft?.turnOnWeeks(length: 7)
        let key = try #require(m.draft?.days[1].workoutKey)
        m.draft?.put(key, on: 5)
        m.draft?.detach(9)
        stub.on("updateMesoTemplate", .json(200, PlanFixtures.templateJSON()))
        stub.on("listMesoTemplates", .json(200, F.templatesJSON(alternating: true)))
        Self.evaluate(stub)
        await m.save()
        #expect(m.saveState == .saved)
        let sent = try body(stub.sent.last { $0.op == "updateMesoTemplate" })
        let days = try #require(sent["days"] as? [[String: Any]])
        #expect(days.map { $0["weekVariant"] as? String } == Array(repeating: "A", count: 5) + Array(repeating: "B", count: 5))
        #expect(days[5]["workoutKey"] as? String == key && days[5]["type"] as? String == "Kar 1")
        #expect(days[9]["type"] as? String == "A edzés másolat" && days[9]["workoutKey"] as? String != days[0]["workoutKey"] as? String)
        #expect(sent["weeks"] as? Int == 7 && (sent["phaseCurve"] as? [String])?.last == "Deload")
        for d in days {
            #expect(d["id"] == nil)
            for e in try #require(d["exercises"] as? [[String: Any]]) {
                #expect(e["id"] == nil && e["technique"] as? String == "drop" && e["later"] != nil, "the stored row rides along on every day")
            }
        }
        #expect(m.shownWeek == .a && m.draft?.alternates == true)
    }

    @Test func aTemplateTurnedBackSendsNoLetters() async throws {
        let stub = StubTransport()
        let m = await template(stub, alternating: true)
        m.draft?.turnOffWeeks()
        stub.on("updateMesoTemplate", .json(200, PlanFixtures.templateJSON()))
        stub.on("listMesoTemplates", .json(200, F.templatesJSON()))
        stub.on("evaluateMesoPlan", .json(200, F.evaluationJSON(back: 8)))
        await m.save()
        let sent = try body(stub.sent.last { $0.op == "updateMesoTemplate" })
        let days = try #require(sent["days"] as? [[String: Any]])
        #expect(days.count == 5 && days.allSatisfy { $0["weekVariant"] == nil && $0["workoutKey"] == nil })
        #expect(m.shownWeek == nil)
    }

    // MARK: saving a run

    private func reread(_ stub: StubTransport, start: String = BlockBuilderWeeksTests.start(weeksAgo: 0), status: String = "active") {
        stub.on("listMesocycles", .json(200, F.blocksJSON(status: status, start: start)))
        Self.evaluate(stub)
    }
    private static let dayReply = F.dayJSON(0, "Hét", "A edzés", week: "A", ids: true)

    @Test func anEditedWorkoutIsSentOnce() async throws {
        let stub = StubTransport()
        let m = await running(stub)
        m.draft?.step(day: 0, exercise: 0, by: 1)
        m.draft?.days[1].title = "Kar elöl"
        stub.on("renameMesocycleDay", .json(200, String(F.blocksJSON().dropFirst().dropLast())))
        stub.on("replaceDayExercises", .json(200, Self.dayReply))
        reread(stub)
        await m.save()
        #expect(m.saveState == .saved)
        #expect(stub.sent.filter { $0.op == "renameMesocycleDay" }.map(\.path) == ["/api/train/mesocycles/\(F.blockId)/days/\(F.dayId(1))"])
        let days = stub.sent.filter { $0.op == "replaceDayExercises" }
        #expect(days.map(\.path) == ["/api/train/mesocycles/\(F.blockId)/days/\(F.dayId(0))/exercises"], "the server writes it on all its days")
        #expect(try rows(days.first)[0]["workingSets"] as? Int == 4)
    }

    @Test func aMovedDayIsSentWholeWithItsWorkout() async throws {
        let stub = StubTransport()
        let m = await running(stub)
        m.draft?.put(F.key("Kar 2"), on: 7)
        stub.on("replaceDayExercises", .json(200, Self.dayReply))
        reread(stub)
        await m.save()
        let sent = stub.sent.filter { $0.op == "replaceDayExercises" }
        #expect(sent.map(\.path) == ["/api/train/mesocycles/\(F.blockId)/days/\(F.dayId(7))/exercises?workoutKey=\(F.key("Kar 2"))"])
        let row = try rows(sent.first)[0]
        #expect(row["name"] as? String == "Fekvenyomás" && row["overrides"] != nil, "nothing on that day to carry the rest over from")
        #expect(stub.ops.filter { $0 == "renameMesocycleDay" }.isEmpty, "it takes the workout's name with it")
    }

    @Test func aSeparateCopyAndARestDayAreNamedAfterwards() async throws {
        let stub = StubTransport()
        let m = await running(stub)
        m.draft?.detach(4)
        let copy = try #require(m.draft?.days[4].workoutKey)
        m.draft?.rest(on: 8)
        for _ in 0..<2 {
            stub.on("replaceDayExercises", .json(200, Self.dayReply))
            stub.on("renameMesocycleDay", .json(200, String(F.blocksJSON().dropFirst().dropLast())))
        }
        reread(stub)
        await m.save()
        #expect(m.saveState == .saved)
        let writes = stub.sent.filter { ["replaceDayExercises", "renameMesocycleDay"].contains($0.op) }
        #expect(writes.map(\.op) == ["replaceDayExercises", "replaceDayExercises", "renameMesocycleDay", "renameMesocycleDay"])
        #expect(writes[0].path.hasSuffix("\(F.dayId(4))/exercises?workoutKey=\(copy)"))
        #expect(writes[1].path.contains("\(F.dayId(8))/exercises?workoutKey=") && writes[1].body == "[]")
        #expect(try body(writes[2])["type"] as? String == "A edzés másolat")
        #expect(try body(writes[3])["type"] as? String == "Pihenőnap")
    }

    @Test func aPlannedRunTakesTheSwitchInOneStep() async throws {
        let stub = StubTransport()
        let m = await running(stub, status: "planned")
        m.draft?.turnOffWeeks()
        #expect(m.hasChanges)
        stub.on("updateMesocyclePlan", .json(200, String(F.blocksJSON(status: "planned").dropFirst().dropLast())))
        reread(stub, start: Self.start(weeksAgo: -3), status: "planned")
        await m.save()
        #expect(m.saveState == .saved)
        let writes = stub.sent.filter { !["listMesocycles", "getExerciseCatalog", "listWeekProposals", "evaluateMesoPlan"].contains($0.op) }
        #expect(writes.map(\.path) == ["/api/train/mesocycles/\(F.blockId)/plan"])
        let sent = try body(writes.first)
        #expect(sent["weeks"] as? Int == 7 && (sent["days"] as? [[String: Any]])?.count == 5)
        #expect((sent["days"] as? [[String: Any]])?.first?["exercises"] != nil)
    }

    // MARK: the small faults of the first release (mezo-r36n9.623)

    @Test func noWeekIsMarkedInTheLightWeek() async {
        let m = await running(StubTransport(), weeksAgo: 6)
        #expect(m.started && m.shownWeek == .a && m.currentWeek == .a, "the light week takes A's days")
        #expect(m.currentLetter == nil, "but it is not an A week")
        let third = await running(StubTransport(), weeksAgo: 2)
        #expect(third.currentLetter == .a)
    }

    @Test func switchingOffFromWeekBShowsTheNumbersOfA() async {
        let stub = StubTransport()
        let m = await template(stub, alternating: true)
        m.shownWeek = .b
        #expect(m.muscle("back")?.weeklySets == 4)
        m.draft?.turnOffWeeks()
        #expect(m.shownWeek == nil && m.muscle("back")?.weeklySets == 8, "A is what stays; B's numbers belong to days that are gone")
    }

    @Test func anEmptyNewWorkoutInATemplateIsSavedAsARestDay() async throws {
        let stub = StubTransport()
        let m = await template(stub, alternating: true)
        m.draft?.startNew(on: 6)
        stub.on("updateMesoTemplate", .json(200, PlanFixtures.templateJSON()))
        stub.on("listMesoTemplates", .json(200, F.templatesJSON(alternating: true)))
        Self.evaluate(stub)
        await m.save()
        let sent = try body(stub.sent.last { $0.op == "updateMesoTemplate" })
        let day = try #require(sent["days"] as? [[String: Any]])[6]
        #expect(day["type"] as? String == BlockDraft.restTitle && day["workoutKey"] == nil && day["weekVariant"] as? String == "B")
    }

    private func planned(_ stub: StubTransport, start: String) async -> BlockBuilderModel {
        let json = F.blocksJSON(status: "planned", start: start, days: F.oneWeekDaysJSON(ids: true), weeks: 8, curve: F.curve8)
        stub.on("listMesocycles", .json(200, json))
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listWeekProposals", .json(200, "[]"))
        stub.on("evaluateMesoPlan", .json(200, F.evaluationJSON(back: 8)))
        let m = BlockBuilderModel(client: PlanFixtures.planClient(stub), source: .run(id: F.blockId), debounce: .seconds(30), coverageHints: false)
        await m.load()
        return m
    }

    /// On and off again leaves a one-week block: the rows that came from another day have nothing on theirs to keep
    /// their technique, rest and own values, so they go out whole.
    @Test func aWorkoutPutOnADayBeforeSwitchingOffKeepsItsTechnique() async throws {
        let stub = StubTransport()
        let m = await planned(stub, start: "2027-02-01")
        m.draft?.turnOnWeeks(length: 7)
        let kar = try #require(m.draft?.days[1].workoutKey)
        m.draft?.put(kar, on: 0)
        m.draft?.turnOffWeeks()
        m.draft?.step(day: 3, exercise: 0, by: 1)
        stub.on("renameMesocycleDay", .json(200, String(F.blocksJSON().dropFirst().dropLast())))
        for _ in 0..<2 { stub.on("replaceDayExercises", .json(200, Self.dayReply)) }
        stub.on("listMesocycles", .json(200, F.blocksJSON(status: "planned", days: F.oneWeekDaysJSON(ids: true), weeks: 8, curve: F.curve8)))
        stub.on("evaluateMesoPlan", .json(200, F.evaluationJSON(back: 8)))
        await m.save()
        #expect(m.saveState == .saved)
        let sent = stub.sent.filter { $0.op == "replaceDayExercises" }
        #expect(sent.map(\.path) == [0, 3].map { "/api/train/mesocycles/\(F.blockId)/days/\(F.dayId($0))/exercises" })
        for row in try rows(sent.first) {
            #expect(row["technique"] as? String == "drop" && row["techniqueSource"] as? String == "planner" && row["overrides"] as? [String] == ["repRange"])
        }
        #expect(try rows(sent.last)[0]["technique"] == nil, "a row of the day itself is still carried over by the server")
    }

    /// The server moves a planned block to a Monday when its weeks start to alternate; the page can say so beforehand.
    @Test func switchingOnAPlannedBlockNamesItsNewMonday() async {
        let m = await planned(StubTransport(), start: "2027-02-03")
        #expect(m.movedStart == nil)
        m.draft?.turnOnWeeks(length: 7)
        #expect(m.movedStart == "2027-02-08")
        m.draft?.turnOffWeeks()
        #expect(m.movedStart == nil)
        let monday = await planned(StubTransport(), start: "2027-02-01")
        monday.draft?.turnOnWeeks(length: 7)
        #expect(monday.movedStart == nil, "it is a Monday already")
        let stored = await template(StubTransport())
        stored.draft?.turnOnWeeks(length: 7)
        #expect(stored.movedStart == nil, "a template has no start")
    }
}

// The order of the day saves: pure, so a swap of two workouts can be checked without a server.
@Suite("BlockDraft — the order of the day saves in an A–B run")
struct BlockSaveOrderTests {
    typealias F = AbFixtures

    @Test func aOneWeekBlockSendsEveryChangedDay() {
        let base = F.oneWeek()
        var d = base
        d.step(day: 0, exercise: 0, by: 1); d.step(day: 4, exercise: 0, by: 1)
        let plan = d.daySaves(since: base)
        #expect(plan.saves == [.init(day: 0, key: nil), .init(day: 4, key: nil)] && plan.names.isEmpty)
    }

    @Test func aWorkoutLeavesItsLastDayOnlyAfterItStandsSomewhereElse() {
        // Kar 1 leaves both its Tuesdays (1, 6) for Kar 2, and takes over week B's Thursday (8).
        let base = F.draft(), kar1 = base.days[1]
        var d = base
        d.put(F.key("Kar 2"), on: 1); d.put(F.key("Kar 2"), on: 6)
        d.days[8].workoutKey = kar1.workoutKey; d.days[8].title = kar1.title; d.days[8].exercises = kar1.exercises
        let plan = d.daySaves(since: base)
        #expect(plan.saves.map(\.day) == [1, 8, 6], "Thursday takes Kar 1 while a Tuesday still holds it")
        #expect(plan.names.isEmpty)
    }

    @Test func twoWorkoutsThatChangePlacesKeepTheirNames() {
        var base = F.draft()
        base.days = Array(base.days.prefix(4))   // A · Kar 1 · B · Kar 2, each on one day
        base.linkRows()
        var d = base
        let mon = base.days[0], tue = base.days[1]
        d.days[0].workoutKey = tue.workoutKey; d.days[0].title = tue.title; d.days[0].exercises = tue.exercises
        d.days[1].workoutKey = mon.workoutKey; d.days[1].title = mon.title; d.days[1].exercises = mon.exercises
        let plan = d.daySaves(since: base)
        #expect(plan.saves == [.init(day: 0, key: tue.workoutKey), .init(day: 1, key: mon.workoutKey)])
        #expect(plan.names == [1], "Monday's workout stood nowhere when Tuesday took it: the name follows")
    }

    @Test func aWorkoutEditedAndMovedGoesOutOnce() {
        let base = F.draft()
        let d = F.edit({ $0.step(day: 0, exercise: 0, by: 1) }, on: F.edit({ $0.put(F.key("A edzés"), on: 1) }, on: base))
        let plan = d.daySaves(since: base)
        #expect(plan.saves == [.init(day: 1, key: F.key("A edzés"))], "joining writes the workout on all its days")
    }

    @Test func anEmptyNewWorkoutIsARestDay() {
        let base = F.draft()
        let d = F.edit({ $0.startNew(on: 1) }, on: base)
        let plan = d.daySaves(since: base)
        #expect(plan.saves.map(\.day) == [1] && plan.names == [1])
        #expect(d.savedTitle(1) == BlockDraft.restTitle)
    }
}
