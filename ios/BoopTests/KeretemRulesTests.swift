import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 7 · Keretem és kredit (`mezo-r36n9.421.24`): the rules the old and the Porcelán Keretem both read. They
/// moved out of `KeretemPage` and `SzintValaszto` unchanged; these pin the money-facing words and numbers.
@MainActor struct KeretemRulesTests {
    private func overview(tier: String = "PRO", deepUsed: Int = 42, deepTotal: Int = 250,
                          council: Int = -1, night: Int = -1, refresh: Int = 6, extraPrices: Bool = true) -> CreditOverview {
        let prices = extraPrices
            ? #"[{"feature":"DEEP_ANSWER","priceTenths":10},{"feature":"COUNCIL","priceTenths":5},{"feature":"NIGHT_SEARCH","priceTenths":10}]"#
            : #"[{"feature":"DEEP_ANSWER","priceTenths":10}]"#
        let json = #"""
        {"tier":"\#(tier)","comped":false,"renewsOn":null,"balanceTenths":124,"debtTenths":0,"nextGrantTenths":150,
         "ceilingTenths":300,"gatingEnabled":true,"storeEnabled":true,"packTenths":400,
         "allowances":[
          {"feature":"DEEP_ANSWER","used":\#(deepUsed),"total":\#(deepTotal),"resetsOn":null},
          {"feature":"QUICK_ANSWER","used":3,"total":-1,"resetsOn":null},
          {"feature":"MA_REFRESH","used":0,"total":\#(refresh),"resetsOn":null},
          {"feature":"WEEKLY_REVIEW","used":0,"total":0,"resetsOn":null},
          {"feature":"COUNCIL","used":0,"total":\#(council),"resetsOn":null},
          {"feature":"NIGHT_SEARCH","used":0,"total":\#(night),"resetsOn":null}],
         "prices":\#(prices),
         "tiers":[
          {"tier":"FREE","priceHuf":0,"grantTenths":0,"ceilingTenths":0,"allowance":{},"councilDaysPerWeek":0,"nightSearchDaysPerWeek":0},
          {"tier":"PLUS","priceHuf":6990,"grantTenths":150,"ceilingTenths":300,"allowance":{"DEEP_ANSWER":60},"councilDaysPerWeek":2,"nightSearchDaysPerWeek":1},
          {"tier":"PRO","priceHuf":16990,"grantTenths":500,"ceilingTenths":1000,"allowance":{"DEEP_ANSWER":250},"councilDaysPerWeek":7,"nightSearchDaysPerWeek":7}]}
        """#
        return try! JSONDecoder().decode(CreditOverview.self, from: Data(json.utf8))
    }

    private var purchaser: StorePurchaser {
        StorePurchaser(backend: CreditPreview.store, userId: UUID(), post: { _ in }, refresh: {})
    }

    @Test func titleCarriesTheTierAndItsMonthlyPrice() {
        #expect(KeretemRules.title(nil) == "Keretem")
        #expect(KeretemRules.title(overview(tier: "PRO")) == "Pro · \(KeretemRules.huf(16990)) Ft / hó")
        #expect(KeretemRules.title(overview(tier: "PLUS")) == "Plus · \(KeretemRules.huf(6990)) Ft / hó")
        #expect(KeretemRules.title(overview(tier: "FREE")) == "Free")
    }

    @Test func metersDropUnlimitedEverydayItemsAndWhatTheTierLacks() {
        let pro = KeretemRules.meters(overview()).map(\.feature)
        #expect(!pro.contains("QUICK_ANSWER"))      // unlimited everyday item
        #expect(!pro.contains("WEEKLY_REVIEW"))     // none in the tier, not buyable
        #expect(pro.contains("DEEP_ANSWER"))
        #expect(pro.contains("COUNCIL") && pro.contains("NIGHT_SEARCH"))
        // a background feature with none in the tier still shows, as „nincs benne”
        let free = KeretemRules.meters(overview(tier: "FREE", deepTotal: 0, council: 0, night: 0, refresh: 1))
        #expect(free.map(\.feature).contains("COUNCIL"))
        #expect(!free.map(\.feature).contains("DEEP_ANSWER"))
    }

    @Test func backgroundMetersSpeakInDays() {
        let o = overview(council: 2, night: 0)
        #expect(KeretemRules.backgroundValue(o.allowance("COUNCIL")!) == "hetente 2")
        #expect(KeretemRules.backgroundValue(o.allowance("NIGHT_SEARCH")!) == "nincs benne")
        #expect(KeretemRules.backgroundValue(overview().allowance("COUNCIL")!) == "minden nap")
        #expect(KeretemRules.isBackground("COUNCIL") && KeretemRules.isBackground("NIGHT_SEARCH"))
        #expect(!KeretemRules.isBackground("DEEP_ANSWER"))
    }

    @Test func refreshOnFreeCountsTheWeek() {
        let free = overview(tier: "FREE", refresh: 1)
        #expect(KeretemRules.unit(free.allowance("MA_REFRESH")!, free) == "e héten")
        let pro = overview()
        #expect(KeretemRules.unit(pro.allowance("MA_REFRESH")!, pro) == KeretemLabels.unit(for: "MA_REFRESH"))
    }

    @Test func extraPricesFallBackToFiveAndTen() {
        let known = overview()
        #expect(KeretemRules.extraPrice(known.allowance("COUNCIL")!, known) == 5)
        let bare = overview(extraPrices: false)
        #expect(KeretemRules.extraPrice(bare.allowance("COUNCIL")!, bare) == 5)
        #expect(KeretemRules.extraPrice(bare.allowance("NIGHT_SEARCH")!, bare) == 10)
    }

    @Test func eightyPercentNoteOnlyOnAPaidTier() {
        #expect(KeretemRules.deepNearlyUsed(overview(tier: "PLUS", deepUsed: 48, deepTotal: 60)))
        #expect(!KeretemRules.deepNearlyUsed(overview(tier: "PLUS", deepUsed: 47, deepTotal: 60)))
        #expect(!KeretemRules.deepNearlyUsed(overview(tier: "FREE", deepUsed: 0, deepTotal: 0)))
    }

    @Test func packAndProductsKeepTheirStoreIds() {
        #expect(KeretemRules.packAmount(400) == "40")
        #expect(KeretemRules.packAmount(405) == creditText(405))
        #expect(KeretemRules.productId("PLUS") == StorePurchaser.plus)
        #expect(KeretemRules.productId("PRO") == StorePurchaser.pro)
        #expect(KeretemRules.productId("FREE") == nil)
    }

    @Test func pricesAndLegalLinesFallBackWithoutTheStore() {
        let p = purchaser
        let tiers = overview().tiers
        #expect(KeretemRules.tierPrice(tiers[0], purchaser: p) == "0 Ft")
        #expect(KeretemRules.tierPrice(tiers[2], purchaser: p) == "\(KeretemRules.huf(16990)) Ft")
        #expect(KeretemRules.packPrice(purchaser: nil) == "1 990 Ft")
        let renewal = KeretemRules.renewalText(purchaser: p)
        #expect(renewal.hasPrefix("Az előfizetés havonta megújul, amíg le nem mondod az App Store-ban"))
        #expect(renewal.hasSuffix("A próbahét után a Plus 6\u{00A0}990\u{00A0}Ft / hó."))
    }

    /// Every feature and day item wears a clay icon (`kanon.md` §7); the envelope stays drawn.
    @Test func kreditSymbolsUseTheClaySet() {
        for f in ["DEEP_ANSWER", "QUICK_ANSWER", "BASE_AI", "MA_REFRESH", "WEEKLY_REVIEW", "COUNCIL", "NIGHT_SEARCH"] {
            #expect(PCIconSet.keys[PKredit.symbol(for: f)] != nil, "\(f) has no clay icon")
        }
        for k in ["chain-morning", "chain-evening", "checkins", "food", "training", "perfect-day"] {
            #expect(PCIconSet.keys[PKredit.symbol(forDayItem: k)] != nil, "\(k) has no clay icon")
        }
    }
}
