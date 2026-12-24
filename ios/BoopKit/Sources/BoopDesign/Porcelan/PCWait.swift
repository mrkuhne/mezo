import SwiftUI

// The shared waiting state (`mezo-r36n9.526`, decision #318): where a result will later appear, the place already
// shows what is being collected and how far it is. Never a date, never „még X nap" (the windows slide, so a count may
// go down), never a word about a missed day. Two sizes of one grammar: `PCWaitTile` fills the slot of a future card,
// `PCWaitLine` sits inside an element that stays (a well, a tile, a row).

/// One real rule's progress: how many it has of how many it needs, with the unit in words („edzésnap").
public struct PCWaitCount: Equatable, Sendable {
    public let have: Int
    public let need: Int
    public let unit: String
    public init(have: Int, need: Int, unit: String) { self.have = max(0, min(have, need)); self.need = max(1, need); self.unit = unit }

    /// „4 / 6 edzésnap"; a unit this app does not know is left out.
    var text: String { unit.isEmpty ? "\(have) / \(need)" : "\(have) / \(need) \(unit)" }
    var spoken: String {
        "\(have) megvan \(PCWaitWords.article(need)) \(need) \(unit.isEmpty ? "" : unit + " ")közül"
    }
}

/// A count drawn: one short capsule per unit while the rule needs at most fourteen, a bar above that.
public struct PCWaitStrip: View {
    let count: PCWaitCount
    var hue: PCHue
    public init(_ count: PCWaitCount, hue: PCHue) { self.count = count; self.hue = hue }
    public var body: some View {
        Group {
            if count.need <= 14 {
                HStack(spacing: 4) {
                    ForEach(0..<count.need, id: \.self) { i in
                        Capsule().fill(i < count.have ? hue.strong : PC.ink3.opacity(0.18)).frame(height: 8)
                    }
                }
            } else {
                PCBar(fraction: Double(count.have) / Double(count.need), hue: hue, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The inline size: the counts with their strips, then at most one short sentence. For a wait inside something that stays.
public struct PCWaitLine: View {
    let counts: [PCWaitCount]
    var sentence: String?
    var hue: PCHue
    /// In a narrow place (half a row) the number goes under its drawing.
    var stacked: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ counts: [PCWaitCount], sentence: String? = nil, hue: PCHue, stacked: Bool = false) {
        self.counts = counts; self.sentence = sentence; self.hue = hue; self.stacked = stacked
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(counts.indices, id: \.self) { i in
                let c = counts[i]
                // the number sits beside its own drawing; at the largest text sizes it moves under it
                let below = stacked || typeSize.isAccessibilitySize
                let layout = below ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                   : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
                layout {
                    PCWaitStrip(c, hue: hue).frame(maxWidth: .infinity)
                    Text(c.text).font(PCFont.number(14, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                        .lineLimit(below ? nil : 1).fixedSize(horizontal: !below, vertical: true)
                }
            }
            if let sentence {
                Text(sentence).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PCWaitWords.spoken(title: nil, state: .collecting(counts), sentence: sentence))
    }
}

/// The slot size: the future card's own icon (quiet), its title, the counts, one sentence in Atlas's voice.
/// A reading, so it is pressed in, never raised.
public struct PCWaitTile: View {
    public enum State: Equatable, Sendable {
        /// Still collecting: the real rule's counts (one, or two when the rule has two conditions).
        case collecting([PCWaitCount])
        /// The data is there, and it shows no pattern: no count, one honest line.
        case noFinding
    }
    let symbol: String
    var hue: PCHue
    let title: String
    let state: State
    /// What the result will be (count-only) or what is being watched (when a pattern must also be found).
    let sentence: String
    public init(symbol: String, hue: PCHue, title: String, state: State, sentence: String) {
        self.symbol = symbol; self.hue = hue; self.title = title; self.state = state; self.sentence = sentence
    }
    public var body: some View {
        PCWell(padding: 14, radius: PC.tileRadius) {
            HStack(alignment: .top, spacing: 12) {
                PCGlyphSeat(symbol, hue: hue, size: 40).opacity(0.6)
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                    switch state {
                    case .collecting(let counts):
                        PCWaitLine(counts, sentence: sentence, hue: hue)
                    case .noFinding:
                        Text(PCWaitWords.noFinding).font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PCWaitWords.spoken(title: title, state: state, sentence: sentence))
    }
}

/// The standing „új" mark of a card that has just become ready; it stays until he has seen the card once.
public struct PCNewMark: View {
    public init() {}
    public var body: some View {
        PCStatusPill("új", hue: .action).accessibilityLabel("új")
    }
}

/// The waiting state's words (pure, tested).
public enum PCWaitWords {
    public static let noFinding = "Megnéztem, egyelőre nem látok összefüggést."

    /// „a" or „az" before a number as it is said: az 1 (egy), az 5 (öt), az 50–59 (ötven…), az 500-as and 1000-es runs.
    public static func article(_ n: Int) -> String {
        var lead = abs(n)
        while lead >= 1000 { lead /= 1000 }
        return lead == 1 || lead == 5 || (50...59).contains(lead) || (500...599).contains(lead) ? "az" : "a"
    }

    public static func spoken(title: String?, state: PCWaitTile.State, sentence: String?) -> String {
        var parts: [String] = []
        switch state {
        case .collecting(let counts):
            parts.append([title, "még gyűjtöm"].compactMap { $0 }.joined(separator: ", "))
            parts.append(contentsOf: counts.map(\.spoken))
            if let sentence { parts.append(sentence) }
        case .noFinding:
            if let title { parts.append(title) }
            parts.append(noFinding)
        }
        return parts.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }.joined(separator: ". ") + "."
    }
}
