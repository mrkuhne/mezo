import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.458: the credit overview — read, kept when offline, and a refusal that names its reason.
@MainActor
struct CreditStoreTests {
    static let overviewJSON = #"""
    {"tier":"PRO","comped":true,"renewsOn":"2027-01-14","balanceTenths":124,"debtTenths":0,"nextGrantTenths":500,
     "ceilingTenths":1000,"gatingEnabled":false,"storeEnabled":false,"packTenths":400,
     "allowances":[{"feature":"DEEP_ANSWER","used":12,"total":250,"resetsOn":"2027-01-14"},
                   {"feature":"SOMETHING_NEW","used":0,"total":3,"resetsOn":"2026-12-21"}],
     "prices":[{"feature":"DEEP_ANSWER","priceTenths":10}],
     "tiers":[{"tier":"FREE","priceHuf":0,"grantTenths":0,"ceilingTenths":0,"allowance":{"MA_REFRESH":1},
               "councilDaysPerWeek":0,"nightSearchDaysPerWeek":0}]}
    """#

    private func store(_ stub: StubTransport, cache: ServerCache? = nil) -> CreditStore {
        let raw = RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "t" })
        return CreditStore(client: CreditClient(raw: raw), cache: cache)
    }

    @Test func refreshDecodesOverview() async {
        let stub = StubTransport()
        stub.on("getCreditOverview", .json(200, Self.overviewJSON))
        let s = store(stub)
        await s.refresh()
        #expect(s.balanceTenths == 124)
        #expect(s.overview?.tier == "PRO")
        #expect(s.overview?.allowances.first?.total == 250)
        #expect(s.stale == false)
    }

    @Test func offlineShowsCached() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let cache = ServerCache(directory: dir)
        let stub = StubTransport()
        stub.on("getCreditOverview", .json(200, Self.overviewJSON))
        stub.on("getCreditOverview", .fail(URLError(.notConnectedToInternet)))
        let first = store(stub, cache: cache)
        await first.refresh()
        let relaunched = store(stub, cache: cache)
        await relaunched.refresh()
        #expect(relaunched.balanceTenths == 124)
        #expect(relaunched.stale == true)
    }

    @Test func denialDecodes402() async {
        let stub = StubTransport()
        stub.on("buyCreditExtra", .json(402,
            #"{"reason":"NOT_ENOUGH_CREDIT","feature":"COUNCIL","priceTenths":5,"balanceTenths":0}"#))
        let s = store(stub)
        let ok = await s.buyExtra(feature: "COUNCIL", date: "2026-12-17")
        #expect(ok == false)
        #expect(s.denial?.reason == "NOT_ENOUGH_CREDIT")
        #expect(s.denial?.priceTenths == 5)
    }

    @Test func buyingReturnsTheNewOverview() async {
        let stub = StubTransport()
        stub.on("buyCreditExtra", .json(200, Self.overviewJSON))
        let s = store(stub)
        let ok = await s.buyExtra(feature: "COUNCIL", date: "2026-12-17")
        #expect(ok)
        #expect(s.balanceTenths == 124)
        #expect(stub.sent.first?.body?.contains("\"feature\":\"COUNCIL\"") == true)
    }
}
