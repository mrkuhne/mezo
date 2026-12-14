#if DEBUG
import Foundation
import HTTPTypes
import OpenAPIRuntime
import BoopCore

/// mezo-r36n9.458: `-preview shell` serves the credit overview from fixtures. `-previewCredit pro|plus|plus80|free|
/// offline` picks the account (default pro); buying an extra spends 0,5 or 1,0 from the shown balance.
enum CreditPreview {
    static var state: String { UserDefaults.standard.string(forKey: "previewCredit") ?? "pro" }
    static let raw = RawJSONClient(transport: CreditPreviewTransport(), baseURL: URL(string: "https://preview.invalid")!,
                                   token: { "preview" })
    static let client = CreditClient(raw: raw)

    nonisolated(unsafe) static var reads = 0
    nonisolated(unsafe) static var balance: Int = state == "free" ? 6 : (state.hasPrefix("plus") ? 124 : 412)

    static func overview() -> String {
        let s = state
        let tier = s == "free" ? "FREE" : (s.hasPrefix("plus") ? "PLUS" : "PRO")
        let deepUsed = s == "plus80" ? 49 : (tier == "PLUS" ? 12 : 42)
        let deepTotal = tier == "PLUS" ? 60 : (tier == "PRO" ? 250 : 0)
        let (grant, ceiling) = tier == "PLUS" ? (150, 300) : (tier == "PRO" ? (500, 1000) : (0, 0))
        let next = max(0, min(grant, ceiling - balance))
        let allowances: String
        switch tier {
        case "FREE":
            allowances = #"""
            {"feature":"MA_REFRESH","used":0,"total":1,"resetsOn":"2026-12-21"},
            {"feature":"WEEKLY_REVIEW","used":0,"total":0,"resetsOn":"2027-01-14"},
            {"feature":"COUNCIL","used":0,"total":0,"resetsOn":"2026-12-21"},
            {"feature":"NIGHT_SEARCH","used":0,"total":0,"resetsOn":"2026-12-21"}
            """#
        case "PLUS":
            allowances = #"""
            {"feature":"DEEP_ANSWER","used":\#(deepUsed),"total":\#(deepTotal),"resetsOn":"2027-01-14"},
            {"feature":"QUICK_ANSWER","used":31,"total":-1,"resetsOn":"2027-01-14"},
            {"feature":"MA_REFRESH","used":1,"total":3,"resetsOn":"2026-12-15"},
            {"feature":"MAIL_ITEM","used":12,"total":40,"resetsOn":"2026-12-15"},
            {"feature":"COUNCIL","used":0,"total":2,"resetsOn":"2026-12-21"},
            {"feature":"NIGHT_SEARCH","used":0,"total":1,"resetsOn":"2026-12-21"}
            """#
        default:
            allowances = #"""
            {"feature":"DEEP_ANSWER","used":\#(deepUsed),"total":\#(deepTotal),"resetsOn":"2027-01-14"},
            {"feature":"QUICK_ANSWER","used":88,"total":-1,"resetsOn":"2027-01-14"},
            {"feature":"MA_REFRESH","used":2,"total":6,"resetsOn":"2026-12-15"},
            {"feature":"MAIL_ITEM","used":30,"total":100,"resetsOn":"2026-12-15"},
            {"feature":"COUNCIL","used":0,"total":-1,"resetsOn":"2026-12-21"},
            {"feature":"NIGHT_SEARCH","used":0,"total":-1,"resetsOn":"2026-12-21"}
            """#
        }
        return #"""
        {"tier":"\#(tier)","comped":\#(tier == "PRO"),"renewsOn":\#(tier == "FREE" ? "null" : "\"2027-01-14\""),
         "balanceTenths":\#(balance),"debtTenths":0,"nextGrantTenths":\#(next),"ceilingTenths":\#(ceiling),
         "gatingEnabled":true,"storeEnabled":\#(UserDefaults.standard.bool(forKey: "previewCreditStore")),"packTenths":400,
         "allowances":[\#(allowances)],
         "prices":[{"feature":"DEEP_ANSWER","priceTenths":10},{"feature":"QUICK_ANSWER","priceTenths":2},
                   {"feature":"BASE_AI","priceTenths":2},{"feature":"MA_REFRESH","priceTenths":2},
                   {"feature":"COUNCIL","priceTenths":5},{"feature":"NIGHT_SEARCH","priceTenths":10},
                   {"feature":"WEEKLY_REVIEW","priceTenths":15}],
         "tiers":[
          {"tier":"FREE","priceHuf":0,"grantTenths":0,"ceilingTenths":0,"allowance":{"MA_REFRESH":1},
           "councilDaysPerWeek":0,"nightSearchDaysPerWeek":0},
          {"tier":"PLUS","priceHuf":6990,"grantTenths":150,"ceilingTenths":300,
           "allowance":{"DEEP_ANSWER":60,"QUICK_ANSWER":-1,"BASE_AI":-1,"MA_REFRESH":3,"WEEKLY_REVIEW":-1,"MAIL_ITEM":40},
           "councilDaysPerWeek":2,"nightSearchDaysPerWeek":1},
          {"tier":"PRO","priceHuf":16990,"grantTenths":500,"ceilingTenths":1000,
           "allowance":{"DEEP_ANSWER":250,"QUICK_ANSWER":-1,"BASE_AI":-1,"MA_REFRESH":6,"WEEKLY_REVIEW":-1,"MAIL_ITEM":100,"PREDICTION":-1},
           "councilDaysPerWeek":7,"nightSearchDaysPerWeek":7}]}
        """#
    }
}

extension CreditPreview {
    /// mezo-r36n9.480: the spike's sample day; `-previewCreditDay kimelo` shows a kímélő day.
    static var day: String {
        let kimelo = UserDefaults.standard.string(forKey: "previewCreditDay") == "kimelo"
        let today = KeretemPage.today()
        return #"""
        {"date":"\#(today)","todayTenths":\#(kimelo ? 0 : 3),"maxTenths":10,"yesterdayTenths":8,"neutral":\#(kimelo),
         "items":[{"key":"chain-morning","tenths":1,"status":"\#(kimelo ? "none" : "done")","detail":"kész"},
                  {"key":"chain-evening","tenths":1,"status":"\#(kimelo ? "none" : "open")","detail":"még nincs kész"},
                  {"key":"checkins","tenths":2,"status":"\#(kimelo ? "none" : "open")","detail":"2 / 4 megvan"},
                  {"key":"food","tenths":2,"status":"\#(kimelo ? "none" : "open")","detail":"kalória ±10 %, fehérje a célig · éjjel dől el"},
                  {"key":"training","tenths":2,"status":"\#(kimelo ? "none" : "done")","detail":"1 / 1 kész"},
                  {"key":"perfect-day","tenths":2,"status":"\#(kimelo ? "none" : "open")","detail":"ha minden megvan, ami mára tervezve volt"}],
         "week":[{"date":"2026-12-14","state":"perfect"},{"date":"2026-12-15","state":"perfect"},
                 {"date":"2026-12-16","state":"short"},{"date":"2026-12-17","state":"perfect"},
                 {"date":"2026-12-18","state":"neutral"},{"date":"2026-12-19","state":"today"},
                 {"date":"2026-12-20","state":"ahead"}],
         "weekPerfectDays":3,"weekNeededDays":5,"weekBonusTenths":10,"weekNeutralDays":1}
        """#
    }
}

struct CreditPreviewTransport: ClientTransport {
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        try await Task.sleep(for: .milliseconds(300))
        if CreditPreview.state == "offline" { throw URLError(.notConnectedToInternet) }
        var h = HTTPFields(); h[.contentType] = "application/json"
        if operationID == "getCreditDay" {
            return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(CreditPreview.day))
        }
        if operationID == "buyCreditExtra" {
            var sent = Data()
            if let body { sent = try await Data(collecting: body, upTo: 1 << 12) }
            let price = String(decoding: sent, as: UTF8.self).contains("NIGHT_SEARCH") ? 10 : 5
            if CreditPreview.balance < price {
                let feature = price == 10 ? "NIGHT_SEARCH" : "COUNCIL"
                return (HTTPResponse(status: .init(code: 402), headerFields: h), HTTPBody(
                    #"{"reason":"NOT_ENOUGH_CREDIT","feature":"\#(feature)","priceTenths":\#(price),"balanceTenths":\#(CreditPreview.balance)}"#))
            }
            CreditPreview.balance -= price
        }
        // `-previewCreditEarn YES`: every re-read after the first acts as if a log earned 0,2 (the roll-up check)
        if operationID != "buyCreditExtra", UserDefaults.standard.bool(forKey: "previewCreditEarn") {
            if CreditPreview.reads > 0 { CreditPreview.balance += 2 }
            CreditPreview.reads += 1
        }
        return (HTTPResponse(status: .ok, headerFields: h), HTTPBody(CreditPreview.overview()))
    }
}

/// `-preview shell`: a pretend App Store (no StoreKit configuration needed): every purchase succeeds.
struct CreditPreviewStore: StoreBackend {
    func products(_ ids: [String]) async throws -> [StoreProduct] {
        ids.map { StoreProduct(id: $0, displayPrice: $0.contains("pro") ? "16 990 Ft" : $0.contains("plus") ? "6 990 Ft" : "1 990 Ft",
                               introOffer: $0.contains("plus")) }
    }
    func purchase(_ id: String, accountToken: UUID) async throws -> StorePurchase? {
        StorePurchase(jws: "preview-\(id)") {}
    }
    func restore() async throws -> [StorePurchase] { [] }
}

extension CreditPreview {
    static var store: StoreBackend { CreditPreviewStore() }
}
#endif
