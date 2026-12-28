import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Atlas a napról" (`NapErtekelesCard`, `mezo-r36n9.327`), from the Ma aloldalai run
// (`mezo-r36n9.421.12`): the parts of a finished day's review. They stand in the message sheet of Ma
// (`PMaUzenetSheet`, since `mezo-r36n9.574`); off the Porcelán Napló on purpose (A4, owner round 6).

/// The day's marks as status pills: good teal, to watch rose, the rest quiet.
struct PNapErtekelesMarks: View {
    let chips: [DayReview.Chip]

    var body: some View {
        if !chips.isEmpty {
            NapErtekelesFlow(spacing: 8) {
                ForEach(chips, id: \.self) { c in PCStatusPill(c.label, hue: Self.hue(c.tone)) }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // a mark is one line: no cut word on the small phone
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(chips.map(\.label).joined(separator: ", "))
        }
    }

    static func hue(_ tone: DayReview.Tone) -> PCHue {
        switch tone {
        case .good: .recovery
        case .watch: .load
        case .neutral: .neutral
        }
    }
}

/// The one thing for the next day: a pressed-in well with the target glyph and its short label.
struct PNapErtekelesNext: View {
    let label: String
    let text: String

    var body: some View {
        PCWell(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                PCGlyphSeat("target", hue: .load, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(label).font(PCFont.label).foregroundStyle(PC.ink2)
                    Text(text).font(.body.weight(.medium)).foregroundStyle(PC.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The review's words that the views compute (pure; `PNapErtekelesTextTests`).
enum PNapErtekelesText {
    /// What the old sheet wrote over the first text, now only spoken.
    static func goodLabel(_ review: DayReview) -> String { review.next == nil ? "A napod" : "Ami jól ment" }
}
