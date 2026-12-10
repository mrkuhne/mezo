import Foundation

/// One collapsible group of an answer-icon detail sheet (mezo-r36n9.360): a title and the lines under it.
public struct ChatDetailGroup: Equatable, Identifiable, Sendable {
    /// The topic key for facts (`health`, …, `other`), the expert's name for the experts' views.
    public let id: String
    public let title: String
    public let items: [String]
}

/// The detail sheets were one endless scroll — 20, at times 36 facts in a row. These pure builders split them into
/// groups the sheet shows collapsed, each with its count.
public enum ChatDetailGroups {
    /// The facts by topic, in a fixed order; facts with an unknown or missing topic (older saved answers) go last.
    public static func facts(_ m: ChatMessage) -> [ChatDetailGroup] {
        let topics = m.factTopics ?? []
        var buckets: [String: [String]] = [:]
        for (i, fact) in m.facts.enumerated() {
            let raw = i < topics.count ? topics[i] : ""
            let key = order.contains(raw) ? raw : "other"
            buckets[key, default: []].append(fact)
        }
        return (order + ["other"]).compactMap { key in
            guard let items = buckets[key], !items.isEmpty else { return nil }
            return ChatDetailGroup(id: key, title: title(key), items: items)
        }
    }

    /// The experts' views by expert, in the order the experts first appear.
    public static func council(_ m: ChatMessage) -> [ChatDetailGroup] {
        var names: [String] = []
        var byName: [String: [String]] = [:]
        for line in m.council {
            if byName[line.expert] == nil { names.append(line.expert) }
            byName[line.expert, default: []].append(line.verdict)
        }
        return names.map { ChatDetailGroup(id: $0, title: $0, items: byName[$0] ?? []) }
    }

    static let order = ["health", "train", "fuel", "life"]

    static func title(_ key: String) -> String {
        switch key {
        case "health": "Egészség"; case "train": "Edzés"; case "fuel": "Táplálkozás"; case "life": "Élet"
        default: "Egyéb"
        }
    }
}

// MARK: - Long content (mezo-r36n9.360, owner: „mi van ha utánanéz egy teljes edzéstervnek?”)

extension ChatDetailGroups {
    /// Up to this many lines a group opens whole; longer ones show `previewLines` and a „Mind a N sor” page.
    public static let longFrom = 8
    public static let previewLines = 5

    public static func lineCount(_ sections: [ChatTextSection]) -> Int {
        sections.reduce(0) { $0 + max(1, $1.items.count) }
    }

    public static func isLong(_ sections: [ChatTextSection]) -> Bool { lineCount(sections) >= longFrom }

    /// The first `previewLines` lines, each kept under its own section title; the whole thing when it is short.
    public static func preview(_ sections: [ChatTextSection]) -> [ChatTextSection] {
        guard isLong(sections) else { return sections }
        var left = previewLines
        var out: [ChatTextSection] = []
        for s in sections where left > 0 {
            let items = Array(s.items.prefix(left))
            if items.isEmpty { continue }
            out.append(ChatTextSection(title: s.title, items: items))
            left -= items.count
        }
        return out
    }
}
