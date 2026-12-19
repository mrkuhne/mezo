import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Atlas a napról" (the old `NapErtekelesSheet` / `NapErtekelesCard`, `mezo-r36n9.327`), rebuilt in
// the Ma aloldalai run (`mezo-r36n9.421.12`). Same text as the old look: the day's marks, what went well, the one thing
// for the next day; no score. The sheet opens from the Ma page's Atlas card (its right half); the block is for a past
// day's detail on Napló.

/// The review of yesterday as a sheet: the scene card with the title, the marks as status pills, what went well as
/// flat text, the one thing for today in a pressed-in well, and the round door into the chat.
struct PNapErtekelesSheet: View {
    let review: DayReview
    /// `NaploDate.label` of the review's day („Tegnap · péntek · dec. 18.").
    let dayLabel: String
    let onAsk: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let head = PNapErtekelesText.head(dayLabel)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    PCAtlasMark(size: 30)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                PCSceneCard(hue: .recovery, scene: "este", object: "pc-obj-tegnap", fallback: "sunset.fill", height: 168, zoom: 1.2) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let eyebrow = head.eyebrow {
                            Text(eyebrow).font(PCFont.label).foregroundStyle(PC.ink2)
                        }
                        Text(head.title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                PNapErtekelesMarks(chips: review.chips)
                Text(review.good).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("\(PNapErtekelesText.goodLabel(review)). \(review.good)")
                if let next = review.next {
                    PNapErtekelesNext(label: "Ma erre figyelj", text: next)
                }
                HStack {
                    Spacer(minLength: 0)
                    PCRoundButton("bubble.left.and.text.bubble.right.fill", label: "Kérdezem Atlast róla", filled: true, size: 56,
                                  action: onAsk)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .environment(\.pcSkin, .ma)
    }
}

/// A past day's review inside that day's detail (Napló): white, never a second coloured card — the Atlas pearl with the
/// text, the marks above it, „Másnapra" in a pressed-in well. Nothing in it is tappable.
struct PNapErtekelesBlock: View {
    let review: DayReview

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PNapErtekelesMarks(chips: review.chips)
            PCAtlasNote(title: "Atlas a napról", text: review.good)
            if let next = review.next {
                PNapErtekelesNext(label: "Másnapra", text: next)
            }
        }
    }
}

/// The day's marks as status pills: good teal, to watch rose, the rest quiet (as on the Ma page's Atlas sheet).
struct PNapErtekelesMarks: View {
    let chips: [DayReview.Chip]

    var body: some View {
        if !chips.isEmpty {
            NapErtekelesFlow(spacing: 8) {
                ForEach(chips, id: \.self) { c in PCStatusPill(c.label, hue: Self.hue(c.tone)) }
            }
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
    /// The sheet's head: the old title with Atlas's name, the day under it without the „Tegnap · " that the title
    /// already says („Tegnap · péntek · dec. 18." → „péntek · dec. 18." over „Atlas a tegnapodról").
    static func head(_ label: String) -> (eyebrow: String?, title: String) {
        let prefix = "Tegnap · "
        let rest = label.hasPrefix(prefix) ? String(label.dropFirst(prefix.count)) : label
        return (rest.isEmpty ? nil : rest, "Atlas a tegnapodról")
    }

    /// What the old sheet wrote over the first text, now only spoken.
    static func goodLabel(_ review: DayReview) -> String { review.next == nil ? "A napod" : "Ami jól ment" }
}
