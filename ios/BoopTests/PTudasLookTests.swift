import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 6 · „Mit tud rólam Atlas" (`mezo-r36n9.421.35`): the pure rules of the Porcelán page, held to the old
/// screen's words one for one (`TudasPage`, `TudasFactPage`, `TudasReview`).
@MainActor struct PTudasLookTests {
    private static let now = ISO8601DateFormatter().date(from: "2026-12-10T12:00:00Z")!

    private static func f(_ id: String, _ cat: String, reinforced: Int = 0, confirmed: Bool = false,
                          age: Double = 40) -> KnowledgeFact {
        KnowledgeFact(id: id, text: "Tény \(id)", category: cat, source: "chat", reinforcementCount: reinforced,
                      createdAt: now.addingTimeInterval(-age * 86_400), ownerConfirmedAt: confirmed ? now : nil)
    }

    private static func page(_ facts: [KnowledgeFact], groups: [KnowledgePortrait.Group] = [],
                             usage: [FactUsage] = [], people: [PersonSummary] = []) -> TudasPage {
        TudasShelves.build(facts: facts, people: people, portrait: KnowledgePortrait(text: "Szia", groups: groups),
                           usage: usage, now: now)
    }

    /// The page is neutral; a topic's mark wears its area's hue, a person's group stays neutral.
    @Test func huesFollowTheTopic() {
        #expect(PTudasLook.topicHue("health") == .lavender)
        #expect(PTudasLook.topicHue("train") == .load)
        #expect(PTudasLook.topicHue("fuel") == .food)
        #expect(PTudasLook.topicHue("life") == .recovery)

        let p = Self.page([Self.f("1", "train")], groups: [.init(topic: "train", name: "Térd", art: "ikon-hike", factIds: ["1"])],
                          people: [PersonSummary(id: "p", name: "Anna", facts: [PersonFact(id: "x", personId: "p", text: "Futni jár")])])
        #expect(PTudasLook.groupHue(p, "train|Térd") == .load)
        #expect(PTudasLook.groupHue(p, "person|p") == .neutral)
        #expect(PTudasLook.groupHue(p, "nincs ilyen") == .neutral)
        #expect(PTudasLook.groupHue(nil, "train|Térd") == .neutral)
        #expect(PTudasLook.groupHue(p.group("train|Térd")) == .load)
        #expect(PTudasLook.groupHue(p.group("person|p")) == .neutral)
        #expect(PTudasLook.groupHue(nil) == .neutral)
    }

    /// Atlas 3.3: the ended shelf is neutral, and its card is spoken as one label, the caption first.
    @Test func endedShelfIsNeutralAndSpokenWhole() {
        var gone = Self.f("e", "train"); gone.ended = true; gone.validTo = "2026-11-28"; gone.endedHow = "expired"
        let p = Self.page([Self.f("1", "train"), gone])
        #expect(PTudasLook.groupHue(p, "ended") == .neutral)
        #expect(PTudasLook.groupHue(p.group("ended")) == .neutral)
        #expect(PTudasLook.spokenEnded(p.endedRefs[0]) == "Korábban, nov. 28-ig · lejárt: Tény e")
    }

    /// The server's drawing becomes a clay icon; the general drawing takes the topic's mark; unknown ones the book.
    @Test func groupSymbols() {
        #expect(PTudasLook.symbol(art: "ikon-sleep") == "moon.zzz.fill")
        #expect(PTudasLook.symbol(art: "ikon-hike") == PTudasLook.symbol(art: "ikon-steps"))
        #expect(PTudasLook.symbol(art: "valami-uj") == "book.pages.fill")

        let p = Self.page([Self.f("1", "fuel"), Self.f("2", "fuel")],
                          groups: [.init(topic: "fuel", name: "Kávé", art: "ikon-caffeine", factIds: ["1"])])
        let groups = p.topics[0].groups
        #expect(PTudasLook.groupSymbol(groups[0]) == "cup.and.saucer.fill")
        #expect(groups[1].art == "ikon-facts")
        #expect(PTudasLook.groupSymbol(groups[1]) == PTudasLook.topicSymbol("fuel"))
    }

