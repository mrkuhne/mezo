import SwiftUI
import BoopDesign

/// The one card shape of the Ma page under Boop's message (owner 2026-12-11, mezo-r36n9.400: „Boop a hős, minden más
/// festett kártya”): a painted ground in the block's own hue, its glossy object in the top right corner, a dark chip
/// eyebrow, radius 28 — the shape of the Heti tanulás card. Boop's message is the only open scene above it.
struct MaPaintedCard<Ground: View, Content: View>: View {
    let art: String?
    var artSize: CGFloat = 120
    var glow: Color = .clear
    /// Living Atlas (mezo-r36n9.415): the graphite texture behind the card's drawing, and the card's surface.
    var ink: String = "contour"
    var surface: ATSurfaceKind = .calm
    /// The illustrated pass: the card's plate (a drawing and its pigment, composed into the surface).
    var plate: ATPlateArt? = nil
    /// The final composition: a veil of shade in the lit corner of a deep card, under its small type (`ATVeil`).
    var veil = false
    @ViewBuilder let ground: () -> Ground
    @ViewBuilder let content: () -> Content

    var body: some View {
        if VKLook.current.atlas {
            VStack(alignment: .leading, spacing: 16) { content() }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .atCard(surface) {
                    if VKLook.current.rich, let plate {
                        plate
                    } else if let art {
                        MaAtlasArt(icon: ATIcon.forArt(art) ?? .spark, ink: ink, tint: surface.isDeep ? AT.chalk : glow, size: artSize)
                            .environment(\.colorScheme, surface.isDeep ? .dark : .light)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .offset(x: 14, y: -4)
                    }
                    if veil, surface.isDeep { ATVeil(strength: 0.36) }
                }
        } else { painted }
    }

    private var painted: some View {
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
    /// The final composition, on a deep surface: a shaded pill (see `ATChip`).
    var deep = false
    var body: some View {
        if VKLook.current.atlas { ATChip(text, tint: tint, deep: deep) } else { chip }
    }

    private var chip: some View {
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(tint)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(.black.opacity(0.28)))
    }
}

extension View {
    /// The painted card as a modifier for a card that lays out its own content (the Szokások card): the hue's
    /// gradient, a small glossy object tucked into the top right corner, radius 28.
    @ViewBuilder func maPainted(_ hue: Color, art: String?, artSize: CGFloat = 76, plate: ATPlateArt? = nil) -> some View {
        if VKLook.current.atlas {
            // Living Atlas: a calm card with a faint wash of the block's colour and its small line icon; in the
            // illustrated pass a quiet porcelain card (no wash), so the pigment cards around it carry the colour
            padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .atCard(VKLook.current.rich ? .calm : .tinted(hue.opacity(0.55))) {
                    if VKLook.current.rich, let plate {
                        plate
                    } else if let art, let icon = ATIcon.forArt(art) {
                        ATIconPlate(icon, size: 46, tint: hue)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(14)
                    }
                }
        } else { maPaintedShipped(hue, art: art, artSize: artSize) }
    }
    func maPaintedShipped(_ hue: Color, art: String?, artSize: CGFloat = 76) -> some View {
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
