import Foundation
import Testing
@testable import BoopCore

/// The mezociklus life cycle on the phone (mezo-r36n9.288.28): the home's state, pause/resume/delete through the
/// model, the resume end date, the editor's rep ranges, warnings, rename and weeks. Values invented.
@Suite @MainActor
struct MezoLifeCycleTests {
    /// 2026-11-26 10:00 UTC — a Thursday.
    static let now = Date(timeIntervalSince1970: 1_795_687_200)

    private func blocks(_ json: String = PlanFixtures.mezoBlocksJSON()) -> [WireBlock] {
        try! JSONDecoder().decode([WireBlock].self, from: Data(json.utf8))
    }

    private var pausedJSON: String {
        PlanFixtures.mezoBlocksJSON().replacingOccurrences(of: #""status":"active""#,
            with: #""status":"paused","pausedOn":"2026-11-08","pausedWeek":2"#)
    }

    // MARK: the home's state

    @Test func homeStateRunningPausedPlannedOnlyEmpty() {
        let running = mezoCards(blocks: blocks(), templates: [])
        if case .running(let c) = mezoHomeState(running, today: Self.now) { #expect(c.blockId == PlanFixtures.blockId) }
        else { Issue.record("running expected") }

        let paused = mezoCards(blocks: blocks(pausedJSON), templates: [])
        #expect(paused.running?.kind == .paused && paused.running?.pausedWeek == 2)
        if case .paused(_, let days) = mezoHomeState(paused, today: Self.now) { #expect(days == 18) }
        else { Issue.record("paused expected") }

        let onlyPlanned = MezoGroups(running: nil, upcoming: running.upcoming, closed: [], templates: [])
        if case .plannedOnly(let c) = mezoHomeState(onlyPlanned, today: Self.now) { #expect(c.blockId == PlanFixtures.plannedId) }
        else { Issue.record("planned expected") }

        #expect(mezoHomeState(.empty, today: Self.now) == .empty)
    }

    @Test func longPauseWallCardOnlyAfterFourteenDays() {
        // paused 2026-11-08, now 2026-11-26: 18 days → one card that opens the Mezociklus home
        let paused = mezoCards(blocks: blocks(pausedJSON), templates: [])
        let cards = mezoLongPauseWallCandidates(paused, now: Self.now)
        #expect(cards.count == 1)
        #expect(cards.first?.id == MezoWallID.longPause && cards.first?.area == WallSources.edzes)
        #expect(cards.first?.role == .improves && cards.first?.text.contains("18") == true)
        // 13 days: nothing yet
        let short = mezoCards(blocks: blocks(pausedJSON.replacingOccurrences(of: "2026-11-08", with: "2026-11-13")), templates: [])
        #expect(mezoLongPauseWallCandidates(short, now: Self.now).isEmpty)
        // a running run, or nothing cached: nothing
        #expect(mezoLongPauseWallCandidates(mezoCards(blocks: blocks(), templates: []), now: Self.now).isEmpty)
        #expect(mezoLongPauseWallCandidates(nil, now: Self.now).isEmpty)
    }

    @Test func longPauseStartsAtFourteenDays() {
        #expect(mezoDaysSince("2026-11-12", today: Self.now) == 14)
        #expect(mezoDaysSince("2026-11-13", today: Self.now) == 13)
        #expect(MezoHomeState.longPauseDays == 14)
    }

    @Test func resumeEndMovesByWholeWeeks() throws {
        // Started 2026-11-16, stopped in week 2; today (11-26) is week 2 again → no shift.
        var card = try #require(mezoCards(blocks: blocks(pausedJSON), templates: []).running)
        #expect(MezociklusokModel.resumeEnd(paused: card, today: Self.now) == "2026-12-27")
        // Stopped in week 1: today is week 2 → one week later.
        card.pausedWeek = 1
        #expect(MezociklusokModel.resumeEnd(paused: card, today: Self.now) == "2027-01-03")
    }

    // MARK: actions through the model

    private func scriptList(_ stub: StubTransport, json: String) {
        stub.on("listMesocycles", .json(200, json))
        stub.on("listMesoTemplates", .json(200, PlanFixtures.templatesJSON()))
        stub.on("getMesocycleReport", .json(200, PlanFixtures.reportJSON(aiStatus: "ready", volume: false)))
        stub.on("getMesocycleReport", .json(200, PlanFixtures.reportJSON(aiStatus: "ready", volume: false)))
    }

    @Test func pauseThenUndoAndDelete() async throws {
        let stub = StubTransport()
        scriptList(stub, json: PlanFixtures.mezoBlocksJSON())
        stub.on("pauseMesocycle", .json(200, PlanFixtures.startedBlockJSON(status: "paused")))
        scriptList(stub, json: pausedJSON)
        stub.on("resumeMesocycle", .json(200, PlanFixtures.startedBlockJSON(status: "active")))
        scriptList(stub, json: PlanFixtures.mezoBlocksJSON())
        stub.on("deleteMesocycle", .status(204))
        scriptList(stub, json: PlanFixtures.mezoBlocksJSON())
        let m = MezociklusokModel(client: PlanFixtures.planClient(stub), cache: nil, clock: { Self.now })
        await m.load()
        let running = try #require(m.groups.running)

        #expect(await m.pause(running: running) != nil)
        #expect(m.groups.running?.kind == .paused)
        #expect(await m.resume(paused: try #require(m.groups.running)) != nil)
        #expect(m.groups.running?.kind == .running)
        #expect(await m.delete(try #require(m.groups.running)))
        #expect(stub.ops.contains("deleteMesocycle") && m.lastError == nil)
    }

    @Test func deleteTemplateUsesTheTemplateCall() async throws {
        let stub = StubTransport()
        scriptList(stub, json: PlanFixtures.mezoBlocksJSON())
        stub.on("deleteMesoTemplate", .status(204))
        scriptList(stub, json: PlanFixtures.mezoBlocksJSON())
        let m = MezociklusokModel(client: PlanFixtures.planClient(stub), cache: nil, clock: { Self.now })
        await m.load()
        #expect(await m.delete(try #require(m.groups.templates.first)))
        #expect(stub.sent.contains { $0.path == "/api/train/meso-templates/\(PlanFixtures.templateA)" })
    }

    @Test func refusalsReadInHisWords() {
        #expect(MezociklusokModel.message(.conflict("TRAIN_MESO_WEEKS_OVERLAP")).contains("tervezett"))
        #expect(MezociklusokModel.message(.rejected("TRAIN_DAY_NAME_INVALID")).contains("40"))
        #expect(MezociklusokModel.message(.rejected("X")) == "A szerver ezt így nem fogadta el.")
    }

    // MARK: rep ranges and warnings

    @Test func recommendedFollowsTheStyle() {
        #expect(RepRange.recommended(style: nil, main: true).label == "6–10")
        #expect(RepRange.recommended(style: .balanced, main: false).label == "10–15")
        #expect(RepRange.recommended(style: .volume, main: true).label == "10–15")
        #expect(RepRange.recommended(style: .volume, main: false).label == "15–25")
        #expect(RepRange.recommended(style: .heavy, main: true).label == "5–8")
        #expect(RepRange.recommended(style: .heavy, main: false).label == "8–12")
        #expect(RepRange.recommended(style: .allout, main: false).label == "8–12")
        #expect(RepRange.all.map(\.label) == ["3–5", "5–8", "6–10", "8–12", "10–15", "12–20", "15–25", "20–30"])
    }

    @Test func warningThresholds() throws {
        #expect(EditorRules.setsWarning(5) == nil && EditorRules.setsWarning(6) != nil)
        #expect(EditorRules.repsWarning(min: 3, max: 5) != nil && EditorRules.repsWarning(min: 20, max: 30) != nil)
        #expect(EditorRules.repsWarning(min: 8, max: 12) == nil)
        var day = try #require(PlanFixtures.draft.days.first)
        let base = day.exercises[0]
        day.exercises = (0..<3).map { _ in base }
        for i in day.exercises.indices { day.exercises[i].sets = 3 }
        #expect(EditorRules.warnings(day).filter { $0.kind == .muscle }.count == 1, "9 sets on one muscle")
        for i in day.exercises.indices { day.exercises[i].sets = 8 }
        #expect(EditorRules.dayTooHeavy(day), "24 sets in a day")
        #expect(EditorRules.warnings(day).filter { $0.kind == .sets }.count == 3)
    }

    // MARK: rename and weeks

    @Test func renameTrimsAndRefusesEmptyOrLong() {
        var d = PlanFixtures.draft
        let ok = d.renameDay(0, to: "  Felső B  ")
        let empty = d.renameDay(0, to: "   ")
        let long = d.renameDay(0, to: String(repeating: "x", count: 41))
        #expect(ok && d.days[0].title == "Felső B")
        #expect(!empty && !long)
        #expect(d.changes(since: PlanFixtures.draft).names == [0])
    }

    @Test func startedWeekIsThePausedWeekOrTheLiveWeek() {
        // the stored currentWeek lags the weekly rollover: the editor must use what the server uses
        let paused = blocks(pausedJSON.replacingOccurrences(of: #""pausedWeek":2"#, with: #""pausedWeek":3"#))
            .first { $0.status == "paused" }!
        #expect(BlockDraft.startedWeek(of: paused, today: Self.now) == 3)
        // active, started 2026-11-12 (stored currentWeek 2) → 2026-11-26 is its week 3
        let active = blocks(PlanFixtures.mezoBlocksJSON().replacingOccurrences(of: "2026-11-16", with: "2026-11-12"))
            .first { $0.status == "active" }!
        #expect(active.currentWeek == 2)
        #expect(BlockDraft.startedWeek(of: active, today: Self.now) == 3)
        let planned = blocks().first { $0.status == "planned" }!
        #expect(BlockDraft.startedWeek(of: planned, today: Self.now) == 0)
    }

    @Test func aLightWeekUnderWayIsSpentAndNeverSent() {
        var d = PlanFixtures.draft
        d.phaseCurve = ["MEV", "MAV", "MRV", "Deload"]; d.weeks = 4
        // in week 4 (the light week): growing keeps it, adds no second one, and sends no light week
        _ = d.setWeeks(6, lightWeek: 6, started: 4)
        #expect(d.phaseCurve == ["MEV", "MAV", "MRV", "Deload", "MRV", "MRV"])
        #expect(d.lightWeek(after: 4) == nil)
        // a future light week is what goes to the server
        var e = PlanFixtures.draft
        e.phaseCurve = ["MEV", "MAV", "MRV", "Deload"]; e.weeks = 4
        _ = e.setWeeks(5, lightWeek: 5, started: 2)
        #expect(e.lightWeek(after: 2) == 5)
    }

    @Test func resumeMovesAPlannedRunOnlyWhenItIsInTheWay() {
        let planned = mezoCards(blocks: blocks(), templates: []).upcoming.first! // starts 2027-01-04
        #expect(MezociklusokModel.resumedPlannedStart(newEnd: "2027-01-10", planned: planned) == "2027-01-10")
        #expect(MezociklusokModel.resumedPlannedStart(newEnd: "2027-01-04", planned: planned) == nil)
        #expect(MezociklusokModel.resumedPlannedStart(newEnd: "2026-12-30", planned: planned) == nil)
    }

    @Test func aConsolidationBlockWithALightWeekStaysConsolidation() {
        var d = PlanFixtures.draft
        d.phaseCurve = ["MEV", "MEV", "Deload"]; d.weeks = 3
        #expect(d.weekRange(started: 0) == 1...3)
    }

    @Test func weeksKeepStartedWeeksAndMoveACutLightWeek() {
        var d = PlanFixtures.draft // 6 weeks, MEV MAV MAV MAV MRV Deload
        #expect(d.lightWeek == 6)
        #expect(d.weekRange(started: 2) == 4...8)
        #expect(d.weekRange(started: 5) == 6...8)
        let movedA = d.setWeeks(8, lightWeek: 8, started: 2)
        #expect(!movedA)
        #expect(d.phaseCurve == ["MEV", "MAV", "MAV", "MAV", "MRV", "MRV", "MRV", "Deload"])
        let movedB = d.setWeeks(5, lightWeek: 8, started: 2)
        #expect(movedB, "a light week past the end moves")
        #expect(d.phaseCurve.count == 5 && d.lightWeek == 5)
        #expect(d.changes(since: PlanFixtures.draft).weeks)
        _ = d.setWeeks(5, lightWeek: nil, started: 2)
        #expect(d.lightWeek == nil)
    }
}
