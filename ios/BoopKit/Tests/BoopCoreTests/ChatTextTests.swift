import Testing
@testable import BoopCore

@Suite struct ChatTextTests {
    @Test func testBlocks_splitsHeadingsListsAndParagraphs() {
        let text = """
        Ma a vállad legyen a fő szempont.

        ### Edzés előtt
        - **Ne kompenzálj túl.** Figyeld a vállad.
        * Ugrásnál a minőség számít.
        1. Bemelegítés
        2) Ütések
        ---
        Utolsó sor
        folytatás
        """
        #expect(ChatText.blocks(text) == [
            .paragraph("Ma a vállad legyen a fő szempont."),
            .heading("Edzés előtt"),
            .bullet("**Ne kompenzálj túl.** Figyeld a vállad."),
            .bullet("Ugrásnál a minőség számít."),
            .numbered(1, "Bemelegítés"),
            .numbered(2, "Ütések"),
            .paragraph("Utolsó sor\nfolytatás"),
        ])
    }

    @Test func testBlocks_boldOnlyLineIsAHeading_andHashtagIsNot() {
        #expect(ChatText.blocks("**Holnap**\n#röpi") == [.heading("Holnap"), .paragraph("#röpi")])
    }

    @Test func testInline_rendersBoldWithoutTheMarks() {
        let s = ChatText.inline("ez **vastag** és *dőlt*")
        #expect(String(s.characters) == "ez vastag és dőlt")
        #expect(ChatText.plain("- **A** b") == "A b")
    }

    @Test func testSections_turnsATrainingLineIntoGroups() {
        let got = "Edzésterv (ma, 2026-12-09):\ngym (Sze): Overhead Press 2×6-10, Incline DB Curl 2×10-15, Side Plank 2×10-15; sport: volleyball 18:00 training (120 perc)"
        #expect(ChatText.sections(got) == [
            ChatTextSection(title: "gym (Sze)", items: ["Overhead Press 2×6-10", "Incline DB Curl 2×10-15", "Side Plank 2×10-15"]),
            ChatTextSection(title: "sport", items: ["volleyball 18:00 training (120 perc)"]),
        ])
    }

    @Test func testSections_plainTextStaysOneItem() {
        #expect(ChatText.sections("7 óra 20 percet aludtál, mélyalvás 1 óra 5 perc")
                == [ChatTextSection(title: nil, items: ["7 óra 20 percet aludtál, mélyalvás 1 óra 5 perc"])])
        #expect(ChatText.sections("Reggel 18:00-kor") == [ChatTextSection(title: nil, items: ["Reggel 18:00-kor"])])
    }
}
