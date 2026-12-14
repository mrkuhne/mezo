import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.458 Task 11: Free's AI doors pay from credit when tapped; no other tier ever pays silently.
@Suite(.serialized)
struct CreditPayTests {
    @Test func freeWithGatingPaysOnTap() {
        CreditPay.update(tier: "FREE", gatingEnabled: true)
        #expect(CreditPay.onTap)
        CreditPay.update(tier: "PLUS", gatingEnabled: true)
        #expect(!CreditPay.onTap)
        CreditPay.update(tier: "FREE", gatingEnabled: false)
        #expect(!CreditPay.onTap)
    }

    @Test func chatBodyCarriesPayOnlyWhenFree() throws {
        CreditPay.update(tier: "FREE", gatingEnabled: true)
        let free = String(decoding: try JSONEncoder().encode(ChatSendBody(content: "szia", mode: "auto")), as: UTF8.self)
        #expect(free.contains("\"payWithCredit\":true"))
        CreditPay.update(tier: "PRO", gatingEnabled: true)
        let pro = String(decoding: try JSONEncoder().encode(ChatSendBody(content: "szia", mode: "auto")), as: UTF8.self)
        #expect(!pro.contains("payWithCredit"))
    }
}

extension CreditPayTests {
    @Test func quickDenialCarriesTheBalance() {
        CreditPay.update(tier: "FREE", gatingEnabled: true, balanceTenths: 1, quickPriceTenths: 2)
        let d = CreditPay.quickDenial
        #expect(d.priceTenths == 2 && d.balanceTenths == 1 && d.needsCredit)
    }

    /// mezo-r36n9.476: a bare stream 402 is judged on the refreshed overview, not on a stale tier.
    @Test func refusalReadsTheFreshState() {
        CreditPay.update(tier: "FREE", gatingEnabled: true, balanceTenths: 1, quickPriceTenths: 2)
        #expect(CreditPay.refusal()?.reason == "NOT_ENOUGH_CREDIT")
        CreditPay.update(tier: "FREE", gatingEnabled: true, balanceTenths: 10, quickPriceTenths: 2)
        #expect(CreditPay.refusal() == nil)
        CreditPay.update(tier: "PLUS", gatingEnabled: true, balanceTenths: 0)
        #expect(CreditPay.refusal() == nil)
    }

    @Test func refreshRunsTheHook() async {
        let ran = Ran()
        CreditPay.setRefresher { await ran.mark() }
        await CreditPay.refresh()
        #expect(await ran.done)
        CreditPay.setRefresher(nil)
    }
}

private actor Ran { var done = false; func mark() { done = true } }
