import Foundation
import Testing
@testable import BoopCore

/// The block builder editing one Egyedi edzés (mezo-r36n9.352). Invented values only.
@Suite("BlockBuilderModel — the custom workout source")
@MainActor
struct BlockBuilderCustomTests {
    static let workoutId = "c5000000-0000-4000-8000-000000000001"

    static func workoutJSON(name: String = "Gyors felsőtest", sets: Int = 3, technique: String? = nil) -> String {
        let t = technique.map { "\"\($0)\"" } ?? "null"
        return #"""
        {"id":"\#(workoutId)","name":"\#(name)","exercises":[
          {"id":"e1","name":"Chest Supported Row","muscle":"back-mid","warmupSets":1,"workingSets":\#(sets),"repMin":8,"repMax":12,
           "targetRIR":2,"type":"compound","catalogId":"\#(PlanFixtures.catRow)","countsTowardVolume":true,
           "technique":\#(t),"techniqueSource":null,"challenge":false},
          {"id":"e2","name":"Preacher Curl","muscle":"biceps","warmupSets":0,"workingSets":3,"repMin":10,"repMax":15,
           "targetRIR":2,"type":"isolation","catalogId":"\#(PlanFixtures.catCurl)","countsTowardVolume":true}]}
        """#
    }

    static func catalog(_ m: BlockBuilderModel, _ name: String) -> CatalogExercise? {
        guard let item = m.catalogList.first(where: { $0.name == name }), let id = UUID(uuidString: item.id) else { return nil }
        return CatalogExercise(id: id, slug: "", name: item.name, muscle: item.muscle ?? "", type: ExerciseType(wire: item.type),
                               stim: 0, fatigue: 0)
    }

    private func model(_ stub: StubTransport, _ id: String?) -> BlockBuilderModel {
        // the style new rows get (mezo-r36n9.449), on every load and reload: none running → balanced
        for _ in 0..<4 { stub.on("listMesocycles", .json(200, "[]")) }
        return BlockBuilderModel(client: PlanFixtures.planClient(stub), source: .custom(id: id), debounce: .milliseconds(20))
    }

    private func loaded(_ stub: StubTransport) async -> BlockBuilderModel {
        stub.on("listCustomWorkouts", .json(200, "[\(Self.workoutJSON())]"))
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        let m = model(stub, Self.workoutId)
        await m.load()
        return m
    }

    private func body(_ sent: StubTransport.Sent) throws -> [String: Any] {
        let text = try #require(sent.body)
        return try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    @Test func customLoadBuildsOneDayDraft() async {
        let stub = StubTransport()
        let m = await loaded(stub)
        #expect(m.phase == .ready)
        #expect(m.isCustom && m.isDetached && !m.isTemplate)
        #expect(m.draft?.days.count == 1)
        #expect(m.draft?.days[0].exercises.map(\.name) == ["Chest Supported Row", "Preacher Curl"])
        #expect(m.customName == "Gyors felsőtest")
        #expect(m.draft?.techniquesEnabled == true)
        #expect(!m.hasChanges)
        #expect(!stub.ops.contains("listWeekProposals"))
        #expect(!stub.ops.contains("getBlockCoverage"))
    }

    @Test func newCustomStartsEmpty() async throws {
        let stub = StubTransport()
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        let m = model(stub, nil)
        await m.load()
        #expect(m.phase == .ready)
        #expect(m.draft?.days.count == 1 && m.draft?.days[0].exercises.isEmpty == true)
        #expect(!stub.ops.contains("listCustomWorkouts"))
        #expect(!m.canSaveCustom)
        m.customName = "Kar nap"
        #expect(!m.canSaveCustom, "a name alone is not a workout")
        let curl = try #require(Self.catalog(m, "Preacher Curl"))
        m.draft?.add(day: 0, catalog: curl, prescription: nil)
        #expect(m.canSaveCustom)
        m.customName = "   "
        #expect(!m.canSaveCustom, "a blank name does not count")
    }

    @Test func renameAloneIsAChange() async {
        let stub = StubTransport()
        let m = await loaded(stub)
        m.customName = "Hosszú felsőtest"
        #expect(m.hasChanges && m.canSaveCustom)
    }

    @Test func customSaveSendsPutWithTechnique() async throws {
        let stub = StubTransport()
        let m = await loaded(stub)
        m.draft?.setTechnique(day: 0, exercise: 0, .restDrop)
        m.draft?.days[0].exercises[0].sets = 4
        stub.on("updateCustomWorkout", .json(200, Self.workoutJSON(sets: 4, technique: "rest_drop")))
        stub.on("listCustomWorkouts", .json(200, "[\(Self.workoutJSON(sets: 4, technique: "rest_drop"))]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        await m.save()
        #expect(m.saveState == .saved)
        let puts = stub.sent.filter { $0.op == "updateCustomWorkout" }
        #expect(puts.count == 1)
        #expect(puts[0].path == "/api/train/custom-workouts/\(Self.workoutId)")
        let b = try body(puts[0])
        #expect(b["name"] as? String == "Gyors felsőtest")
        let rows = try #require(b["exercises"] as? [[String: Any]])
        #expect(rows.count == 2)
        #expect(rows[0]["workingSets"] as? Int == 4)
        #expect(rows[0]["technique"] as? String == "rest_drop")
        #expect(!m.hasChanges, "the re-read is the new baseline")
    }

    @Test func newCustomSaveSendsPostThenPut() async throws {
        let stub = StubTransport()
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        let m = model(stub, nil)
        await m.load()
        m.customName = "Gyors felsőtest"
        let row = try #require(Self.catalog(m, "Chest Supported Row"))
        m.draft?.add(day: 0, catalog: row, prescription: nil)
        stub.on("createCustomWorkout", .json(201, Self.workoutJSON()))
        stub.on("listCustomWorkouts", .json(200, "[\(Self.workoutJSON())]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        await m.save()
        #expect(m.saveState == .saved)
        #expect(m.source == .custom(id: Self.workoutId))
        m.customName = "Átnevezve"
        stub.on("updateCustomWorkout", .json(200, Self.workoutJSON(name: "Átnevezve")))
        stub.on("listCustomWorkouts", .json(200, "[\(Self.workoutJSON(name: "Átnevezve"))]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        await m.save()
        #expect(stub.ops.filter { $0 == "createCustomWorkout" }.count == 1)
        #expect(stub.ops.filter { $0 == "updateCustomWorkout" }.count == 1)
    }

    @Test func customSaveFailureKeepsDraft() async {
        let stub = StubTransport()
        let m = await loaded(stub)
        m.draft?.days[0].exercises[1].sets = 2
        let before = m.draft
        stub.on("updateCustomWorkout", .status(400))
        await m.save()
        if case .failed = m.saveState {} else { Issue.record("expected a failed save, got \(m.saveState)") }
        #expect(m.draft == before)
        #expect(m.hasChanges)
    }

    @Test func customLoadOffline() async {
        let stub = StubTransport()
        stub.on("listCustomWorkouts", .fail(URLError(.notConnectedToInternet)))
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        let m = model(stub, Self.workoutId)
        await m.load()
        #expect(m.phase == .failed(.offline))
    }

    @Test func customDelete() async {
        let stub = StubTransport()
        let m = await loaded(stub)
        stub.on("deleteCustomWorkout", .status(204))
        #expect(await m.deleteCustom())
        #expect(stub.sent.last?.path == "/api/train/custom-workouts/\(Self.workoutId)")
    }

    @Test func customEvaluateRequestIsValid() async throws {
        let stub = StubTransport()
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        _ = await { let m = model(stub, nil); await m.load(); return m }()
        let eval = try #require(stub.sent.first { $0.op == "evaluateMesoPlan" })
        let b = try body(eval)
        let days = try #require(b["days"] as? [[String: Any]])
        #expect(days.count == 1)
        #expect((days[0]["day"] as? String)?.isEmpty == false, "MesoDayInput.day has minLength 1")
        #expect((days[0]["type"] as? String)?.isEmpty == false, "MesoDayInput.type has minLength 1")
        #expect(b["weeks"] as? Int == 1)
        #expect(b["phaseCurve"] as? [String] == ["MAV"], "the enum is MEV · MAV · MRV · Deload")
    }

    @Test func chatDraftSavesThroughTheCard() async throws {
        let stub = StubTransport()
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        let m = model(stub, nil)
        m.customName = "Mell"
        m.seed = [WireExercise(id: nil, name: "Preacher Curl", muscle: "biceps", warmupSets: 0, workingSets: 3, repMin: 10,
                               repMax: 15, targetRIR: 1, anchorWeightKg: nil, type: "isolation", warning: nil, catalogId: nil,
                               countsTowardVolume: nil, trainingStyle: nil, effectiveTrainingStyle: nil, restSec: nil,
                               overrides: nil, technique: nil, techniqueSource: nil, challenge: nil)]
        var got: (String, Int)?
        m.saveDraft = { name, rows in got = (name, rows.count) }
        await m.load()
        #expect(m.draft?.days[0].exercises.count == 1)
        #expect(m.canSaveCustom, "the card's draft saves as it is")
        await m.save()
        #expect(got?.0 == "Mell" && got?.1 == 1 && m.saveState == .saved)
        #expect(!stub.ops.contains("createCustomWorkout"))
    }
}
