import SwiftUI
import BoopDesign

// Kaja look, owner round 2026-12-08 (mezo-r36n9.298): glassier cards with a visible light halo, and bare glossy
// "3D" icons instead of a glyph in a tinted circle. Kaja-only until the owner decides to carry it to other pages.

/// A card's glass: brighter rim that catches light at the top-left, a soft white sheen, and a light grey-white halo
/// around the box so it lifts off the dark ground.
struct KajaGlass: View {
    var radius: CGFloat = VK.cardRadius
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(LinearGradient(colors: [.white.opacity(0.11), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom))
            // sheen: a diagonal glint across the upper part
            .overlay(shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.10), location: 0),
                                                       .init(color: .white.opacity(0.0), location: 0.45)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)))
            // rim: bright at the top-left, a second highlight bottom-right, quiet in between
            .overlay(shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.55), location: 0),
                                                               .init(color: .white.opacity(0.10), location: 0.35),
                                                               .init(color: .white.opacity(0.06), location: 0.7),
                                                               .init(color: .white.opacity(0.28), location: 1)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2))
            // halo: light grey-white, soft, visible on the dark ground
            .background(shape.fill(Color.white.opacity(0.001))
                .shadow(color: Color(white: 0.85).opacity(0.16), radius: 14, x: 0, y: 0)
                .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 6))
    }
}

/// A bare glossy icon: the glyph filled light-to-deep in its colour, a darker copy under it for depth, a white
/// gloss on its upper half and a coloured glow beneath — no circle behind it.
struct KajaGlossIcon: View {
    let symbol: String
    let hue: Color
    var size: CGFloat = 20
    /// The hand-drawn 3D picture (asset `kaja-<name>`, owner 2026-12-08: „a saját mérföldekkel jobb"); when nil, the
    /// symbol's own picture if there is one, else the code-drawn gloss on the system glyph.
    var art: String? = nil

    /// Meal and search glyphs that have a drawn picture.
    static let bySymbol: [String: String] = [
        "cup.and.saucer.fill": "meal-breakfast", "fork.knife": "meal-main", "mug.fill": "meal-drink",
        "takeoutbag.and.cup.and.straw.fill": "meal-snack", "book.closed.fill": "search-recipe",
        "arrow.counterclockwise": "search-usual", "cabinet.fill": "search-pantry",
    ]

    var body: some View {
        if let name = (art ?? Self.bySymbol[symbol]).map({ "kaja-" + $0 }), UIImage(named: name) != nil {
            Image(name).resizable().scaledToFit().frame(width: size * 1.8, height: size * 1.8).accessibilityHidden(true)
        } else {
            gloss
        }
    }

    private var gloss: some View {
        let glyph = Image(systemName: symbol).font(.system(size: size, weight: .heavy))
        return ZStack {
            glyph.foregroundStyle(hue.mix(with: .black, by: 0.55)).offset(x: size * 0.03, y: size * 0.07)
            glyph.foregroundStyle(LinearGradient(colors: [hue.mix(with: .white, by: 0.6), hue, hue.mix(with: .black, by: 0.25)],
                                                 startPoint: .top, endPoint: .bottom))
            glyph.foregroundStyle(LinearGradient(stops: [.init(color: .white.opacity(0.85), location: 0),
                                                         .init(color: .white.opacity(0.0), location: 0.5)],
                                                 startPoint: .top, endPoint: .bottom))
                .blendMode(.plusLighter).opacity(0.7)
        }
        .shadow(color: hue.opacity(0.32), radius: size * 0.2, x: 0, y: size * 0.1)
        .accessibilityHidden(true)
    }
}

/// `VKCard` with the Kaja glass.
struct KajaCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading).padding(padding).background { KajaGlass() }
    }
}
