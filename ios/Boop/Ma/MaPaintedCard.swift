import SwiftUI
import BoopDesign

/// The one card shape of the Ma page under Boop's message (owner 2026-12-11, mezo-r36n9.400: „Boop a hős, minden más
/// festett kártya”): a painted ground in the block's own hue, its glossy object in the top right corner, a dark chip
/// eyebrow, radius 28 — the shape of the Heti tanulás card. Boop's message is the only open scene above it.
struct MaPaintedCard<Ground: View, Content: View>: View {
    let art: String?
    var artSize: CGFloat = 120
    var glow: Color = .clear
    @ViewBuilder let ground: () -> Ground
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) { content() }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .topTrailing) {
                    ground()
                    if let art {
                        Image(art).resizable().scaledToFit().frame(width: artSize, height: artSize)
                            .rotationEffect(.degrees(-8)).shadow(color: glow.opacity(0.55), radius: 28)
                            .offset(x: 24, y: 16)
                            .accessibilityHidden(true)
                    }
                }
                .background(VK.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
    }
}

/// The card's dark chip eyebrow („SZAKÉRTŐK”, „RUTIN”), optionally with a second chip beside it.
struct MaChip: View {
    let text: String
    var tint: Color = VK.ink
    var body: some View {
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(tint)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(.black.opacity(0.28)))
    }
}
