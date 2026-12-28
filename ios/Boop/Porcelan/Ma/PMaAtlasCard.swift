import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma, variant B „Atlas mondja el" (mezo-r36n9.532): the page's one tinted card is Atlas saying the day in
// one sentence, the morning figure beside it. The whole card opens his message; the review of yesterday, when there is
// one, is the round button in the corner.

struct PMaAtlasCard: View {
    let headline: String
    /// The brief's one-sentence summary, the quiet second line. It stays at every text size: only the figure may go.
    var sentence: String? = nil
    /// What the card says aloud (whose message, the headline, the summary and its time).
    let spoken: String
    /// Is there a review of yesterday?
    let hasYesterday: Bool
    let onToday: () -> Void
    let onYesterday: () -> Void
    /// The day's next planned thing (today only); nil = nothing left, or a past day.
    var next: TimelineEntry? = nil
    /// What its button starts; nil = nothing to start (a bedtime after the day is closed).
    var nextAction: PMaNextAction? = nil
    var onNext: (PMaNextAction) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The summary only when it is short enough to sit in about two lines; a longer one is never cut.
    private var second: String? {
        guard let sentence, !sentence.isEmpty, sentence.count <= 100 else { return nil }
        return sentence
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
            Button(action: onToday) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 8) {
                        if !big {
                            PCFigureView("reggel", object: "pc-obj-reggel", fallback: "sun.max.fill", hue: .recovery, height: 184, zoom: 1.2)
                                .frame(width: 128)
                                // the figure melts into the card instead of ending on a line
                                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                                     startPoint: .top, endPoint: .bottom))
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            PCAtlasMark(size: 30).frame(height: 52)
                            Text(headline).font(PCFont.display(28, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, big ? PC.tilePadding : 0).padding(.trailing, PC.tilePadding)
                        .padding(.bottom, second == nil ? 26 : 8)
                        .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    if let second {
                        Text(second).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, PC.tilePadding).padding(.top, 6).padding(.bottom, 16)
                    }
                }
                .padding(.top, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint("Megnyitja Atlas üzenetét")
            .accessibilityAddTraits(.isButton)
            .accessibilitySortPriority(1)
            if let next { nextRow(next) }
            }
            .pcCard {
                PCRaised(tint: .recovery)
                RadialGradient(colors: [PCHue.recovery.strong.opacity(0.30), PCHue.recovery.strong.opacity(0)],
                               center: .init(x: 0.2, y: 0.35), startRadius: 0, endRadius: 240)
                    .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }

            if hasYesterday {
                Button(action: onYesterday) {
                    HStack(spacing: 6) {
                        PCObject("pc-obj-tegnap", fallback: "sunset.fill", hue: .recovery, size: 30, plinth: false)
                        Text("Tegnap").font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).fixedSize()
                    }
                    .padding(.leading, 10).padding(.trailing, 14).padding(.vertical, 6)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(PCGlass.chip))
                    .overlay(Capsule().strokeBorder(PC.hairline, lineWidth: 1))
                    .contentShape(Capsule())
                }
                .buttonStyle(PCPress())
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .padding(.top, 14).padding(.trailing, big ? PC.tilePadding : 8)
                .accessibilityLabel("Atlas a tegnapodról")
                .accessibilityHint("Megnyitja Atlas értékelését a tegnapi napról")
                .accessibilitySortPriority(0)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// What comes next today, with the one filled button of the page (owner, 2026-12-27).
    @ViewBuilder private func nextRow(_ e: TimelineEntry) -> some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        PCRule(inset: PC.tilePadding)
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text("Következik").font(PCFont.body).foregroundStyle(PC.ink2)
                Text("\(Text(e.title).font(PCFont.tile).foregroundStyle(PC.ink))  \(Text(e.time).font(PCFont.number(18, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink2))")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Következik: \(e.title), \(e.time)")
            if let nextAction {
                // the glyph stays inside its disc at the largest text sizes
                PCRoundButton(nextAction.symbol, label: nextAction.label, filled: true, size: 52) { onNext(nextAction) }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
        .padding(.horizontal, PC.tilePadding).padding(.vertical, 12)
    }
}

/// What a half opens — Atlas's whole morning message, or the review of yesterday with its marks — and one button on
/// into the chat.
struct PMaAtlasSheet: View {
    var scene = "reggel"
    var object = "pc-obj-reggel"
    var fallback = "sun.max.fill"
    let headline: String
    var chips: [DayReview.Chip] = []
    let texts: [String]
    let onChat: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var marks: some View {
        ForEach(chips, id: \.self) { c in
            PCStatusPill(c.label, hue: c.tone == .good ? .recovery : (c.tone == .watch ? .load : .neutral))
        }
    }

    private var paragraphs: [String] { texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    PCAtlasMark(size: 30)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                PCSceneCard(hue: .recovery, scene: scene, object: object, fallback: fallback, height: 168, zoom: 1.2) {
                    Text(headline.isEmpty ? "Atlas üzenete" : headline).font(PCFont.display(25, .semibold, relativeTo: .title2))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                if !chips.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { marks }
                        VStack(alignment: .leading, spacing: 8) { marks }
                    }
                }
                if paragraphs.isEmpty {
                    Text("Még gyűjtöm a mai képet.").font(.body).foregroundStyle(PC.ink2)
                }
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, t in
                    Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer(minLength: 0)
                    PCRoundButton("bubble.left.and.text.bubble.right.fill", label: "Beszéljük meg", filled: true, size: 56, action: onChat)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround() }
        .environment(\.pcSkin, .ma)
    }
}
