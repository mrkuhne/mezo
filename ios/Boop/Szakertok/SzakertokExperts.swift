import SwiftUI
import BoopCore
import BoopDesign

// The seven experts as the owner sees them (mezo-r36n9.362): each has its own painted sky, its own glossy object and
// its own hue. The table lives here and nowhere else; `boop` is Boop's own voice (the quiet fallback, an unknown key).

extension SzExpertKey {
    /// The seven experts, in the council's order (Boop itself is not one of them).
    static var council: [SzExpertKey] { [.edzo, .szomnologus, .taplalkozo, .pszichologus, .doki, .drill, .antropologus] }

    var name: String {
        switch self {
        case .edzo: "Edző"
        case .szomnologus: "Szomnológus"
        case .taplalkozo: "Táplálkozó"
        case .pszichologus: "Pszichológus"
        case .doki: "Doki"
        case .drill: "Drill"
        case .antropologus: "Antropológus"
        case .boop: "Atlas"
        }
    }

    /// „az Edződ”, „a Szomnológusod” — the expert as Boop names it to him.
    var yours: String {
        switch self {
        case .edzo: "az Edződ"
        case .szomnologus: "a Szomnológusod"
        case .taplalkozo: "a Táplálkozód"
        case .pszichologus: "a Pszichológusod"
        case .doki: "a Dokid"
        case .drill: "a Drilled"
        case .antropologus: "az Antropológusod"
        case .boop: "Atlas"
        }
    }

    /// The glossy drawn object of the app's icon family (like the Heti tanulás target), top right of the card.
    var art: String {
        switch self {
        case .edzo: "kaja-edzes-dumbbell"
        case .szomnologus: "kaja-ikon-sleep"
        case .taplalkozo: "kaja-plants"
        case .pszichologus: "kaja-ikon-journal"
        case .doki: "kaja-ikon-heart-rate"
        case .drill: "kaja-ikon-target"
        case .antropologus: "kaja-ikon-facts"
        case .boop: "kaja-ikon-experts"
        }
    }

    /// Strong end (glow, filled dots).
    var hue: Color {
        switch self {
        case .edzo: VK.terheles
        case .szomnologus: Color(red: 0.27, green: 0.44, blue: 0.98)
        case .taplalkozo: VKHue.kaja.strong
        case .pszichologus: VK.alvas
        case .doki: Color(red: 0.12, green: 0.70, blue: 0.72)
        case .drill: Color(red: 0.86, green: 0.25, blue: 0.30)
        case .antropologus: Color(red: 0.80, green: 0.30, blue: 0.65)
        case .boop: Color(red: 0.42, green: 0.55, blue: 0.68)
        }
    }

    /// Light end (small text, outlines).
    var light: Color {
        switch self {
        case .edzo: VK.terheles2
        case .szomnologus: Color(red: 0.62, green: 0.75, blue: 1.00)
        case .taplalkozo: VKHue.kaja.light
        case .pszichologus: VK.alvas2
        case .doki: Color(red: 0.56, green: 0.93, blue: 0.90)
        case .drill: Color(red: 1.00, green: 0.62, blue: 0.62)
        case .antropologus: Color(red: 1.00, green: 0.68, blue: 0.88)
        case .boop: Color(red: 0.74, green: 0.84, blue: 0.94)
        }
    }

