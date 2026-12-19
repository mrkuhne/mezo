import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3b · the „miért / források" sheet's rules (`mezo-r36n9.421.20`)
//
// The pure decisions behind the Porcelán detail sheet, kept apart from the views so they are tested: which hue a
// look-up or a topic wears, what one look-up shows, how the memories split, the head's words. The same decisions as
// `ChatDetailSheet` (the old look), one to one; only the colours move to the Porcelán hues.

enum PChatDetailLook {
    /// A look-up's mark wears the hue of the area its data belongs to (`kanon.md` §2.4); a memory search the journal's.
    static func domainHue(_ domain: String) -> PCHue {
        switch domain {
        case "sleep", "body": .lavender
        case "food": .food
        case "training", "plan": .load
        case "calendar": .recovery
        case "memory": .sky
        default: .neutral
        }
    }

    static func domainSymbol(_ domain: String) -> String {
        domain == "body" ? "figure.stand" : ChatAnswerView.symbol(domain)
    }

    /// What Atlas knows about him, by topic: health is the body (Test), training is Edzés, fuel is Étel, life is Ma.
    static func topicHue(_ key: String) -> PCHue {
        switch key {
        case "health": .lavender
        case "train": .load
        case "fuel": .food
        case "life": .recovery
        default: .sky
        }
    }

    static func topicSymbol(_ key: String) -> String { ChatDetailSheet.topicIcon(key) }

    /// An expert's own hue, picked from the name so it stays the same (the old palette's rule).
    static func expertHue(_ name: String) -> PCHue {
        let palette: [PCHue] = [.load, .lavender, .recovery, .food, .sky]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }

    // MARK: The head's words

    static func title(_ d: ChatDetail) -> String {
        switch d { case .sources: "Utánanézett"; case .memories: "Emlékek"; case .facts: "Tudom rólad"; case .council: "Szakértők" }
    }

    /// The old head's count line: spoken with the intro; shown only where the hero draws no total (`showsCount`).
    static func count(_ d: ChatDetail, _ m: ChatMessage) -> String {
        switch d {
        case .sources: "\(m.sources.count) forrás"
        case .memories: m.isAttributed ? "\(m.builtOnMemories.count) emlékre építettem" : "\(m.visibleMemories.count) emlék"
        case .facts: "\(m.facts.count) tény"
        case .council: "\(m.council.count) vélemény"
        }
    }

    /// Sources (the numbered path) and facts (the ring's total) draw their count; memories and experts show it as words.
    static func showsCount(_ d: ChatDetail) -> Bool {
        switch d { case .memories, .council: true; case .sources, .facts: false }
    }

    static func intro(_ d: ChatDetail, _ m: ChatMessage) -> String {
        switch d {
        case .sources: "Ezeknek néztem utána, mielőtt válaszoltam."
        case .memories:
            if m.isLegacy {
                "Ezek jutottak eszembe a kérdésedről. Ami nem ide illik, azt elrejtheted."
            } else if m.isAttributed {
                m.builtOnMemories.isEmpty ? "Most egyik emlékre sem építettem a választ."
                    : "Ezekre az emlékekre építettem a választ."
            } else {
                "Ezeket kaptam meg a kérdésedhez. Ami nem ide illik, azt elrejtheted."
            }
        case .facts: m.isLegacy ? "Ezt tudom rólad, és ezt vettem figyelembe a válasznál."
            : "Ezeket vettem figyelembe a válasznál."
        case .council: "A szakértőim ezt gondolják rólad. Ezt is figyelembe vettem a válasznál."
        }
    }

    /// The one character scene of each kind (`kepek.md`): looking things up on a tablet, writing in the notebook,
    /// himself; the experts have their own faces, so that sheet has none.
    static func scene(_ d: ChatDetail) -> String? {
        switch d { case .sources: "tervez"; case .memories: "iras"; case .facts: "profil"; case .council: nil }
    }

    // MARK: One look-up

    /// What one look-up shows under its head (the old card's branches, in the same order).
    enum SourceShape: Equatable {
        case failed
        /// The memory search: its hits, folded by family.
        case memoryHits([ChatMemoryText.Hit])
        /// A week's plan or a recipe: its parts' names, its first three lines, and its own page.
        case long(parts: [String], first: [String], lines: Int)
        /// One finding: the big line.
        case single(String)
        case sections([ChatTextSection])
    }

    static func shape(_ s: ChatSource) -> SourceShape {
        if s.failed { return .failed }
        if let hits = ChatMemoryText.searchHits(s.got) { return .memoryHits(hits) }
        let sections = ChatText.sections(s.got)
        if ChatDetailGroups.isLong(sections) {
            return .long(parts: sections.compactMap(\.title), first: Array(sections.flatMap(\.items).prefix(3)),
                         lines: ChatDetailGroups.lineCount(sections))
        }
        if sections.count == 1, sections[0].title == nil, sections[0].items.count == 1 { return .single(sections[0].items[0]) }
        return .sections(sections)
    }

    // MARK: The memories

    /// How the memories sheet splits: what the answer built on as a timeline, the rest folded by family under a title.
    struct MemorySplit: Equatable {
        var timeline: [ChatMemory] = []
        var restTitle: String?
        var rest: [ChatMemory] = []
    }

    static func memories(_ m: ChatMessage) -> MemorySplit {
        if m.isAttributed {
            let built = m.memories.filter { $0.used == true && !$0.hidden }
            let rest = m.memories.filter { !($0.used == true && !$0.hidden) }
            return MemorySplit(timeline: built,
                               restTitle: rest.isEmpty ? nil : built.isEmpty ? "Ezeket kaptam meg" : "Ezeket is megkaptam · \(rest.count)",
                               rest: rest)
        }
        if m.isLegacy && m.memories.count <= 5 { return MemorySplit(timeline: m.memories) }
        return MemorySplit(restTitle: m.isLegacy ? nil : "Ezeket kaptam meg · \(m.memories.count)", rest: m.memories)
    }

    // MARK: A long group's own page

    /// Three or more short titled parts (a week's days) swipe; anything else stacks.
    static func swipes(_ sections: [ChatTextSection]) -> Bool {
        let titled = sections.filter { $0.title != nil }
        return titled.count >= 3 && titled.allSatisfy { $0.items.count <= 8 }
    }

    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}

/// A long group on its own page inside the sheet: its head and its sections (`ChatDetailPage` in Porcelán hues).
struct PChatDetailPage {
    let id: String
    let symbol: String
    let hue: PCHue
    let title: String
    let subtitle: String
    let sections: [ChatTextSection]
    /// Facts: one numbered row per line. Look-ups: their sections (a carousel for a week's days).
    let numbered: Bool
}

/// A choice chip for the chat's cards: `PCChip`'s look with the whole 44-pt row to the finger (the kit's chip takes
/// only its 40-pt capsule; row 3a's review left the fix to 3b, inside the chat's own files).
struct PChatChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    init(_ title: String, selected: Bool, action: @escaping () -> Void) {
        self.title = title; self.selected = selected; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(selected ? PC.onAction : PC.ink2)
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background {
                    if selected { Capsule().fill(PC.action) } else { PCPressed(radius: 20) }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
