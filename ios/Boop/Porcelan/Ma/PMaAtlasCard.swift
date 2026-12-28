import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma, variant B „Atlas mondja el" (mezo-r36n9.532): the page's one tinted card is Atlas saying the day in
// one sentence, the figure beside it. The whole card opens his message, and a chip says so; the review of yesterday is
// a step back in that sheet (owner, 2026-12-28: no logo and no „Tegnap" button on the card).

struct PMaAtlasCard: View {
    /// The part of the day whose message leads; the morning's scene also stands with the brief's own sentence.
    var part: DayMessage.Part = .morning
    let headline: String
    /// The brief's one-sentence summary, the quiet second line. It stays at every text size: only the figure may go.
    var sentence: String? = nil
    /// What the card says aloud (whose message, the headline, the summary and its time).
    let spoken: String
    /// A message he has not opened yet.
    var isNew = false
    let onToday: () -> Void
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
                            PCFigureView(part.scene, object: part.object, fallback: part.fallback, hue: .recovery, height: 184, zoom: 1.2)
                                .frame(width: 128)
                                // the figure melts into the card instead of ending on a line
                                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                                     startPoint: .top, endPoint: .bottom))
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            messageChip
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
        }
        .accessibilityElement(children: .contain)
    }

    /// Says that there is a message to read behind the card (owner, 2026-12-28); the whole card is the button.
    private var messageChip: some View {
        HStack(spacing: 6) {
            PCSymbol("bubble.left.and.text.bubble.right.fill").font(.system(size: 20))
            Text(isNew ? "Új üzenet" : "Atlas üzenete").font(PCFont.bodyStrong).foregroundStyle(isNew ? PCHue.recovery.text : PC.ink)
                .lineLimit(1).fixedSize()
            PCSymbol("chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(isNew ? PCHue.recovery.text : PC.ink2)
        }
        .padding(.leading, 10).padding(.trailing, 12).padding(.vertical, 5)
        .frame(minHeight: 36)
        .background(Capsule().fill(PCGlass.chip))
        .overlay(Capsule().strokeBorder(isNew ? PCHue.recovery.text.opacity(0.6) : PC.hairline, lineWidth: 1))
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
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