    /// The painted sky: a 3 × 3 mesh of deep tones of the expert's hue, like the page heroes.
    var sky: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .edzo:          // dawn: ember at the top right, dusk plum at the bottom
            return [c(0.30, 0.15, 0.12), c(0.42, 0.22, 0.10), c(0.56, 0.29, 0.10),
                    c(0.22, 0.13, 0.15), c(0.30, 0.17, 0.13), c(0.40, 0.21, 0.12),
                    c(0.12, 0.10, 0.13), c(0.15, 0.11, 0.12), c(0.18, 0.12, 0.12)]
        case .szomnologus:   // night: ink blue with a cold moonlit corner
            return [c(0.08, 0.10, 0.26), c(0.12, 0.16, 0.36), c(0.18, 0.24, 0.50),
                    c(0.07, 0.09, 0.20), c(0.10, 0.12, 0.28), c(0.13, 0.16, 0.36),
                    c(0.06, 0.07, 0.13), c(0.07, 0.08, 0.16), c(0.08, 0.09, 0.18)]
        case .taplalkozo:    // olive into moss
            return [c(0.12, 0.20, 0.08), c(0.18, 0.28, 0.08), c(0.26, 0.38, 0.10),
                    c(0.09, 0.16, 0.10), c(0.13, 0.22, 0.09), c(0.18, 0.28, 0.10),
                    c(0.07, 0.10, 0.08), c(0.08, 0.12, 0.08), c(0.09, 0.13, 0.09)]
        case .pszichologus:  // violet dusk
            return [c(0.17, 0.12, 0.30), c(0.24, 0.16, 0.42), c(0.32, 0.22, 0.56),
                    c(0.13, 0.10, 0.24), c(0.18, 0.13, 0.32), c(0.24, 0.17, 0.42),
                    c(0.08, 0.07, 0.14), c(0.10, 0.08, 0.17), c(0.12, 0.09, 0.19)]
        case .doki:          // cool teal
            return [c(0.06, 0.18, 0.20), c(0.07, 0.26, 0.28), c(0.09, 0.36, 0.38),
                    c(0.05, 0.14, 0.17), c(0.06, 0.20, 0.22), c(0.08, 0.27, 0.29),
                    c(0.05, 0.09, 0.11), c(0.05, 0.11, 0.13), c(0.06, 0.12, 0.14)]
        case .drill:         // barracks dawn: crimson into coal
            return [c(0.28, 0.08, 0.10), c(0.40, 0.11, 0.13), c(0.54, 0.14, 0.17),
                    c(0.20, 0.07, 0.09), c(0.28, 0.09, 0.11), c(0.38, 0.11, 0.14),
                    c(0.11, 0.06, 0.07), c(0.13, 0.06, 0.08), c(0.16, 0.07, 0.09)]
        case .antropologus:  // dusk rose: fuchsia into plum
            return [c(0.26, 0.10, 0.22), c(0.38, 0.13, 0.32), c(0.52, 0.17, 0.44),
                    c(0.19, 0.08, 0.17), c(0.27, 0.10, 0.24), c(0.36, 0.13, 0.32),
                    c(0.11, 0.06, 0.10), c(0.13, 0.07, 0.12), c(0.15, 0.08, 0.14)]
        case .boop:          // slate dawn
            return [c(0.12, 0.16, 0.22), c(0.17, 0.23, 0.32), c(0.24, 0.32, 0.44),
                    c(0.09, 0.12, 0.17), c(0.13, 0.17, 0.24), c(0.18, 0.24, 0.33),
                    c(0.07, 0.09, 0.12), c(0.08, 0.10, 0.14), c(0.09, 0.12, 0.16)]
        }
    }
}

/// The expert's small orb: its sky in a circle with its glossy object.
struct SzExpertOrb: View {
    let expert: SzExpertKey
    let size: CGFloat
    var body: some View {
        if VKLook.current.atlas {
            // Living Atlas (mezo-r36n9.415): the expert's fine-line icon on a quiet plate
            Circle().fill(VK.fg.opacity(0.10))
                .overlay(Circle().strokeBorder(VK.fg.opacity(0.22), lineWidth: 1))
                .overlay(ATDomainIcon(ATIcon.forArt(expert.art) ?? .expert, size: size * 0.58, color: VK.ink, accent: AT.sea))
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else { orb }
    }

    private var orb: some View {
        Circle()
            .fill(LinearGradient(colors: [expert.sky[2], expert.sky[6]], startPoint: .topTrailing, endPoint: .bottomLeading))
            .overlay(Circle().strokeBorder(expert.light.opacity(0.35), lineWidth: 1))
            .overlay(Image(expert.art).resizable().scaledToFit().frame(width: size * 0.66, height: size * 0.66))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
