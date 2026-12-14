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
}
