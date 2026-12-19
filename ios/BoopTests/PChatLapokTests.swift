import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 3b · Beszélgetés · válaszok lapjai (`mezo-r36n9.421.20`): the pure rules behind the Porcelán „miért /
/// források" sheet, held to the old sheet's decisions (`ChatDetailSheet`) one to one.
@MainActor struct PChatLapokTests {
    private func memory(_ id: String, used: Bool? = nil, hidden: Bool = false) -> ChatMemory {
        ChatMemory(id: id, kind: "chat_turn", label: "beszélgetés", gist: "Felhasználó: szia\nMezo: szia", occurredOn: "2026-12-01",
                   match: 70, runId: "r", resultId: id, hidden: hidden, used: used)
    }

    /// What one look-up shows, in the old card's order: failed, memory search, long, one finding, sections.
    @Test func eachLookUpKeepsItsShape() {
        let failed = ChatSource(title: "Alvás", why: "", got: "Tegnap 5 ó", domain: "sleep", failed: true)
        #expect(PChatDetailLook.shape(failed) == .failed)

        let one = ChatSource(title: "Alvás", why: "", got: "Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p", domain: "sleep", failed: false)
        #expect(PChatDetailLook.shape(one) == .single("Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p"))

        let week = (1...10).map { "Sor \($0)" }.joined(separator: "\n")
        guard case .long(_, let first, let lines) = PChatDetailLook.shape(ChatSource(title: "Terv", why: "", got: week, domain: "training", failed: false))
        else { Issue.record("a long look-up opens its own page"); return }
        #expect(first.count == 3)
        #expect(lines == ChatDetailGroups.lineCount(ChatText.sections(week)))

        let hits = "[Hosszú távú memória]\n- journal_entry|2026-11-20|Workshop után mindig lemerülök. [source=journal;id=a4;memory_item=b4]"
        guard case .memoryHits(let found) = PChatDetailLook.shape(ChatSource(title: "Emlékeim", why: "", got: hits, domain: "memory", failed: false))
        else { Issue.record("the memory search folds by family"); return }
        #expect(found.count == 1)
    }

    /// Attributed: what the answer built on is the timeline, the rest folds under „Ezeket is megkaptam · n".
    @Test func memoriesSplitAsBefore() {
        var m = ChatMessage(id: "a", mine: false, text: "x", memories: [memory("1", used: true), memory("2", used: false),
                                                                         memory("3", used: true, hidden: true)], attribution: "done")
        var split = PChatDetailLook.memories(m)
        #expect(split.timeline.map(\.id) == ["1"])
        #expect(split.rest.map(\.id) == ["2", "3"])
        #expect(split.restTitle == "Ezeket is megkaptam · 2")

        m = ChatMessage(id: "a", mine: false, text: "x", memories: [memory("2", used: false)], attribution: "done")
        #expect(PChatDetailLook.memories(m).restTitle == "Ezeket kaptam meg")

        // legacy, five or fewer: one timeline, no folding
        m = ChatMessage(id: "a", mine: false, text: "x", memories: (1...5).map { memory("\($0)") })
        split = PChatDetailLook.memories(m)
        #expect(split.timeline.count == 5 && split.rest.isEmpty && split.restTitle == nil)

        // legacy, more: folded, no title; checked but not attributed: folded under the count
        m = ChatMessage(id: "a", mine: false, text: "x", memories: (1...6).map { memory("\($0)") })
        #expect(PChatDetailLook.memories(m).restTitle == nil)
        m = ChatMessage(id: "a", mine: false, text: "x", memories: (1...6).map { memory("\($0)") }, attribution: "failed")
        #expect(PChatDetailLook.memories(m).restTitle == "Ezeket kaptam meg · 6")
    }

