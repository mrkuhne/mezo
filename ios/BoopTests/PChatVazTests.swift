import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 2 · Beszélgetés · váz (`mezo-r36n9.421.15`): the chat frame's door and the pure choices it shares with the
/// old screen.
@MainActor struct PChatVazTests {
    /// Owner 2026-12-19, „Ajtó a válaszokkal”: the Porcelán frame opens together with row 3, never before; a still can
    /// open it, the old look never shows it.
    @Test func doorWaitsForTheAnswers() {
        #expect(PChatDoor.opened == false)
        #expect(!PChatDoor.isOpen(look: true, opened: false, preview: false))
        #expect(PChatDoor.isOpen(look: true, opened: false, preview: true))
        #expect(PChatDoor.isOpen(look: true, opened: true, preview: false))
        #expect(!PChatDoor.isOpen(look: false, opened: true, preview: true))
    }

    private func thread(_ id: String, _ title: String, daily: Bool = false, web: Bool = false) -> ChatThread {
        ChatThread(id: id, title: title, daily: daily, web: web, lastAt: Date())
    }

    /// Both lists group the same way: the days, his separate conversations, the web era, in that order.
    @Test func listGroupsInOrder() {
        let all = [thread("w", "Fogyás üteme", web: true), thread("d", "2026. december 8.", daily: true),
                   thread("t", "Edzésterv tavaszra"), thread("dw", "régi nap", daily: true, web: true)]
        let groups = ChatDrawer.groups(all)
        #expect(groups.map(\.title) == ["Napok", "Külön beszélgetések", "Korábban, a webes appban"])
        #expect(groups[0].threads.map(\.id) == ["d"])
        #expect(groups[1].threads.map(\.id) == ["t"])
        #expect(groups[2].threads.map(\.id) == ["w", "dw"])
    }

    /// The title filter (also the offline search) ignores case and surrounding spaces.
    @Test func titleFilter() {
        let all = [thread("a", "Edzésterv tavaszra"), thread("b", "Hiányzó óraadatok")]
        #expect(ChatDrawer.filtered(all, "  ").map(\.id) == ["a", "b"])
        #expect(ChatDrawer.filtered(all, " edzés ").map(\.id) == ["a"])
        #expect(ChatDrawer.filtered(all, "nincs ilyen").isEmpty)
    }

    /// Every door of the „+" sheet wears a clay icon, and no two the same.
    @Test func attachDoorsHaveTheirOwnClayIcons() {
        let symbols = ["camera.fill", PChatSymbols.gallery, PChatSymbols.file, "fork.knife"]
        let keys = symbols.compactMap { PCIconSet.keys[$0] }
        #expect(keys.count == symbols.count, "doors without a clay icon")
        #expect(Set(keys).count == keys.count)
    }

    /// The new frame says Atlas; the old sheet keeps its words.
    @Test func personalityNames() {
        #expect(ChatPreferences.Personality.default.porcelainTitle == "Atlas saját hangja")
        #expect(ChatPreferences.Personality.default.title == "Boop saját hangja")
        for p in ChatPreferences.Personality.allCases where p != .default { #expect(p.porcelainTitle == p.title) }
    }

    @Test func figureShrinksOnAShortPhone() {
        #expect(PChatEmpty.figureHeight(room: 667) == 100)   // iPhone SE
        #expect(PChatEmpty.figureHeight(room: 852) == 200)   // iPhone 16
    }
}
