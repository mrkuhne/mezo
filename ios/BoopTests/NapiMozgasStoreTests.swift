import BoopCore
import Foundation
import Testing
@testable import Boop

@MainActor
struct NapiMozgasStoreTests {
    private func dir() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("movement-\(UUID().uuidString)") }

    private func train(_ stub: ScriptedTransport) -> TrainClient {
        TrainClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub))
    }

    private func day(_ minutes: Int) -> DayMovement {
        DayMovement(date: "2026-11-10", workoutCount: 0, movementMinutes: minutes, burned: nil,
                    muscular: .init(volumeKg: 0, loadKg: 0, ratio: nil, level: nil, basisDays: 0, bodyweightKnown: true),
                    cardio: nil, muscles: [], crossEffects: [], blocks: [])
    }

    private func json(_ minutes: Int) -> String {
        #"{"date":"2026-11-10","workoutCount":0,"movementMinutes":\#(minutes),"muscular":{"volumeKg":0,"loadKg":0,"basisDays":0,"bodyweightKnown":true},"muscles":[],"crossEffects":[],"blocks":[]}"#
    }

    @Test func showsCacheThenReplacesWithFresh() async throws {
        let cache = ServerCache(directory: dir())
        try await cache.put(day(30), endpoint: NapiMozgasStore.endpoint, date: "2026-11-10")
        let stub = ScriptedTransport()
        let fresh = json(45)
        let (gate, open) = AsyncStream<Void>.makeStream()
        stub.on("getDayMovement") { _ in for await _ in gate { break }; return (200, fresh) }
        let store = NapiMozgasStore(date: "2026-11-10", train: train(stub), cache: cache)
        let loading = Task { await store.load() }
        for _ in 0..<200 where store.state == .loading { try await Task.sleep(for: .milliseconds(10)) }
        #expect(store.state == .loaded(day(30), stale: true))
        open.yield(); open.finish()
        await loading.value
        #expect(store.state == .loaded(day(45), stale: false))
        #expect(await cache.get(DayMovement.self, endpoint: NapiMozgasStore.endpoint, date: "2026-11-10",
                                maxAge: .infinity)?.value.movementMinutes == 45)
    }

    @Test func offlineWithoutCacheShowsOffline() async {
        let stub = ScriptedTransport()
        stub.on("getDayMovement") { _ in throw URLError(.notConnectedToInternet) }
        let store = NapiMozgasStore(date: "2026-11-10", train: train(stub), cache: ServerCache(directory: dir()))
        await store.load()
        #expect(store.state == .offline)
    }

    @Test func offlineWithCacheKeepsStalePage() async throws {
        let cache = ServerCache(directory: dir())
        try await cache.put(day(30), endpoint: NapiMozgasStore.endpoint, date: "2026-11-10")
        let stub = ScriptedTransport()
        stub.on("getDayMovement") { _ in throw URLError(.notConnectedToInternet) }
        let store = NapiMozgasStore(date: "2026-11-10", train: train(stub), cache: cache)
        await store.load()
        #expect(store.state == .loaded(day(30), stale: true))
    }

    @Test func serverErrorWithoutCacheShowsFailed() async {
        let stub = ScriptedTransport()
        stub.on("getDayMovement", 500)
        let store = NapiMozgasStore(date: "2026-11-10", train: train(stub), cache: ServerCache(directory: dir()))
        await store.load()
        #expect(store.state == .failed)
    }
}