    /// The head's words are the old sheet's; the count moves into what VoiceOver reads with the intro.
    @Test func headWordsStay() {
        let m = ChatMessage(id: "a", mine: false, text: "x", memories: [memory("1", used: true)], facts: ["a", "b"],
                            council: [ChatCouncilLine(expert: "Edző", verdict: "v")], attribution: "done")
        #expect(PChatDetailLook.title(.sources) == "Utánanézett")
        #expect(PChatDetailLook.title(.council) == "Szakértők")
        #expect(PChatDetailLook.count(.memories, m) == "1 emlékre építettem")
        #expect(PChatDetailLook.count(.facts, m) == "2 tény")
        #expect(PChatDetailLook.intro(.memories, m) == "Ezekre az emlékekre építettem a választ.")
        #expect(PChatDetailLook.intro(.facts, m) == "Ezeket vettem figyelembe a válasznál.")
        // the experts keep their own faces: no character on that sheet
        #expect(PChatDetailLook.scene(.council) == nil)
        #expect(PChatDetailLook.scene(.sources) != nil)
    }

    /// Only the five area hues (no red for health, no sixth hue); the same expert keeps the same hue.
    @Test func huesAreTheAreas() {
        let areas: [PCHue] = [.sky, .lavender, .recovery, .food, .load, .neutral]
        for d in ["sleep", "food", "training", "calendar", "body", "plan", "memory", "other"] {
            #expect(areas.contains { $0.strong == PChatDetailLook.domainHue(d).strong })
            #expect(!PChatDetailLook.domainSymbol(d).isEmpty)
        }
        #expect(PChatDetailLook.topicHue("health").strong == PCHue.lavender.strong)
        #expect(PChatDetailLook.topicHue("fuel").strong == PCHue.food.strong)
        #expect(PChatDetailLook.domainHue("training").strong == PCHue.load.strong)
        #expect(PChatDetailLook.expertHue("Edző").strong == PChatDetailLook.expertHue("Edző").strong)
    }

    /// A week's days swipe (three or more short titled parts); a recipe stacks.
    @Test func weekSwipesRecipeStacks() {
        let days = ["Hétfő", "Kedd", "Szerda"].map { ChatTextSection(title: $0, items: ["a", "b"]) }
        #expect(PChatDetailLook.swipes(days))
        let recipe = [ChatTextSection(title: "Hozzávalók", items: ["a"]), ChatTextSection(title: "Elkészítés", items: ["b"])]
        #expect(!PChatDetailLook.swipes(recipe))
    }

    /// The memory read as a dialogue says Atlas in the new look (never Boop or Mezo).
    @Test func dialogueSaysAtlas() {
        #expect(PChatMemoryGist.name(.boop) == "Atlas")
        #expect(PChatMemoryGist.name(.me) == "Te")
    }

    /// Row 3a's leftover: the food-settings card that weakens a setting has its own mark.
    @Test func weakeningCardHasItsOwnMark() {
        let rows: ChatActionValue = .list([.object(["label": .string("Laktóz"), "from": .string("kerülöm"), "to": .string("kevés mehet")])])
        let weakens = ChatAction(id: "w", type: "food_settings", status: "pending", payload: ["rows": rows, "weakens": .bool(true)],
                                 reason: nil, expiresAt: Date().addingTimeInterval(3600), undoUntil: nil)
        let plain = ChatAction(id: "p", type: "food_settings", status: "pending", payload: ["rows": rows], reason: nil,
                               expiresAt: Date().addingTimeInterval(3600), undoUntil: nil)
        guard let w = ChatActionText(weakens, now: Date()), let p = ChatActionText(plain, now: Date())
        else { Issue.record("the food-settings card reads its rows"); return }
        #expect(PChatLook.symbol(w) != PChatLook.symbol(p))
    }

    /// Both looks scale the recipe with one shared step: one serving stays what it was, 1…12, nothing below or above.
    @Test func servingsScaleTheAmountsInBothLooks() {
        let payload: ChatActionPayload = ["servings": .number(2), "items": .list([
            .object(["name": .string("Csirkemell"), "amount": .number(350)]), .object(["name": .string("Só")])])]
        guard let up = ChatPlanPage.scaled(payload, servings: 2, by: 1) else { Issue.record("three servings scale"); return }
        #expect(up["servings"] == .number(3))
        #expect(up["items"]?.list?.first?.object?["amount"] == .number(525))
        #expect(up["items"]?.list?.last?.object?["amount"] == nil)
        #expect(ChatPlanPage.scaled(payload, servings: 1, by: -1) == nil)
        #expect(ChatPlanPage.scaled(payload, servings: 12, by: 1) == nil)
    }
}
