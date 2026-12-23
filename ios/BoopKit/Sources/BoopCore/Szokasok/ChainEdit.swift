import Foundation

/// One habit's new „Miután …" link, as the server takes it: „" clears a field, nil leaves it alone.
public struct SzLink: Equatable, Sendable {
    public var defId: String
    public var anchorHabitKey: String
    public var anchorCopy: String?
}

/// What moving, resting or waking a habit does to its chain: the new order, and the links that follow it. A habit that
/// followed the one before it follows its new predecessor; his own words and links to other chains stay.
public enum ChainEdit {
    /// The first habit's anchor in words: the server takes no recipe without an anchor.
    static let headWords = "a lánc eleje"

    /// The server wants every living habit in the new order, so a resting one goes along and keeps its own place; the
    /// links follow the running habits only.
    public static func move(_ chain: SzChainView, from: Int, to: Int) -> (order: [String], links: [SzLink]) {
        let habits = chain.habits
        var moved = habits
        if habits.indices.contains(from), habits.indices.contains(to), from != to {
            moved.insert(moved.remove(at: from), at: to)
        }
        let resting = Set(chain.resting.map(\.defId))
        var running = moved.makeIterator()
        let places = (habits + chain.resting).sorted { $0.position < $1.position }
        return (places.compactMap { resting.contains($0.defId) ? $0.defId : running.next()?.defId }, links(from: habits, to: moved))
    }

    /// When `habit` rests, the server cuts the links to it; the next one hangs on the one before instead.
    public static func linksResting(_ habit: SzHabitView, in chain: SzChainView) -> [SzLink] {
        links(from: chain.habits, to: chain.habits.filter { $0.key != habit.key })
    }

    /// When `habit` comes back to its place, the next one hangs on it again.
    public static func linksWaking(_ habit: SzHabitView, in chain: SzChainView) -> [SzLink] {
        links(from: chain.habits, to: (chain.habits + [habit]).sorted { $0.position < $1.position })
    }

    private static func links(from old: [SzHabitView], to new: [SzHabitView]) -> [SzLink] {
        new.enumerated().compactMap { i, habit in
            guard habit.framework == "FOGG", let was = old.firstIndex(where: { $0.key == habit.key }) else { return nil }
            let ownWords = !["", headWords].contains(habit.anchorCopy ?? "")
            let hungOnPredecessor = was > 0 && habit.anchorKey == old[was - 1].key
            // the old head hung on the start of the day; behind another habit it hangs on that one
            let wasHead = was == 0 && habit.anchorKey == nil && !ownWords
            let anchor = i > 0 ? new[i - 1].key : nil
            guard hungOnPredecessor || wasHead, anchor != habit.anchorKey else { return nil }
            return SzLink(defId: habit.defId, anchorHabitKey: anchor ?? "",
                          anchorCopy: ownWords ? nil : anchor == nil ? headWords : "")
        }
    }
}
