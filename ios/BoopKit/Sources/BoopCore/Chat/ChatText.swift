import Foundation

/// One block of a Boop answer as the chat draws it (mezo-r36n9.318): the model writes Markdown, the screen shows
/// headings, lists and **bold** instead of the raw marks.
public enum ChatTextBlock: Equatable, Sendable {
    case heading(String)
    case paragraph(String)
    case bullet(String)
    case numbered(Int, String)
}

/// A tool result reshaped for the detail sheet: a titled group of short items (a day's exercises, say).
public struct ChatTextSection: Equatable, Sendable {
    public var title: String?
    public var items: [String]
    public init(title: String?, items: [String]) { self.title = title; self.items = items }
}

public enum ChatText {

    /// Splits Markdown into blocks. Consecutive plain lines join into one paragraph; a blank line ends it.
    public static func blocks(_ text: String) -> [ChatTextBlock] {
        var out: [ChatTextBlock] = []
        var para: [String] = []
        func flush() {
            if !para.isEmpty { out.append(.paragraph(para.joined(separator: "\n"))); para = [] }
        }
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { flush(); continue }
            if let h = heading(line) { flush(); out.append(.heading(h)); continue }
            if let b = bullet(line) { flush(); out.append(.bullet(b)); continue }
            if let (n, t) = numbered(line) { flush(); out.append(.numbered(n, t)); continue }
            if line.allSatisfy({ $0 == "-" || $0 == "*" || $0 == "_" }), line.count >= 3 { flush(); continue }
            para.append(line)
        }
        flush()
        return out
    }

    /// Inline Markdown (bold, italic, code, links) as styled text; the raw string when it does not parse.
    public static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }

    /// The plain text with the Markdown marks dropped (VoiceOver, previews).
    public static func plain(_ text: String) -> String {
        blocks(text).map { block -> String in
            switch block {
            case .heading(let s), .paragraph(let s), .bullet(let s): String(inline(s).characters)
            case .numbered(let n, let s): "\(n). " + String(inline(s).characters)
            }
        }.joined(separator: "\n")
    }

    /// A tool's one-line summary („gym (Sze): Overhead Press 2×6-10, Incline DB Curl 2×10-15; sport: …”) as groups:
    /// a line ending in „:” titles what follows, „címke: a, b, c” becomes a titled list, anything else an item.
    public static func sections(_ text: String) -> [ChatTextSection] {
        var out: [ChatTextSection] = []
        var headerOpen = false   // the last section came from a „…:” line and gathers the plain items after it
        for line in text.components(separatedBy: "\n") {
            for segment in split(line, on: ";") {
                let seg = segment.trimmingCharacters(in: .whitespaces)
                if seg.isEmpty { continue }
                if seg.hasSuffix(":") {
                    out.append(ChatTextSection(title: String(seg.dropLast()).trimmingCharacters(in: .whitespaces), items: []))
                    headerOpen = true
                    continue
                }
                if let colon = topLevelColon(seg) {
                    let label = String(seg[..<colon]).trimmingCharacters(in: .whitespaces)
                    let rest = String(seg[seg.index(after: colon)...])
                    let items = split(rest, on: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    if !label.isEmpty, label.count <= 40, !items.isEmpty {
                        out.append(ChatTextSection(title: label, items: items))
                        headerOpen = false
                        continue
                    }
                }
                if headerOpen || out.last?.title == nil, !out.isEmpty {
                    out[out.count - 1].items.append(seg)
                } else {
                    out.append(ChatTextSection(title: nil, items: [seg]))
                }
            }
        }
        return out.filter { !$0.items.isEmpty || out.count == 1 }
    }

    // MARK: - Helpers

    private static func heading(_ line: String) -> String? {
        guard line.hasPrefix("#") else {
            // a whole line in bold reads as a heading too
            if line.hasPrefix("**"), line.hasSuffix("**"), line.count > 4,
               !line.dropFirst(2).dropLast(2).contains("**") {
                return String(line.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
            }
            return nil
        }
        let text = line.drop { $0 == "#" }
        guard text.first == " " else { return nil }
        return text.trimmingCharacters(in: .whitespaces)
    }

    private static func bullet(_ line: String) -> String? {
        for mark in ["- ", "* ", "• ", "– "] where line.hasPrefix(mark) {
            return String(line.dropFirst(mark.count)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    private static func numbered(_ line: String) -> (Int, String)? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty, digits.count <= 3, let n = Int(digits) else { return nil }
        let rest = line.dropFirst(digits.count)
        guard rest.hasPrefix(". ") || rest.hasPrefix(") ") else { return nil }
        return (n, String(rest.dropFirst(2)).trimmingCharacters(in: .whitespaces))
    }

    /// Splits on `separator` outside parentheses („(ma, 2026-12-09)” stays whole).
    private static func split(_ s: String, on separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        for ch in s {
            if ch == "(" { depth += 1 } else if ch == ")" { depth = max(0, depth - 1) }
            if ch == separator, depth == 0 { parts.append(current); current = "" } else { current.append(ch) }
        }
        parts.append(current)
        return parts
    }

    private static func topLevelColon(_ s: String) -> String.Index? {
        var depth = 0
        for i in s.indices {
            let ch = s[i]
            if ch == "(" { depth += 1 } else if ch == ")" { depth = max(0, depth - 1) }
            if ch == ":", depth == 0 {
                // a time („18:00”) is not a label separator
                let next = s.index(after: i)
                if next < s.endIndex, s[next].isNumber { continue }
                return i
            }
        }
        return nil
    }
}
