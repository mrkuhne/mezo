import Foundation
import Testing
@testable import BoopCore

/// The answer-icon detail sheets in groups (mezo-r36n9.360): facts by topic, the experts' views by expert.
@Suite struct ChatDetailGroupsTests {
    @Test func mappingKeepsEachFactsTopic() throws {
        let json = #"{"id":"a1","role":"assistant","content":"V","recalled":[{"kind":"knowledge_fact","label":"health","gist":"A","similarity":0.5},{"kind":"knowledge_fact","label":"train","gist":"B","similarity":0.5},{"kind":"knowledge_fact","gist":"C","similarity":0.5}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(m.facts == ["A", "B", "C"])
        #expect(m.factTopics == ["health", "train", ""])
    }

    @Test func factsGroupInAFixedTopicOrderWithTheUnknownLast() {
        let m = ChatMessage(id: "a", mine: false, text: "", facts: ["l1", "h1", "x1", "t1", "h2", "f1"],
                            factTopics: ["life", "health", "weird", "train", "health", "fuel"])
        let groups = ChatDetailGroups.facts(m)
        #expect(groups.map(\.title) == ["Egészség", "Edzés", "Táplálkozás", "Élet", "Egyéb"])
        #expect(groups[0].items == ["h1", "h2"])
        #expect(groups[4].items == ["x1"])
    }

    @Test func factsOfAnOldSavedAnswerFormOneGroup() throws {
        // a conversation cached before topics were kept decodes with no topics at all
        let old = #"{"id":"a","mine":false,"text":"","sources":[],"memories":[],"facts":["A","B"],"followUps":[],"degraded":false,"state":"shown"}"#
        let m = try JSONDecoder().decode(ChatMessage.self, from: Data(old.utf8))
        let groups = ChatDetailGroups.facts(m)
        #expect(groups.count == 1)
        #expect(groups[0].title == "Egyéb" && groups[0].items == ["A", "B"])
    }

    @Test func councilGroupsByExpertInFirstSeenOrder() {
        let m = ChatMessage(id: "a", mine: false, text: "", council: [
            .init(expert: "Edző", verdict: "1"), .init(expert: "Alvás", verdict: "2"), .init(expert: "Edző", verdict: "3"),
        ])
        let groups = ChatDetailGroups.council(m)
        #expect(groups.map(\.title) == ["Edző", "Alvás"])
        #expect(groups[0].items == ["1", "3"])
    }
}

@Suite struct ChatDetailPreviewTests {
    let long = [ChatTextSection(title: "Hétfő", items: ["a", "b", "c"]),
                ChatTextSection(title: "Kedd", items: ["d", "e", "f"]),
                ChatTextSection(title: "Szerda", items: ["g", "h"])]

    @Test func shortContentIsShownWhole() {
        let short = [ChatTextSection(title: "Hétfő", items: ["a", "b", "c"])]
        #expect(ChatDetailGroups.preview(short) == short)
        #expect(!ChatDetailGroups.isLong(short))
    }

    @Test func longContentKeepsTheFirstFiveLinesWithTheirTitles() {
        #expect(ChatDetailGroups.isLong(long))
        #expect(ChatDetailGroups.lineCount(long) == 8)
        #expect(ChatDetailGroups.preview(long) == [ChatTextSection(title: "Hétfő", items: ["a", "b", "c"]),
                                                   ChatTextSection(title: "Kedd", items: ["d", "e"])])
    }
}
