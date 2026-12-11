import Foundation

/// Pure edits of a chain's order (spec §4.6): moving a habit re-anchors the habits that hung on their in-chain
/// predecessor, so the „Miután …" sentences stay true. Free-text and foreign anchors are his and stay.
public enum ChainEdit {
    /// The new order (def ids) and the anchor changes (def id → new anchor habit key; nil = clear it).
    public static func move(_ habits: [SzHabitView], from: Int, to: Int)
        -> (order: [String], anchorUpdates: [String: String?]) {
        guard habits.indices.contains(from), habits.indices.contains(to), from != to else {
            return (habits.map(\.defId), [:])
        }
        var moved = habits
        let h = moved.remove(at: from)
        moved.insert(h, at: to)

        var updates: [String: String?] = [:]
        for (i, habit) in moved.enumerated() {
            guard let oldIndex = habits.firstIndex(where: { $0.key == habit.key }) else { continue }
            let hungOnPredecessor = oldIndex > 0 && habit.anchorKey == habits[oldIndex - 1].key
            // the old head hung on the start of the day; behind another habit it hangs on that one
            let wasHead = oldIndex == 0 && habit.anchorKey == nil
            guard hungOnPredecessor || wasHead else { continue }
            let newAnchor: String? = i > 0 ? moved[i - 1].key : nil
            if newAnchor != habit.anchorKey { updates[habit.defId] = newAnchor }
        }
        return (moved.map(\.defId), updates)
    }
}
