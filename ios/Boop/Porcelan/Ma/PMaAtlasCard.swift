import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma, variant B „Atlas mondja el" (mezo-r36n9.532): the page's one tinted card is Atlas saying the day in
// one sentence, the morning figure beside it. The whole card opens his message; the review of yesterday, when there is
// one, is the round button in the corner.

struct PMaAtlasCard: View {
    let headline: String
    /// What the card says aloud (whose message, the headline and its time).
    let spoken: String
    /// nil = no review of yesterday.
    let yesterdaySpoken: String?
    let onToday: () -> Void
    let onYesterday: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        Button(action: onToday) {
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
                .padding(.bottom, 26)
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .frame(maxWidth: .infinity)
            .pcCard {
                PCRaised(tint: .recovery)
                RadialGradient(colors: [PCHue.recovery.strong.opacity(0.30), PCHue.recovery.strong.opacity(0)],
                               center: .init(x: 0.2, y: 0.35), startRadius: 0, endRadius: 240)
                    .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint("Megnyitja Atlas üzenetét")
        .accessibilityAddTraits(.isButton)
        .overlay(alignment: .topTrailing) {
            if let yesterdaySpoken {
                Button(action: onYesterday) {
                    ZStack {
                        PCSeatDisc(fill: PC.tile, size: 52)
                        PCObject("pc-obj-tegnap", fallback: "sunset.fill", hue: .recovery, size: 40, plinth: false)
                    }
                    .frame(width: 52, height: 52).contentShape(Circle())
                }
                .buttonStyle(PCPress())
                .padding(.top, 14).padding(.trailing, 4)
                .accessibilityLabel(yesterdaySpoken)
                .accessibilityHint("Megnyitja Atlas értékelését a tegnapi napról")
            }
        }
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
