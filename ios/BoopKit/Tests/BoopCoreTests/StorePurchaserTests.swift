import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.458 Task 11: a purchase reaches the server, then StoreKit's transaction is finished and the counter
/// re-reads; a cancelled one changes nothing; restore asks the App Store to sync.
@MainActor
struct StorePurchaserTests {
    actor Log {
        var lines: [String] = []
        func add(_ s: String) { lines.append(s) }
    }

    struct FakeBackend: StoreBackend {
        let log: Log
        var cancel = false
        func products(_ ids: [String]) async throws -> [StoreProduct] {
            ids.map { StoreProduct(id: $0, displayPrice: "6 990 Ft", introOffer: $0 == "boop.plus.monthly") }
        }
        func purchase(_ id: String, accountToken: UUID) async throws -> StorePurchase? {
            await log.add("buy:\(id):\(accountToken)")
            if cancel { return nil }
            let log = self.log
            return StorePurchase(jws: "jws-\(id)") { await log.add("finish:\(id)") }
        }
        func restore() async throws -> [StorePurchase] {
            await log.add("sync")
            let log = self.log
            return [StorePurchase(jws: "jws-old") { await log.add("finish:old") }]
        }
    }

    let user = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!

    @Test func purchasePostsAndRefreshes() async {
        let log = Log()
        let p = StorePurchaser(backend: FakeBackend(log: log), userId: user,
                               post: { jws in await log.add("post:\(jws)") },
                               refresh: { await log.add("refresh") })
        let ok = await p.buy("boop.credit.40")
        #expect(ok)
        #expect(await log.lines == ["buy:boop.credit.40:\(user)", "post:jws-boop.credit.40", "finish:boop.credit.40", "refresh"])
    }

    @Test func cancelledPurchaseChangesNothing() async {
        let log = Log()
        let p = StorePurchaser(backend: FakeBackend(log: log, cancel: true), userId: user,
                               post: { jws in await log.add("post:\(jws)") },
                               refresh: { await log.add("refresh") })
        let ok = await p.buy("boop.pro.monthly")
        #expect(!ok)
        #expect(await log.lines == ["buy:boop.pro.monthly:\(user)"])
    }

    @Test func restoreCallsSync() async {
        let log = Log()
        let p = StorePurchaser(backend: FakeBackend(log: log), userId: user,
                               post: { jws in await log.add("post:\(jws)") },
                               refresh: { await log.add("refresh") })
        await p.restore()
        #expect(await log.lines == ["sync", "post:jws-old", "finish:old", "refresh"])
    }

    @Test func productsLoadWithTheTrial() async {
        let p = StorePurchaser(backend: FakeBackend(log: Log()), userId: user, post: { _ in }, refresh: {})
        await p.load()
        #expect(p.products.count == 3)
        #expect(p.product("boop.plus.monthly")?.introOffer == true)
    }

    @Test func aFailedPostDoesNotFinish() async {
        let log = Log()
        let p = StorePurchaser(backend: FakeBackend(log: log), userId: user,
                               post: { _ in throw PlanFetchError.server },
                               refresh: { await log.add("refresh") })
        let ok = await p.buy("boop.credit.40")
        #expect(!ok)
        #expect(await !log.lines.contains("finish:boop.credit.40"))
        #expect(p.failed)
    }
}
