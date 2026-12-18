import Foundation
import Testing
@testable import BoopCore

struct TudasShelvesTests {
    static let now = ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z")!
    static func daysAgo(_ d: Double) -> Date { now.addingTimeInterval(-d * 86_400) }

    static func f(_ id: String, _ cat: String, reinforced: Int = 0, source: String = "chat", inPrompt: Bool = true,
                  muted: String? = nil, age: Double = 40, confirmed: Bool = false) -> KnowledgeFact {
        KnowledgeFact(id: id, text: "Tény \(id)", category: cat, source: source, includeInPrompt: inPrompt,
                      reinforcementCount: reinforced, mutedReason: muted, createdAt: daysAgo(age),
                      ownerConfirmedAt: confirmed ? daysAgo(1) : nil)
    }

    static func build(_ facts: [KnowledgeFact], groups: [KnowledgePortrait.Group] = [], usage: [FactUsage] = [],
                      people: [PersonSummary] = []) -> TudasPage {
        TudasShelves.build(facts: facts, people: people, portrait: KnowledgePortrait(text: "Szia", groups: groups),
                           usage: usage, now: now)
    }

    @Test func topicsInFixedOrderEmptyHidden() {
        let p = Self.build([Self.f("1", "life"), Self.f("2", "health"), Self.f("3", "weird")])
        #expect(p.topics.map(\.key) == ["health", "life"])
        #expect(p.topics.last?.count == 2)   // unknown category lands in Életmód
    }

    @Test func hiddenReasonsDropped() {
        let p = Self.build([Self.f("1", "health", inPrompt: false, muted: "refuted"),
                            Self.f("2", "health", inPrompt: false, muted: "superseded"),
                            Self.f("3", "health", inPrompt: false, muted: "merged"),
                            Self.f("4", "health")])
        #expect(p.factCount == 1)
    }

    @Test func ownerMutedStayDimmedAtTheEnd() {
        let p = Self.build([Self.f("1", "health", reinforced: 5, inPrompt: false, muted: "user"), Self.f("2", "health")])
        let g = p.topics[0].groups[0]
        #expect(g.facts.map(\.id) == ["2", "1"])
        #expect(g.facts.last?.muted == true)
        #expect(p.topics[0].usedCount == 1)
    }

    @Test func ungroupedGoToEgyeb() {
        let p = Self.build([Self.f("1", "health"), Self.f("2", "health")],
                           groups: [.init(topic: "health", name: "Térd", art: "ikon-hike", factIds: ["1"])])
        #expect(p.topics[0].groups.map(\.name) == ["Térd", "Egyéb"])
        #expect(p.topics[0].groups.last?.art == "ikon-facts")
    }

    @Test func groupsIgnoreUnknownAndHiddenFacts() {
        let p = Self.build([Self.f("1", "health"), Self.f("2", "health", inPrompt: false, muted: "refuted")],
                           groups: [.init(topic: "health", name: "Szellem", art: "x", factIds: ["2", "99"]),
                                    .init(topic: "train", name: "Rossz téma", art: "x", factIds: ["1"]),
                                    .init(topic: "health", name: "Gyomor", art: "meal-main", factIds: ["1"])])
        #expect(p.topics[0].groups.map(\.name) == ["Gyomor"])
    }

    @Test func freshIsLast14DaysMax6() {
        let facts = (0..<9).map { Self.f("n\($0)", "life", age: Double($0)) } + [Self.f("old", "life", age: 20)]
        let p = Self.build(facts)
        #expect(p.fresh.count == 6)
        #expect(p.fresh.first?.fact.id == "n0")
        #expect(!p.fresh.contains { $0.fact.id == "old" })
    }

    @Test func emptyGroupDropsAfterForget() {
        let groups: [KnowledgePortrait.Group] = [.init(topic: "health", name: "Térd", art: "ikon-hike", factIds: ["1"])]
        let p = Self.build([Self.f("2", "health")], groups: groups)
        #expect(!p.topics[0].groups.contains { $0.name == "Térd" })
        #expect(p.group("health|Térd") == nil)
    }

    @Test func sourceWordsCoverEverySource() {
        let all = ["chat", "pattern", "manual", "weekly_review", "question", "team_chat", "person_fact", "merge"]
        #expect(all.allSatisfy { TudasShelves.sourceWord($0) != "Boop tanulta" })
        #expect(TudasShelves.sourceWord("valami") == "Boop tanulta")
        #expect(TudasShelves.sourceWord("manual") == "te írtad")
    }

