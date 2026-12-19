import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Porcelán — what a score means (the score page's info button; `mezo-r36n9.421.12`). The same words as the
/// old `ScoreInfoSheet` (`ScoreInfoSheet.text`), on the approved sheet ground (`pcSheetStyle`): the score's glyph in its
/// hue, its name, the explanation as flat text, and a close button. No scene: the page behind it already has one.
struct PScoreInfoSheet: View {
    let kind: ScoreKind
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    PCGlyphSeat(PScoreDetailPage.glyph(kind), hue: kind.pcHue, size: 44)
                    Text(kind.title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                ForEach(Array(Self.paragraphs(ScoreInfoSheet.text(kind)).enumerated()), id: \.offset) { _, t in
                    Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 26).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        // its own ground, so the sheet is Porcelán also under an old page's sheet style (the Alvás room)
        .background { PCGround().ignoresSafeArea() }
        .environment(\.pcSkin, .ma)
    }

    /// The long explanations read better in two or three short paragraphs: a break after every third sentence, the
    /// words unchanged. A disclaimer („Tájékoztatás, nem orvosi vélemény.") stands on its own.
    static func paragraphs(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for ch in text {
            current.append(ch)
            if ch == "." || ch == "!" || ch == "?" {
                let s = current.trimmingCharacters(in: .whitespaces)
                if !s.isEmpty { sentences.append(s) }
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { sentences.append(tail) }
        var out: [String] = []
        var group: [String] = []
        for s in sentences {
            if s.hasPrefix("Tájékoztatás") {
                if !group.isEmpty { out.append(group.joined(separator: " ")); group = [] }
                out.append(s)
                continue
            }
            group.append(s)
            if group.count == 3 { out.append(group.joined(separator: " ")); group = [] }
        }
        if !group.isEmpty { out.append(group.joined(separator: " ")) }
        return out
    }
}

extension ScoreKind {
    /// The score's own hue (kanon §2.4: another area's data wears its own hue): Regeneráció teal, Terhelés rose, Alvás violet; the same
    /// as the Ma page's tiles (`ScoreRing.pcHue`).
    var pcHue: PCHue {
        switch self {
        case .regeneracio: .recovery
        case .terheles: .load
        case .alvas: .sleep
        }
    }
}
