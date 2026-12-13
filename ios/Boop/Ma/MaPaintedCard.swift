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
        if GLLook.on {
            // Gleccser (mezo-r36n9.430): the same card on frost — no hue of its own, the object as porcelain
            VStack(alignment: .leading, spacing: 16) { content() }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glPaintedGround(art: art, artSize: artSize, offset: CGSize(width: 24, height: 16))
        } else {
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
}

/// The card's dark chip eyebrow („SZAKÉRTŐK”, „RUTIN”), optionally with a second chip beside it.
struct MaChip: View {
    let text: String
    var tint: Color = VK.ink
    var body: some View {
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(tint)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(GLLook.on ? GL.frostHigh : Color.black.opacity(0.28)))
    }
}

extension View {
    /// The painted card as a modifier for a card that lays out its own content (the Szokások card): the hue's
    /// gradient, a small glossy object tucked into the top right corner, radius 28.
    @ViewBuilder func maPainted(_ hue: Color, art: String?, artSize: CGFloat = 76) -> some View {
        if GLLook.on {
            padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glPaintedGround(art: art, artSize: artSize, offset: CGSize(width: 14, height: -10))
        } else {
            maPaintedOriginal(hue, art: art, artSize: artSize)
        }
    }

    /// The Gleccser ground of a painted card: frost, a cold light in the object's corner, the object as porcelain.
    func glPaintedGround(art: String?, artSize: CGFloat, offset: CGSize) -> some View {
        background {
            ZStack(alignment: .topTrailing) {
                Circle().fill(GL.azure.opacity(0.16)).frame(width: 200, height: 200).blur(radius: 48)
                    .offset(x: 60, y: -70)
                if let art {
                    Image(art).resizable().scaledToFit().frame(width: artSize, height: artSize)
                        .glPorcelain()
                        .rotationEffect(.degrees(-8)).shadow(color: GL.shadow, radius: 16, y: 8)
                        .offset(x: offset.width, y: offset.height)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .clipShape(RoundedRectangle(cornerRadius: GL.rPane, style: .continuous))
            .accessibilityHidden(true)
        }
        .glFrost()
    }

    private func maPaintedOriginal(_ hue: Color, art: String?, artSize: CGFloat) -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [hue.opacity(0.42), hue.opacity(0.12), VK.ground.opacity(0.9)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    if let art {
                        Image(art).resizable().scaledToFit().frame(width: artSize, height: artSize)
                            .rotationEffect(.degrees(-8)).shadow(color: hue.opacity(0.5), radius: 20)
                            .offset(x: 14, y: -10)
                            .accessibilityHidden(true)
                    }
                }
                .background(VK.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
    }
}
