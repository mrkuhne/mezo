import Testing
@testable import BoopCore

/// mezo-r36n9.379: past conversations split into who said what; the memory search reads as memories, not raw text.
@Suite struct ChatMemoryTextTests {
    @Test func testTurns_splitsSpeakersAndCallsTheCoachBoop() {
        let gist = """
        Felhasználó: Képzeld, jó napom volt.
        Mezo: Ez tényleg **jó** napnak hangzik.

        Aztán jött a közös vacsora.
        """
        let turns = ChatMemoryText.turns(gist)
        #expect(turns == [
            ChatMemoryText.Turn(speaker: .me, text: "Képzeld, jó napom volt."),
            ChatMemoryText.Turn(speaker: .boop, text: "Ez tényleg **jó** napnak hangzik.\n\nAztán jött a közös vacsora."),
        ])
        #expect(ChatMemoryText.Speaker.boop.label == "Atlas")
        #expect(ChatMemoryText.Speaker.me.label == "Te")
    }

    @Test func testTurns_plainTextIsOneUnlabelledTurn() {
        #expect(ChatMemoryText.turns("Rövid éjszaka után sűrű délelőtt.")
                == [ChatMemoryText.Turn(speaker: nil, text: "Rövid éjszaka után sűrű délelőtt.")])
        #expect(ChatMemoryText.turns("Boop: akkor a korai fekvés segített.")
                == [ChatMemoryText.Turn(speaker: .boop, text: "akkor a korai fekvés segített.")])
    }

    @Test func testTurns_aTurnCutMidwayStillReads() {
        // a long conversation chunk can start inside Boop's reply
        let turns = ChatMemoryText.turns("idővel, de nem érhető el.\nFelhasználó: értem")
        #expect(turns.map(\.speaker) == [nil, .me])
    }

    @Test func testSearchHits_parsesLinesDropsIdsAndJoinsContinuations() throws {
        let outcome = """
        [Hosszú távú memória]
        - checkin_note|2026-09-29|Barbi hiányzik. [source=check_in;id=db6d;memory_item=6672]
        - chat_turn|2026-12-09|Felhasználó: Mit főzzek?
        Mezo: Ma estére a **csirkemell** lenne a legjobb.

        Röviden: csirke. [source=ai_message;id=8da4;memory_item=11]
        - knowledge_edge|2026-10-01|Rövid alvás --SUPPORTS--> Korábbi lefekvés
        """
        let hits = try #require(ChatMemoryText.searchHits(outcome))
        #expect(hits.count == 3)
        #expect(hits[0] == ChatMemoryText.Hit(kind: "checkin_note", day: "2026-09-29", text: "Barbi hiányzik."))
        #expect(hits[1].kind == "chat_turn")
        #expect(hits[1].text == "Felhasználó: Mit főzzek?\nMezo: Ma estére a **csirkemell** lenne a legjobb.\n\nRöviden: csirke.")
        #expect(hits[2].text == "Rövid alvás → Korábbi lefekvés")
    }

    @Test func testSearchHits_otherToolTextIsNotMemories() {
        #expect(ChatMemoryText.searchHits("gym (Sze): Overhead Press 2×6-10; sport: röpi") == nil)
        #expect(ChatMemoryText.searchHits("") == nil)
    }

    @Test func testReadable_edgesAndLabels() {
        #expect(ChatMemoryText.readable(kind: "knowledge_edge", "Alváshossz --RELATES_TO--> RPE") == "Alváshossz → RPE")
        #expect(ChatMemoryText.readable(kind: "chat_turn", "a [source=x;id=y]") == "a")
        #expect(ChatMemoryText.label("checkin_note", "checkin_note") == "Napi bejegyzés")
        #expect(ChatMemoryText.label("knowledge_edge", "knowledge_edge") == "Összefüggés")
        #expect(ChatMemoryText.label("chat_turn", "chat_turn") == "Korábbi beszélgetés")
        #expect(ChatMemoryText.label("something_new", "something_new") == "Emlék")
        #expect(ChatMemoryText.label("custom", "Saját címke") == "Saját címke")
    }

    @Test func testSearchPersonalMemoryIsNamed() {
        let s = ChatMapping.source(.init(name: "search_personal_memory", why: nil, outcome: "x", failed: nil))
        #expect(s.title == "Emlékeim")
    }
}
