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
            half(todayWord, scene: "reggel", object: "pc-obj-reggel", fallback: "sun.max.fill", spoken: todaySpoken,
                 hint: "Megnyitja Atlas mai üzenetét", action: onToday)
            if let yesterdaySpoken {
                half("Tegnap", scene: "este", object: "pc-obj-tegnap", fallback: "sunset.fill", spoken: yesterdaySpoken,
                     hint: "Megnyitja Atlas értékelését a tegnapi napról", action: onYesterday)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .pcCard(padding: 0) {
            PCRaised(tint: .recovery)
            // the morning's light on one side, the evening's on the other, both in the page's own hue
            LinearGradient(colors: [PCHue.recovery.strong.opacity(0.04), PCHue.recovery.strong.opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        // one Atlas mark between the two words: both halves are Atlas speaking
        .overlay(alignment: yesterdaySpoken == nil ? .bottomTrailing : .bottom) {
            PCAtlasMark(size: 30)
                // a seat, so the gap between the two words does not show through the ring's open centre
                .background(Circle().fill(PC.tile).padding(-3))
                .padding(.bottom, 16).padding(.horizontal, yesterdaySpoken == nil ? 20 : 0).allowsHitTesting(false)
        }
        .padding(.top, 18)
    }

    /// A half is the person at that end of the day, standing behind the panel that carries the word.
    private func half(_ title: String, scene: String, object: String, fallback: String, spoken: String, hint: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                PCFigureView(scene, object: object, fallback: fallback, hue: .recovery, height: 168, zoom: 1.22)
                    .frame(maxWidth: .infinity)
                    .padding(.top, -18).padding(.bottom, -8)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background { PCRaised(radius: PC.tileRadius - 6) }
                    .padding(6)
            }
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
