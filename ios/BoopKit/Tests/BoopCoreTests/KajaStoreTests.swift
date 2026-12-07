import Foundation
import Testing
@testable import BoopCore

private func day(_ date: String, score: Int?) -> KajaDay {
    KajaDay(date: date, locked: score == nil, kcalToUnlock: score == nil ? 500 : 0, score: score, quality: nil,
            glucose: nil, energy: .init(eatenKcal: 1200, activeKcal: nil, netKcal: nil),
            macros: .init(p: 80, c: 120, f: 40, targetP: 160, targetC: 300, targetF: 85),
            goals: [], contributors: [], meals: [], week: [])
}

@MainActor
private final class Ref { var store: KajaStore?; var seen: Int? }

@MainActor
struct KajaStoreTests {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("kaja-store-\(UUID().uuidString)")

    @Test func showsTheCachedDayBeforeTheNetworkAnswers() async throws {
        let cache = ServerCache(directory: dir)
        try await cache.put(day("2026-12-07", score: 61), endpoint: KajaStore.endpoint, date: "2026-12-07")
        let ref = Ref()
        let store = KajaStore(cache: cache) { date in
            ref.seen = ref.store?.day?.score
            return day(date, score: 74)
        }
        ref.store = store
        await store.load(date: "2026-12-07")
        #expect(ref.seen == 61)
        #expect(store.day?.score == 74)
        #expect(store.stale == false)
    }

    @Test func aFailingFetchKeepsTheCachedDayAndMarksItStale() async throws {
        let cache = ServerCache(directory: dir)
        try await cache.put(day("2026-12-07", score: 61), endpoint: KajaStore.endpoint, date: "2026-12-07")
        let store = KajaStore(cache: cache) { _ in throw FoodFetchError.offline }
        await store.load(date: "2026-12-07")
        #expect(store.day?.score == 61)
        #expect(store.stale)
        #expect(store.problem == .offline)
    }

    @Test func selectingAPastDateLoadsThatDate() async throws {
        let store = KajaStore(cache: nil) { date in day(date, score: date == "2026-12-03" ? 40 : 70) }
        await store.load(date: "2026-12-07")
        await store.select(date: "2026-12-03")
        #expect(store.date == "2026-12-03")
        #expect(store.day?.date == "2026-12-03")
        #expect(store.day?.score == 40)
    }

    @Test func noCacheAndNoNetworkSaysSo() async {
        let store = KajaStore(cache: nil) { _ in throw FoodFetchError.offline }
        await store.load(date: "2026-12-07")
        #expect(store.day == nil)
        #expect(store.problem == .offline)
    }
}
