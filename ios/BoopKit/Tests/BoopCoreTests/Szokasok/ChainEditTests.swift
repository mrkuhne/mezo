import Foundation
import Testing
@testable import BoopCore

private func hv(_ key: String, _ pos: Int, anchor: String? = nil, copy: String? = nil) -> SzHabitView {
    SzHabitView(key: key, defId: "d-\(key)", title: key, position: pos, derived: false, metric: "manual",
                status: .pending, hint: nil, anchorKey: anchor, anchorCopy: copy, celebration: nil,
                strengthPct: nil, timing: .now)
}

private func cleared(_ u: [String: String?], _ k: String) -> Bool {
    guard let v = u[k] else { return false }
    return v == nil
}

@Suite struct ChainEditTests {
    // a → b → c, each anchored to its predecessor
    let chain = [hv("a", 1), hv("b", 2, anchor: "a"), hv("c", 3, anchor: "b")]

    @Test func moveReanchorsPredecessorChain() {
        // move c to the front: c, a, b
        let r = ChainEdit.move(chain, from: 2, to: 0)
        #expect(r.order == ["d-c", "d-a", "d-b"])
        #expect(cleared(r.anchorUpdates, "d-c"))      // first now: anchor cleared
        #expect(r.anchorUpdates["d-a"] == String?("c"))      // a follows c now
        #expect(!r.anchorUpdates.keys.contains("d-b"))             // b still follows a
    }

    @Test func moveKeepsForeignAnchor() {
        let own = [hv("a", 1), hv("b", 2, copy: "miután leparkoltam"), hv("c", 3, anchor: "x-other-chain")]
        let r = ChainEdit.move(own, from: 0, to: 2)
        #expect(r.order == ["d-b", "d-c", "d-a"])
        #expect(r.anchorUpdates.count == 1 && r.anchorUpdates["d-a"] == String?("c"))   // only the old head re-hangs
    }

    @Test func moveFirstClearsAnchor() {
        let r = ChainEdit.move(chain, from: 1, to: 0)   // b, a, c
        #expect(r.order == ["d-b", "d-a", "d-c"])
        #expect(cleared(r.anchorUpdates, "d-b"))
        #expect(r.anchorUpdates["d-a"] == String?("b"))
        #expect(r.anchorUpdates["d-c"] == String?("a"))
    }
}
