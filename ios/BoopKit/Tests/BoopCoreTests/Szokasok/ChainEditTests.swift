import Foundation
import Testing
@testable import BoopCore

private func hv(_ key: String, _ pos: Int, anchor: String? = nil, copy: String? = nil, framework: String? = "FOGG") -> SzHabitView {
    SzHabitView(key: key, defId: "d-\(key)", title: key, position: pos, derived: false, metric: "manual",
                status: .pending, hint: nil, anchorKey: anchor, anchorCopy: copy, celebration: nil,
                strengthPct: nil, timing: .now, framework: framework)
}
private func chain(_ habits: [SzHabitView], resting: [SzHabitView] = []) -> SzChainView {
    SzChainView(key: "reggeli", chainId: "c1", daypart: "MORNING", title: "Reggeli", hue: .morning, isActive: true,
                habits: habits, resting: resting, streak: nil)
}
private func link(_ key: String, to anchor: String, copy: String? = "") -> SzLink {
    SzLink(defId: "d-\(key)", anchorHabitKey: anchor, anchorCopy: copy)
}

@Suite struct ChainEditTests {
    // a → b → c, each anchored to its predecessor
    let abc = [hv("a", 1), hv("b", 2, anchor: "a"), hv("c", 3, anchor: "b")]

    @Test func moveReanchorsPredecessorChain() {
        // move c to the front: c, a, b. b still follows a; the first one says so in words (the server wants an anchor)
        let r = ChainEdit.move(chain(abc), from: 2, to: 0)
        #expect(r.order == ["d-c", "d-a", "d-b"])
        #expect(r.links == [link("c", to: "", copy: "a lánc eleje"), link("a", to: "c")])
    }

    @Test func moveKeepsForeignAnchor() {
        let own = [hv("a", 1), hv("b", 2, copy: "miután leparkoltam"), hv("c", 3, anchor: "x-other-chain")]
        let r = ChainEdit.move(chain(own), from: 0, to: 2)
        #expect(r.order == ["d-b", "d-c", "d-a"])
        #expect(r.links == [link("a", to: "c")])            // only the old head re-hangs
    }

    @Test func moveFirstReanchorsAll() {
        let r = ChainEdit.move(chain(abc), from: 1, to: 0)   // b, a, c
        #expect(r.order == ["d-b", "d-a", "d-c"])
        #expect(r.links == [link("b", to: "", copy: "a lánc eleje"), link("a", to: "b"), link("c", to: "a")])
    }

    @Test func theHeadWordsGoWhenItIsNoLongerFirst_butHisOwnStay() {
        let words = ChainEdit.move(chain([hv("a", 1, copy: "a lánc eleje"), hv("b", 2, anchor: "a")]), from: 0, to: 1)
        #expect(words.links == [link("b", to: "", copy: "a lánc eleje"), link("a", to: "b")])
        let own = ChainEdit.move(chain([hv("a", 1, copy: "miután felkeltem"), hv("b", 2, copy: "kávé után")]), from: 0, to: 1)
        #expect(own.links.isEmpty)
    }

    /// The server refuses a link on a habit without a framework (every built-in one): only the order goes out.
    @Test func aBuiltInHabitGetsNoLink() {
        let r = ChainEdit.move(chain([hv("a", 1, framework: nil), hv("b", 2, framework: nil)]), from: 1, to: 0)
        #expect(r.order == ["d-b", "d-a"] && r.links.isEmpty)
    }

    // MARK: Resting

    /// The server refuses an order that leaves a living habit out, so a resting one goes along, in its own place.
    @Test func aRestingHabitKeepsItsPlaceInTheNewOrder() {
        let r = ChainEdit.move(chain([hv("a", 1), hv("c", 3), hv("d", 4)], resting: [hv("b", 2)]), from: 2, to: 0)
        #expect(r.order == ["d-d", "d-b", "d-a", "d-c"])
    }

    @Test func restingOneHangsTheNextOnTheOneBefore_andWakingPutsItBack() {
        #expect(ChainEdit.linksResting(abc[1], in: chain(abc)) == [link("c", to: "a")])
        let rested = chain([abc[0], hv("c", 3, anchor: "a")], resting: [abc[1]])
        #expect(ChainEdit.linksWaking(abc[1], in: rested) == [link("c", to: "b")])
    }

    @Test func restingTheFirstLeavesTheNextFirst() {
        #expect(ChainEdit.linksResting(abc[0], in: chain(abc)) == [link("b", to: "", copy: "a lánc eleje")])
    }

    @Test func aNewHabitGoesBehindTheRestingOnesToo() {
        var d = HabitDraft(chainKey: "reggeli"); d.act = "Víz"
        #expect(d.createRequest(chain: chain([hv("a", 1)], resting: [hv("b", 2)])).position == 3)
    }
}
