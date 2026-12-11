import Testing
@testable import BoopCore

struct ChatMemoryGroupsTests {
    @Test func groupsByFamilyInTheFixedOrder() {
        let kinds = ["journal_entry", "chat_turn", "daily_summary", "chat_turn", "weekly_summary", "mystery", "checkin_note"]
        let groups = ChatMemoryGroups.group(kinds) { $0 }
        #expect(groups.map(\.title) == ["Korábbi beszélgetések", "Napok", "Saját írásaid", "Hetek, hónapok", "Egyéb"])
        #expect(groups.map(\.items.count) == [2, 2, 1, 1, 1])
    }

    @Test func emptyListHasNoGroups() {
        #expect(ChatMemoryGroups.group([String]()) { $0 }.isEmpty)
    }

    @Test func previewOfAPastTalkIsWhatHeAsked() {
        let gist = "Felhasználó: Mit beszéltünk a röpiről?\nMezo: A röpi nálad **feltölt**."
        #expect(ChatMemoryGroups.preview(kind: "chat_turn", gist) == "Mit beszéltünk a röpiről?")
    }

    @Test func longPreviewIsCut() {
        let text = String(repeating: "szó ", count: 80)
        let p = ChatMemoryGroups.preview(kind: "journal_entry", text, limit: 40)
        #expect(p.hasSuffix("…"))
        #expect(p.count <= 41)
    }
}
