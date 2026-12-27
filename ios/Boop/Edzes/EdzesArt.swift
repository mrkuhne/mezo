import SwiftUI
import BoopDesign

// The Edzés look (owner 2026-12-08, `mezo-r36n9.288.17`): the Kaja-minta canon (spec §12) — Kaja glass on every card
// and the hand-drawn Edzés 3D icons (`kaja-edzes-<name>` in the app catalog), drawn through `VKGlossIcon`.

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
func edzesIcon(_ symbol: String, hue: Color, size: CGFloat) -> VKGlossIcon {
    VKGlossIcon(symbol: symbol, hue: hue, size: size, art: EdzesArt.name(for: symbol))
}

/// The special (technique) set's colour — the drawn spark's violet.
let vkSpecial = Color(red: 0.62, green: 0.52, blue: 0.98)

