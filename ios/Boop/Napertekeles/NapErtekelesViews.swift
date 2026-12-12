import SwiftUI
import BoopCore
import BoopDesign

// „Boop a napról” (`mezo-r36n9.327`, spike A, decision #218): the sheet behind the Ma row and the card on a past
// Napló day. Same text in both: the day's chips, what went well, the one thing for the next day. No score.

/// The Ma row's sheet: chips, „Ami jól ment”, „Ma erre figyelj”, and a question to Boop at the bottom.
struct NapErtekelesSheet: View {
    let review: DayReview
    let eyebrow: String
    let onAsk: () -> Void

    var body: some View {
        VKSheetFrame(tone: .ma, eyebrow: eyebrow, title: "Atlas a tegnapodról") {
            VStack(spacing: VK.gap) {
                if !review.chips.isEmpty { NapErtekelesChips(chips: review.chips) }
                part(review.next == nil ? "A napod" : "Ami jól ment", review.good, hue: VK.better, strength: 0.16,
                     weight: .regular)
                if let next = review.next {
                    part("Ma erre figyelj", next, hue: VK.terheles, strength: 0.2, weight: .medium)
                }
                VKButton("Kérdezem Atlast róla", primary: false, action: onAsk).padding(.top, 6)
            }
        }
    }

    private func part(_ label: String, _ text: String, hue: Color, strength: Double, weight: Font.Weight) -> some View {
        VKTintCard(hue: hue, strength: strength, padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text(label).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).accessibilityAddTraits(.isHeader)
                Text(text).font(.body.weight(weight)).lineSpacing(3).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A past Napló day: the same text as one card on top.
struct NapErtekelesCard: View {
    let review: DayReview

    var body: some View {
        if VKLook.current.grafit { grafit } else { classic }
    }

    /// The Graphite form (mezo-r36n9.419): the same words on a soft green tile with its contour lines.
    private var grafit: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Atlas a napról").font(.grTitle(21, relativeTo: .title3)).foregroundStyle(GR.ink)
                .accessibilityAddTraits(.isHeader)
            if !review.chips.isEmpty { NapErtekelesChips(chips: review.chips) }
            Text(review.good).font(.body).lineSpacing(3).foregroundStyle(GR.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let next = review.next {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Másnapra").font(.footnote.weight(.semibold)).foregroundStyle(GR.forest)
                    Text(next).font(.body).lineSpacing(3).foregroundStyle(GR.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .grTile(.forest, seed: 3.7)
    }

    private var classic: some View {
        VKTintCard(hue: VK.terheles, strength: 0.14, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VKBoopDot(size: 24)
                    Text("Atlas a napról").font(.headline).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                }
                if !review.chips.isEmpty { NapErtekelesChips(chips: review.chips) }
                Text(review.good).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                if let next = review.next {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Másnapra").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text(next).font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The day's highlights as coloured chips, wrapping left to right.
struct NapErtekelesChips: View {
    let chips: [DayReview.Chip]

    var body: some View {
        NapErtekelesFlow(spacing: 8) {
            ForEach(chips, id: \.self) { chip in
                let hue = Self.hue(chip.tone)
                HStack(spacing: 6) {
                    Circle().fill(hue).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(chip.label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12).padding(.vertical, 7).frame(minHeight: 34)
                .background(Capsule().fill(hue.opacity(0.16)).overlay(Capsule().strokeBorder(hue.opacity(0.35))))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(chips.map(\.label).joined(separator: ", "))
    }

    static func hue(_ tone: DayReview.Tone) -> Color {
        switch tone {
        case .good: VK.better
        case .watch: VK.terheles
        case .neutral: VK.ink2
        }
    }
}

/// Chips in rows, left-aligned, wrapping to the width (a chip wider than the row gets the row).
struct NapErtekelesFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0 && x + z.width > width { y += row + spacing; x = 0; row = 0 }
            x += z.width + spacing; row = max(row, z.height); widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let z = s.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + z.width > bounds.maxX { y += row + spacing; x = bounds.minX; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(z.width, bounds.width), height: z.height))
            x += z.width + spacing; row = max(row, z.height)
        }
    }
}
