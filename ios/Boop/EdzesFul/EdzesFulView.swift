import SwiftUI
import BoopDesign

/// The sport layer's own hue on the Edzés tab (the gym is Terhelés orange): a calm blue, our own value.
enum EdzesFulHue {
    static let gym = VKHue.terheles
    static let sport = VKHue(strong: Color(red: 0.30, green: 0.55, blue: 0.97), light: Color(red: 0.62, green: 0.78, blue: 1.0))
}

/// A soft wash of colour under a card's glass, from one corner (owner round 6: „nagyon egyszínű, monoton").
private extension View {
}

// MARK: - Today

/// The card's own little light: a drawn glossy icon, no disc (Kaja-minta canon, `mezo-r36n9.288.17`).
struct EdzesFulGlyphOrb: View {
    let icon: String
    let hue: VKHue
    var size: CGFloat = 56
    var body: some View {
        edzesIcon(icon, hue: hue.strong, size: size * 0.62).frame(width: size, height: size)
    }
}

