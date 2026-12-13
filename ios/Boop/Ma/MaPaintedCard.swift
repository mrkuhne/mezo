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

    // Rosé (atlas-rose): one material on Ma — the painted sky and the glossy 3D object gave way to a pearl pane with
    // the scene's hue as a faint wash; `art` and `ground` are kept for the callers but no longer drawn.
    var body: some View {
        VStack(alignment: .leading, spacing: 16) { content() }
            .rzPane(padding: 20, radius: RZ.Radius.hero, tint: glow == .clear ? nil : glow.opacity(0.07))
    }
}

struct MaChip: View {
    let text: String
    var tint: Color = VK.ink
    var body: some View {
        // Rosé: a quiet pearl capsule with the copper label (the scene's own tint stays for the second chip's meaning
        // only through its words)
        Text(text.uppercased()).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(RZ.copperText)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(RZ.well))
    }
}

extension View {
    /// The painted card as a modifier for a card that lays out its own content (the Szokások card): the hue's
    /// gradient, a small glossy object tucked into the top right corner, radius 28.
    /// Rosé (atlas-rose): a pearl pane with the hue as a faint wash; the glossy object is no longer drawn.
    func maPainted(_ hue: Color, art: String?, artSize: CGFloat = 76) -> some View {
        rzPane(padding: 18, radius: RZ.Radius.hero, tint: hue.opacity(0.07))
    }
}