    /// The old hero's spoken count, people only when there are some.
    @Test func countLabel() {
        let alone = Self.page([Self.f("1", "health"), Self.f("2", "life")])
        #expect(PTudasLook.countLabel(alone) == "2 dolog 2 témában")
        let withPeople = Self.page([Self.f("1", "health")],
                                   people: [PersonSummary(id: "p", name: "Anna"), PersonSummary(id: "q", name: "Bence")])
        #expect(PTudasLook.countLabel(withPeople) == "1 dolog 1 témában, 2 ember")
    }

    /// The shelves' feet: fresh shows the day, most-used the place it helped most and the count.
    @Test func shelfFeet() {
        let p = Self.page([Self.f("1", "health", age: 3)],
                          usage: [FactUsage(factId: "1", total: 12, places: ["morning": 9, "chat": 3])])
        let ref = try! #require(p.fresh.first)
        #expect(PTudasLook.freshFoot(ref) == TudasShelves.shortDate(ref.fact.createdAt))
        #expect(PTudasLook.usedFoot(ref) == "leginkább: \(TudasShelves.placeLabel("morning"))")
        #expect(PTudasLook.usedCount(ref) == "12×")
        #expect(PTudasLook.spokenUse(ref) == "12-szer használtam")
        #expect(PTudasLook.spoken(["Reggel edzel.", nil, "", "dec. 20."]) == "Reggel edzel. dec. 20")

        let unused = Self.page([Self.f("2", "health", age: 3)])
        let quietRef = try! #require(unused.fresh.first)
        #expect(PTudasLook.usedFoot(quietRef) == "")
        #expect(PTudasLook.usedCount(quietRef) == "0×")
    }

    /// The review's closing sentence, word for word the old one.
    @Test func reviewSummary() {
        #expect(PTudasLook.reviewSummary(confirmed: 0, fixed: 0, forgotten: 0) == "Most nem változott semmi.")
        #expect(PTudasLook.reviewSummary(confirmed: 2, fixed: 0, forgotten: 0) == "2 dolgot megerősítettél.")
        #expect(PTudasLook.reviewSummary(confirmed: 1, fixed: 0, forgotten: 3) == "1 dolgot megerősítettél és 3 dolgot elfelejtettem.")
        #expect(PTudasLook.reviewSummary(confirmed: 1, fixed: 2, forgotten: 3)
                == "1 dolgot megerősítettél, 2 dolgot kijavítottál és 3 dolgot elfelejtettem.")
    }

    /// The fact page's certainty line and use title, the old ones.
    @Test func factPageLines() {
        let p = Self.page([Self.f("1", "health"), Self.f("2", "health", reinforced: 2, confirmed: true)])
        let facts = p.topics[0].groups[0].facts
        let once = try! #require(facts.first { $0.id == "1" })
        let twice = try! #require(facts.first { $0.id == "2" })
        #expect(PTudasLook.confirmations(once) == "Még egyszer sem erősítetted meg")
        #expect(PTudasLook.confirmations(twice) == "2× megerősítve · te is")
        #expect(PTudasLook.useTitle(0) == "Az elmúlt hónapban nem használtam")
        #expect(PTudasLook.useTitle(7) == "Az elmúlt hónapban 7-szer használtam")
        #expect(PTudasLook.useTitle(3) == "Az elmúlt hónapban 3-szor használtam")
        #expect(PTudasLook.useTitle(5) == "Az elmúlt hónapban 5-ször használtam")
        #expect([1, 2, 4, 9, 10, 40, 50, 1000].map(PTudasLook.timesEnding) == Array(repeating: "szer", count: 8))
        #expect([6, 8, 20, 30, 60, 80, 100, 300].map(PTudasLook.timesEnding) == Array(repeating: "szor", count: 8))
        #expect([15, 25].map(PTudasLook.timesEnding) == ["ször", "ször"])
        #expect(PTudasLook.capitalized("egyszer hallottam") == "Egyszer hallottam")
    }
}
