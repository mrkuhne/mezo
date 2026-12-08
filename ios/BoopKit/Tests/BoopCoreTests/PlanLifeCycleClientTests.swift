import Foundation
import Testing
@testable import BoopCore

/// The mezociklus life-cycle calls (mezo-r36n9.288.28): contract paths, bodies and the refusals the screens read.
@Suite struct PlanLifeCycleClientTests {
    private let id = PlanFixtures.newBlockId

    @Test func pauseAndResumeUseTheirPathsAndDecodeThePausedFields() async throws {
        let stub = StubTransport()
        stub.on("pauseMesocycle", .json(200, #"{"id":"\#(PlanFixtures.newBlockId)","title":"Felső-alsó","status":"paused","weeks":6,"currentWeek":3,"phaseCurve":[],"pausedOn":"2026-12-08","pausedWeek":3}"#))
        stub.on("resumeMesocycle", .json(200, PlanFixtures.startedBlockJSON(status: "active")))
        let c = PlanFixtures.planClient(stub)
        let paused = try await c.pause(id: id)
        #expect(paused.status == "paused" && paused.pausedOn == "2026-12-08" && paused.pausedWeek == 3)
        #expect(try await c.resume(id: id).status == "active")
        #expect(stub.sent.map(\.path) == ["/api/train/mesocycles/\(id)/pause", "/api/train/mesocycles/\(id)/resume"])
    }

    @Test func pauseWhileAWorkoutRunsIsTheRunningRefusal() async throws {
        let stub = StubTransport()
        stub.on("pauseMesocycle", .json(409, #"[{"code":"TRAIN_DAY_WORKOUT_RUNNING","type":"REQUEST"}]"#))
        await #expect(throws: PlanFetchError.dayWorkoutRunning) { try await PlanFixtures.planClient(stub).pause(id: id) }
    }

    @Test func deleteRunAndTemplateUseTheirPaths() async throws {
        let stub = StubTransport()
        stub.on("deleteMesocycle", .status(204))
        stub.on("deleteMesoTemplate", .status(204))
        let c = PlanFixtures.planClient(stub)
        try await c.deleteBlock(id: id)
        try await c.deleteTemplate(id: "7e000000-0000-4000-8000-000000000001")
        #expect(stub.sent.map(\.path) == ["/api/train/mesocycles/\(id)",
                                          "/api/train/meso-templates/7e000000-0000-4000-8000-000000000001"])
    }

    @Test func weeksSendsWeeksAndLightWeekAndReadsTheRefusals() async throws {
        let stub = StubTransport()
        stub.on("updateMesocycleWeeks", .json(200, PlanFixtures.startedBlockJSON(status: "active")))
        stub.on("updateMesocycleWeeks", .json(422, #"[{"code":"TRAIN_MESO_WEEKS_INVALID","type":"REQUEST"}]"#))
        stub.on("updateMesocycleWeeks", .json(409, #"[{"code":"TRAIN_MESO_WEEKS_OVERLAP","type":"REQUEST","params":["Tavasz"]}]"#))
        let c = PlanFixtures.planClient(stub)
        _ = try await c.updateWeeks(id: id, weeks: 6, lightWeek: 6)
        let body = try JSONSerialization.jsonObject(with: Data(try #require(stub.sent[0].body).utf8)) as? [String: Int]
        #expect(body == ["weeks": 6, "lightWeek": 6])
        await #expect(throws: PlanFetchError.rejected("TRAIN_MESO_WEEKS_INVALID")) {
            try await c.updateWeeks(id: id, weeks: 2, lightWeek: nil)
        }
        await #expect(throws: PlanFetchError.conflict("TRAIN_MESO_WEEKS_OVERLAP")) {
            try await c.updateWeeks(id: id, weeks: 8, lightWeek: nil)
        }
    }

    @Test func renameDaySendsTheNameWithPatch() async throws {
        let stub = StubTransport()
        stub.on("renameMesocycleDay", .json(200, PlanFixtures.startedBlockJSON(status: "active")))
        _ = try await PlanFixtures.planClient(stub).renameDay(blockId: id, dayId: "d0000000-0000-4000-8000-000000000001", name: "Felső B")
        #expect(stub.sent[0].path == "/api/train/mesocycles/\(id)/days/d0000000-0000-4000-8000-000000000001")
        let body = try JSONSerialization.jsonObject(with: Data(try #require(stub.sent[0].body).utf8)) as? [String: String]
        #expect(body == ["type": "Felső B"])
    }
}