    /// Atlas 2.3 (mezo-r36n9.485.7): the source chip of a fact Boop learned without a yes.
    @Test func autoLearnedFactsSayHowTheyWereLearned() throws {
        let json = #"[{"id":"a","factText":"Reggel futsz.","category":"train","source":"chat","autoLearned":"auto"},"#
            + #"{"id":"r","factText":"Fáj a térded.","category":"health","source":"chat","autoLearned":"remember"},"#
            + #"{"id":"c","factText":"Úszol.","category":"train","source":"chat"}]"#
        let facts = try JSONDecoder().decode([KnowledgeFact].self, from: Data(json.utf8))
        #expect(facts.map { TudasShelves.fact($0, use: nil).sourceWord } == ["magától tanultam", "te kérted", "beszélgetésből"])
        #expect(TudasShelves.autoWord("valami") == nil)
    }

    @Test func capsAboveTwelve() {
        #expect(TudasShelves.deckIndicator(count: 12, index: 3) == .dots(count: 12, index: 3))
        #expect(TudasShelves.deckIndicator(count: 41, index: 6) == .text("7 / 41"))
    }

    @Test func certaintyRule() {
        #expect(TudasShelves.certainty(Self.f("1", "life")) == .once)
        #expect(TudasShelves.certainty(Self.f("1", "life", reinforced: 2)) == .confirmed)
        #expect(TudasShelves.certainty(Self.f("1", "life", reinforced: 3)) == .strong)
        #expect(TudasShelves.certainty(Self.f("1", "life", source: "manual")) == .strong)
        #expect(TudasShelves.certainty(Self.f("1", "life", source: "question")) == .strong)
        #expect(TudasShelves.certainty(Self.f("1", "life", confirmed: true)) == .strong)
    }

    @Test func placesSortedLabelledAndRecentLines() {
        let u = FactUsage(factId: "1", total: 14, places: ["weekly": 2, "morning": 9, "chat": 3, "daySummary": 0],
                          recent: [.init(date: "2026-12-09", place: "chat", question: "Mire figyeljek ma az edzésen?"),
                                   .init(date: "2026-12-09", place: "morning", question: "nem mutatjuk"),
                                   .init(date: "2026-12-08", place: "daySummary"),
                                   .init(date: "2026-12-01", place: "weekly")])
        let p = Self.build([Self.f("1", "health")], usage: [u])
        let use = p.topics[0].groups[0].facts[0].use
        #expect(use?.rows.map(\.label) == ["reggeli üzenet", "beszélgetés", "heti összefoglaló"])
        #expect(use?.recent.count == 3)
        #expect(use?.recent[0].dateText == "dec. 9." && use?.recent[0].question == "Mire figyeljek ma az edzésen?")
        #expect(use?.recent[1].question == nil)
        #expect(use?.recent[2].label == "a napod összefoglalása")
    }

    @Test func mostUsedAndUnusedShelves() {
        let usage = [FactUsage(factId: "a", total: 3, places: ["morning": 3]), FactUsage(factId: "b", total: 9, places: ["chat": 9])]
        let p = Self.build([Self.f("a", "life"), Self.f("b", "life"), Self.f("c", "life"),
                            Self.f("d", "life", inPrompt: false, muted: "user")], usage: usage)
        #expect(p.mostUsed.map(\.fact.id) == ["b", "a"])
        #expect(p.unused.map(\.fact.id) == ["c"])   // muted ones are not „not used yet”
        #expect(Self.build([Self.f("c", "life")]).unused.isEmpty)   // no use data at all → no shelf
    }

    @Test func reviewQueueRule() {
        let p = Self.build([Self.f("once", "life", age: 1), Self.f("twice", "life", reinforced: 1),
                            Self.f("mine", "life", confirmed: true), Self.f("muted", "life", inPrompt: false, muted: "user"),
                            Self.f("older", "life", age: 30)])
        #expect(p.reviewQueue.map(\.fact.id) == ["once", "older"])
    }

    @Test func peopleKeepOnlyActiveFacts() {
        let person = PersonSummary(id: "p", name: "Anna", relationshipHu: "párod",
                                   facts: [PersonFact(id: "x", personId: "p", text: "Vega."),
                                           PersonFact(id: "y", personId: "p", text: "Régi.", active: false)])
        let p = Self.build([], people: [person])
        #expect(p.people.first?.facts.map(\.id) == ["x"])
        #expect(p.group("person|p")?.facts.count == 1)
        #expect(!p.isEmpty)
    }
}

struct TudasShelvesCollisionTests {
    @Test func repeatedGroupNamesAndDuplicateIdsDoNotCollide() {
        let a = TudasShelvesTests.f("1", "health"), b = TudasShelvesTests.f("2", "health")
        let p = TudasShelvesTests.build([a, b, a],
                                        groups: [.init(topic: "health", name: "Térd", art: "x", factIds: ["1"]),
                                                 .init(topic: "health", name: "Térd", art: "x", factIds: ["2"]),
                                                 .init(topic: "health", name: "Egyéb", art: "x", factIds: ["2"])])
        let ids = p.topics[0].groups.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(p.topics[0].groups.map(\.name) == ["Térd", "Egyéb"])
    }
}
