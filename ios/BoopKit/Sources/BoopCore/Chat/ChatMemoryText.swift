import Foundation

/// mezo-r36n9.379: memory text as the person should read it. A past conversation is stored as one block
/// („Felhasználó: … Mezo: …”) and the memory search hands Boop raw lines („kind|day|text [source=…;id=…]”);
/// both reach the screen through here, split into who said what and stripped of the machine's marks.
public enum ChatMemoryText {

    public enum Speaker: Equatable, Sendable {
        case me, boop
        public var label: String { self == .me ? "Te" : "Atlas" }
    }

    public struct Turn: Equatable, Sendable {
        public let speaker: Speaker?
        public let text: String
        public init(speaker: Speaker?, text: String) { self.speaker = speaker; self.text = text }
    }

    /// One memory the search found.
    public struct Hit: Equatable, Sendable {
        public let kind: String
        public let day: String
        public let text: String
        public init(kind: String, day: String, text: String) { self.kind = kind; self.day = day; self.text = text }
    }

    private static let speakerPrefixes: [(String, Speaker)] = [
        ("Felhasználó:", .me), ("User:", .me), ("Te:", .me),
        ("Mezo:", .boop), ("Boop:", .boop), ("Assistant:", .boop), ("Asszisztens:", .boop),
    ]

    /// The turns of a past conversation; text without speaker marks is one unlabelled turn.
    public static func turns(_ gist: String) -> [Turn] {
        var out: [(Speaker?, [String])] = []
        for line in gist.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let (prefix, speaker) = speakerPrefixes.first(where: { trimmed.hasPrefix($0.0) }) {
                out.append((speaker, [String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)]))
            } else if out.isEmpty {
                out.append((nil, [line]))
            } else {
                out[out.count - 1].1.append(line)
            }
        }
        return out.compactMap { speaker, lines in
            let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : Turn(speaker: speaker, text: text)
        }
    }

    /// The memory search's result as memories, or nil when the text is not a memory search.
    public static func searchHits(_ outcome: String) -> [Hit]? {
        var hits: [(kind: String, day: String, lines: [String])] = []
        for line in outcome.components(separatedBy: "\n") {
            if let head = hitHead(line) {
                hits.append((head.kind, head.day, [head.text]))
            } else if !hits.isEmpty {
                hits[hits.count - 1].lines.append(line)
            }
        }
        guard !hits.isEmpty else { return nil }
        return hits.map { h in
            Hit(kind: h.kind, day: h.day,
                text: readable(kind: h.kind, h.lines.joined(separator: "\n")))
        }
    }

    /// Drops the trailing `[source=…]` tag and turns a link („A --SUPPORTS--> B”) into „A → B”.
    public static func readable(kind: String, _ text: String) -> String {
        var t = text
        if let tag = t.range(of: #"\s*\[source=[^\]]*\]?\s*$"#, options: .regularExpression) { t.removeSubrange(tag) }
        if let link = t.range(of: #"\s*--[A-Z_]+-->\s*"#, options: .regularExpression) { t.replaceSubrange(link, with: " → ") }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The Hungarian name of a memory kind; a server-written label when it is already words, else „Emlék”.
    public static func label(_ kind: String, _ label: String) -> String {
        switch kind {
        case "daily_summary": return "Napi összefoglaló"
        case "weekly_summary": return "Heti összefoglaló"
        case "monthly_summary": return "Havi összefoglaló"
        case "journal_entry": return "Naplóbejegyzés"
        case "checkin_note": return "Napi bejegyzés"
        case "gratitude": return "Hála"
        case "reflection": return "Visszatekintés"
        case "activity_note": return "Mozgásjegyzet"
        case "character_reply": return "Karakter-elemzés"
        case "knowledge_edge": return "Összefüggés"
        case "conversation_summary", "chat_turn": return "Korábbi beszélgetés"
        case "insight": return "Felismerés"
        default:
            let words = label.trimmingCharacters(in: .whitespaces)
            guard !words.isEmpty, words != kind, !words.contains("_") else { return "Emlék" }
            return words.prefix(1).uppercased() + words.dropFirst()
        }
    }

    /// `- chat_turn|2026-12-09|Felhasználó: …` → its kind, day and first text line.
    private static func hitHead(_ line: String) -> (kind: String, day: String, text: String)? {
        guard line.hasPrefix("- ") else { return nil }
        let parts = line.dropFirst(2).split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let kind = String(parts[0]), day = String(parts[1])
        guard !kind.isEmpty, kind.allSatisfy({ $0.isLowercase || $0 == "_" }),
              day.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else { return nil }
        return (kind, day, String(parts[2]))
    }
}
