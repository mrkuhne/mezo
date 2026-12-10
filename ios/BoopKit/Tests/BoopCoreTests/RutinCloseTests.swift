import Testing
@testable import BoopCore

/// Closing a Rutin with or without the running block (mezo-r36n9.357).
@Suite("Rutin — close with the block")
struct RutinCloseTests {
    actor Log { var calls: [String] = []; func add(_ s: String) { calls.append(s) } }

    @Test func rutinOnlyLeavesTheBlockAlone() async throws {
        let log = Log()
        let r = try await RutinClose.run(closeSeason: { await log.add("season") }, blockId: nil,
                                         closeBlock: { id in await log.add("block \(id)") })
        #expect(r == .done)
        #expect(await log.calls == ["season"])
    }

    @Test func withTheBlockClosesSeasonThenBlock() async throws {
        let log = Log()
        let r = try await RutinClose.run(closeSeason: { await log.add("season") }, blockId: "b1",
                                         closeBlock: { id in await log.add("block \(id)") })
        #expect(r == .done)
        #expect(await log.calls == ["season", "block b1"])
    }

    @Test func aSeasonFailureThrowsAndTouchesNoBlock() async {
        let log = Log()
        await #expect(throws: PlanFetchError.offline) {
            _ = try await RutinClose.run(closeSeason: { () async throws(PlanFetchError) in throw .offline }, blockId: "b1",
                                         closeBlock: { id in await log.add("block \(id)") })
        }
        #expect(await log.calls.isEmpty)
    }

    @Test func aBlockFailureAfterTheSeasonIsReportedNotThrown() async throws {
        let r = try await RutinClose.run(closeSeason: {}, blockId: "b1",
                                         closeBlock: { (_: String) async throws(PlanFetchError) in throw .server })
        #expect(r == .blockStillRunning(.server))
    }
}
