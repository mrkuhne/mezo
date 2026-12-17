import SwiftUI
import BoopCore
import BoopDesign

// Atlas on Ma (owner, 2026-12-17): the morning message and the review of yesterday share ONE card — the left half opens
// today's, the right half yesterday's. Each half is an object and one word; what Atlas wrote is behind the tap.

struct PMaAtlasCard: View {
    /// „Ma", or a past day's short date.
    var todayWord = "Ma"
    /// What the halves say aloud (the whole headline / preview that is no longer written).
    let todaySpoken: String
    /// nil = no review of yesterday: the morning half takes the whole card.
    let yesterdaySpoken: String?
    let onToday: () -> Void
    let onYesterday: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            half(todayWord, object: "pc-obj-reggel", fallback: "sun.max.fill", hue: .food, spoken: todaySpoken,
                 hint: "Megnyitja Atlas mai üzenetét", action: onToday)
            if let yesterdaySpoken {
                groove
                half("Tegnap", object: "pc-obj-tegnap", fallback: "sunset.fill", hue: .lavender, spoken: yesterdaySpoken,
                     hint: "Megnyitja Atlas értékelését a tegnapi napról", action: onYesterday)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background {
            PCRaised()
                .overlay {
                    // sunrise on one side, dusk on the other
                    RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                        .fill(LinearGradient(colors: [PCHue.food.tint, PCHue.load.tint, PCHue.lavender.tint],
                                             startPoint: .leading, endPoint: .trailing))
                        .overlay(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [PC.rim, PC.rim.opacity(0)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
                }
        }
        // one pearl on the seam: both halves are Atlas speaking
        .overlay(alignment: yesterdaySpoken == nil ? .topTrailing : .center) {
            PCAtlasMark(size: 30).padding(yesterdaySpoken == nil ? 16 : 0).allowsHitTesting(false)
        }
    }

    /// The seam: a groove pressed into the card between the halves.
    private var groove: some View {
        Capsule().fill(PC.shade(0.16)).frame(width: 1.5)
            .overlay(alignment: .trailing) { Capsule().fill(PC.rim.opacity(0.9)).frame(width: 1).offset(x: 1.5) }
            .padding(.vertical, 18)
            .accessibilityHidden(true)
    }

    private func half(_ title: String, object: String, fallback: String, hue: PCHue, spoken: String, hint: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                PCObject(object, fallback: fallback, hue: hue, size: 86, plinth: false)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 14).padding(.bottom, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

/// What a half opens — Atlas's whole morning message, or the review of yesterday with its marks — and one button on
/// into the chat.
struct PMaAtlasSheet: View {
    var object = "pc-obj-reggel"
    var fallback = "sun.max.fill"
    var hue: PCHue = .food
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
                HStack(alignment: .top) {
                    PCObject(object, fallback: fallback, hue: hue, size: 104, plinth: false)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                Text(headline.isEmpty ? "Atlas üzenete" : headline).font(PCFont.display(30, .semibold, relativeTo: .title))
                    .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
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
