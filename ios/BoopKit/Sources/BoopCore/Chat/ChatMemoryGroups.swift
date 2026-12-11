import Foundation

/// mezo-r36n9.383 — owner 2026-12-11: the Emlékek and Utánanézett pages scrolled without end (some 45 memories,
/// whole past conversations in each). What the answer built on stays on top; everything else folds into one row per
/// family — „Korábbi beszélgetések · 12”, „Napok · 8” … — opened on a tap.
public enum ChatMemoryGroups {
    public struct Group<Item>: Identifiable {
        public let id: String
        public let title: String
        public let items: [Item]
    }

    /// Family order on the page; an unknown kind goes to „Egyéb”, last.
    static let families: [(id: String, title: String, kinds: Set<String>)] = [
        ("talks", "Korábbi beszélgetések", ["chat_turn", "conversation_summary"]),
        ("days", "Napok", ["daily_summary", "checkin_note", "activity_note"]),
        ("writing", "Saját írásaid", ["journal_entry", "gratitude", "reflection"]),
        ("periods", "Hetek, hónapok", ["weekly_summary", "monthly_summary", "period_summary"]),
        ("insights", "Felismerések, összefüggések", ["insight", "knowledge_edge", "character_reply"]),
    ]

    /// Groups in the fixed family order, each keeping the items' own order; empty families are left out.
    public static func group<Item>(_ items: [Item], kind: (Item) -> String) -> [Group<Item>] {
        var buckets: [String: [Item]] = [:]
        for item in items {
            let k = kind(item)
            let family = families.first { $0.kinds.contains(k) }?.id ?? "other"
            buckets[family, default: []].append(item)
        }
        var out = families.compactMap { f in buckets[f.id].map { Group(id: f.id, title: f.title, items: $0) } }
        if let other = buckets["other"] { out.append(Group(id: "other", title: "Egyéb", items: other)) }
        return out
    }

    /// A memory's first words for a folded row: a past talk starts with what he asked, no speaker labels.
    public static func preview(kind: String, _ gist: String, limit: Int = 140) -> String {
        let turns = ChatMemoryText.turns(ChatMemoryText.readable(kind: kind, gist))
        let first = turns.first(where: { $0.speaker == .me })?.text ?? turns.first?.text ?? gist
        let plain = first.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.count > limit ? String(plain.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…" : plain
    }
}
