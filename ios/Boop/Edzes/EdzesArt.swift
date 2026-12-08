import SwiftUI
import BoopDesign

// The Edzés look (owner 2026-12-08, `mezo-r36n9.288.17`): the Kaja-minta canon (spec §12) — Kaja glass on every card
// and the hand-drawn Edzés 3D icons (`kaja-edzes-<name>` in the app catalog), drawn through `KajaGlossIcon`.

enum EdzesArt {
    /// SF Symbols that have a drawn Edzés picture.
    static let bySymbol: [String: String] = [
        "dumbbell.fill": "edzes-dumbbell", "dumbbell": "edzes-dumbbell",
        "figure.strengthtraining.traditional": "edzes-barbell",
        "calendar": "edzes-calendar", "calendar.badge.plus": "edzes-calendar",
        "figure.run": "edzes-run", "shoe.fill": "edzes-run", "figure.volleyball": "edzes-run",
        "timer": "edzes-timer", "stopwatch.fill": "edzes-timer",
        "arrow.left.arrow.right": "edzes-swap", "arrow.triangle.2.circlepath": "edzes-swap",
        "forward.fill": "edzes-skip", "forward.end.fill": "edzes-skip",
        "medal": "edzes-medal", "medal.fill": "edzes-medal", "trophy.fill": "edzes-trophy",
        "flame.fill": "edzes-flame", "bolt.fill": "edzes-bolt", "star.fill": "edzes-star",
        "sparkles": "edzes-spark", "note.text": "edzes-note", "chart.bar.fill": "edzes-blocks",
        "checkmark.circle.fill": "edzes-check", "play.fill": "edzes-play",
    ]

    static func name(for symbol: String) -> String? { bySymbol[symbol] }
}

/// A bare glossy icon for an Edzés screen: the drawn picture when there is one, else the gloss over the symbol.
func edzesIcon(_ symbol: String, hue: Color, size: CGFloat) -> KajaGlossIcon {
    KajaGlossIcon(symbol: symbol, hue: hue, size: size, art: EdzesArt.name(for: symbol))
}

/// The special (technique) set's colour — the drawn spark's violet.
let vkSpecial = Color(red: 0.62, green: 0.52, blue: 0.98)

/// `VKCardHead` with the drawn icon: a 24 pt picture, a quiet title, an optional trailing note, the arrow when it opens.
struct EdzesCardHead: View {
    let icon: String
    let title: String
    var trailing: String? = nil
    var arrow: Bool = true

    var body: some View {
        HStack(spacing: 7) {
            if EdzesArt.name(for: icon) != nil {
                edzesIcon(icon, hue: VK.terheles, size: 13).frame(width: 24, height: 24)
            } else {
                Image(systemName: icon).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
            if arrow {
                Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3)
                    .accessibilityHidden(true)
            }
        }
    }
}
