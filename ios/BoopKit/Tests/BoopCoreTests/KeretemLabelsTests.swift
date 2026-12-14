import Testing
@testable import BoopCore

/// mezo-r36n9.458: Keretem names every feature in his words; an unknown one is hidden, never shown as a code.
struct KeretemLabelsTests {
    @Test func knownAndUnknown() {
        #expect(KeretemLabels.label(for: "DEEP_ANSWER") == "Mély válasz")
        #expect(KeretemLabels.label(for: "COUNCIL") == "Szakértők estéje")
        #expect(KeretemLabels.label(for: "NIGHT_SEARCH") == "Éjszakai felismerés")
        #expect(KeretemLabels.label(for: "MA_REFRESH") == "Ma-értékelés frissítése")
        #expect(KeretemLabels.label(for: "WEEKLY_REVIEW") == "Heti áttekintés")
        #expect(KeretemLabels.label(for: "QUICK_ANSWER") == "Gyors válasz")
        #expect(KeretemLabels.label(for: "BASE_AI") == "Alap AI-funkció")
        #expect(KeretemLabels.label(for: "MAIL_ITEM") == "Levelek osztályozása")
        #expect(KeretemLabels.label(for: "SOMETHING_NEW") == nil)
    }

    @Test func tierLinesReadLikeTheSpike() {
        let plus = CreditTierRow(tier: "PLUS", priceHuf: 6990, grantTenths: 150, ceilingTenths: 300,
                                 allowance: ["DEEP_ANSWER": 60, "QUICK_ANSWER": -1, "BASE_AI": -1, "MA_REFRESH": 3,
                                             "WEEKLY_REVIEW": -1],
                                 councilDaysPerWeek: 2, nightSearchDaysPerWeek: 1)
        #expect(KeretemLabels.tierLines(plus) == ["Minden alap AI korlátlanul", "Korlátlan gyors válasz",
            "60 mély válasz havonta", "Naponta 3 Ma-értékelés", "Szakértők estéje hetente kétszer",
            "Éjszakai felismerés hetente egyszer", "Teljes heti áttekintés", "+15 kredit havonta (legfeljebb 30)"])
        let pro = CreditTierRow(tier: "PRO", priceHuf: 16990, grantTenths: 500, ceilingTenths: 1000,
                                allowance: ["DEEP_ANSWER": 250, "QUICK_ANSWER": -1, "BASE_AI": -1, "MA_REFRESH": 6,
                                            "WEEKLY_REVIEW": -1],
                                councilDaysPerWeek: 7, nightSearchDaysPerWeek: 7)
        #expect(KeretemLabels.tierLines(pro).contains("Szakértők estéje minden este"))
        #expect(KeretemLabels.tierLines(pro).contains("Éjszakai felismerés minden éjjel"))
        let free = CreditTierRow(tier: "FREE", priceHuf: 0, grantTenths: 0, ceilingTenths: 0,
                                 allowance: ["MA_REFRESH": 1], councilDaysPerWeek: 0, nightSearchDaysPerWeek: 0)
        #expect(KeretemLabels.tierLines(free) == ["Minden naplózás, terv és grafikon", "AI kreditből, darabonként",
            "Hetente 1 Ma-értékelés", "Rövid heti áttekintés", "A naplózás kreditet hoz"])
    }
}
