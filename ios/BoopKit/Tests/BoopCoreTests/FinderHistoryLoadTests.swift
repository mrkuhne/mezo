import Foundation
import Testing
@testable import BoopCore

/// The planner finder's history (mezo-r36n9.372, plan Task 3): fetched when a finder opens, never failing the builder.
@MainActor
struct FinderHistoryLoadTests {
    static let recordsJSON = #"""
    [{"catalogId":"\#(PlanFixtures.catRow)","name":"Chest Supported Row","muscle":"back","type":"compound",
      "totalVolume":1,"totalSets":1,"totalReps":1,"sessionCount":6,"repRecords":[],
      "recentTopSets":[{"weightKg":55,"reps":10,"date":"2026-12-01"}],"bestSet":{"weightKg":60,"reps":8,"date":"2026-10-15"}},
     {"name":"Preacher Curl","muscle":"biceps","type":"isolation","totalVolume":1,"totalSets":1,"totalReps":1,
      "sessionCount":2,"repRecords":[],"recentTopSets":[]}]
    """#

    private func builder(_ stub: StubTransport) async -> BlockBuilderModel {
        stub.on("getExerciseCatalog", .json(200, PlanFixtures.catalogJSON))
        stub.on("listMesocycles", .json(200, "[]"))
        stub.on("listMesocycles", .json(200, "[]"))   // and the style new rows get (mezo-r36n9.449)
        stub.on("evaluateMesoPlan", .json(200, PlanFixtures.evaluationJSON))
        let m = BlockBuilderModel(client: PlanFixtures.planClient(stub), source: .custom(id: nil), debounce: .milliseconds(20))
        await m.load()
        return m
    }

    @Test func recordsDecodeTheSummary() async throws {
        let stub = StubTransport()
        stub.on("getExerciseRecords", .json(200, Self.recordsJSON))
        let r = try await PlanFixtures.planClient(stub).records()
        #expect(r.count == 2)
        #expect(r[0].catalogId == UUID(uuidString: PlanFixtures.catRow))
        #expect(r[0].last.map(finderSetText) == "55 kg × 10")
        #expect(r[0].best?.weightKg == 60)
        #expect(r[1].catalogId == nil && r[1].last == nil)
    }

    @Test func recordsJoinOntoTheBuildersFinderItems() async throws {
        let stub = StubTransport()
        let m = await builder(stub)
        stub.on("getExerciseRecords", .json(200, Self.recordsJSON))
        await m.loadFinderHistory()
        let row = try #require(m.finderItems.first { $0.name == "Chest Supported Row" })
        let curl = try #require(m.finderItems.first { $0.name == "Preacher Curl" })
        #expect(m.finderHistory.of(row.id)?.sessionCount == 6)
        #expect(m.finderHistory.of(curl.id)?.sessionCount == 2)
    }

    @Test func aFailedRecordsFetchLeavesTheBuilderWorking() async {
        let stub = StubTransport()
        let m = await builder(stub)
        stub.on("getExerciseRecords", .status(500))
        await m.loadFinderHistory()
        #expect(m.phase == .ready)
        #expect(m.finderHistory.isEmpty)
        // The next opening asks again.
        stub.on("getExerciseRecords", .json(200, Self.recordsJSON))
        await m.loadFinderHistory()
        #expect(!m.finderHistory.isEmpty)
    }
}
