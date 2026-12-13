import SwiftUI

/// The lighting of a page's top panel (spec §11 „our own lighting"): deep tones of the page's hue(s), no pictures.
public enum VKHeroTone: Sendable {
    case ma, terheles, regeneracio, alvas, nodata
    /// Napló (`mezo-r36n9.288.5`): warm amber into plum — a lamp-lit page.
    case naplo
    /// Kaja (`mezo-r36n9.298`, §12.5): deep olive → moss → teal.
    case kaja

    /// Each deep tone with its light-mode answer: the same hue, lifted to a pastel that fades into the light ground
    /// towards the bottom row (§13), never an inverted colour.
    public var colors: [Color] {
        if GLLook.on { return VKHeroTone.glacier }
        return darkColors.enumerated().map { i, d in Color.vk(d.color, light: d.pastel(row: i / 3)) }
    }

    /// Under the Gleccser look (mezo-r36n9.430) every old top panel is the same cold sky: the page's hue lives in
    /// the redesigned pages' atmosphere instead.
    static let glacier: [Color] = [
        Color.vk(Color(hex: 0x0D2743), light: Color(hex: 0xCFE4F6)), Color.vk(Color(hex: 0x103258), light: Color(hex: 0xD6E8F7)),
        Color.vk(Color(hex: 0x123A66), light: Color(hex: 0xC6DFF5)),
        Color.vk(Color(hex: 0x0A2038), light: Color(hex: 0xDDECF8)), Color.vk(Color(hex: 0x0C2844), light: Color(hex: 0xE2EFFA)),
        Color.vk(Color(hex: 0x0D2C4C), light: Color(hex: 0xD8E9F8)),
        GL.ground, GL.ground, GL.ground,
    ]

    private struct Tone {
        let r, g, b: Double
        var color: Color { Color(red: r, green: g, blue: b) }
        func pastel(row: Int) -> Color {
            let m = max(r, g, b, 0.001)
            let strength = [0.46, 0.32, 0.12][min(row, 2)]
            let ground = (0.937, 0.937, 0.953)
            func lift(_ v: Double, _ base: Double) -> Double { base + (v / m - 1) * strength * (row == 2 ? 0.6 : 1) + (row == 2 ? 0 : 0.03) }
            return Color(red: min(1, lift(r, row == 2 ? ground.0 : 1)), green: min(1, lift(g, row == 2 ? ground.1 : 1)),
                         blue: min(1, lift(b, row == 2 ? ground.2 : 1)))
        }
    }

    private var darkColors: [Tone] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Tone { Tone(r: r, g: g, b: b) }
        switch self {
        case .ma:
            return [c(0.36, 0.20, 0.16), c(0.30, 0.18, 0.20), c(0.20, 0.17, 0.30),
                    c(0.42, 0.22, 0.17), c(0.22, 0.16, 0.19), c(0.16, 0.20, 0.24),
                    c(0.16, 0.12, 0.13), c(0.11, 0.10, 0.12), c(0.10, 0.12, 0.14)]
        case .regeneracio:
            return [c(0.08, 0.30, 0.22), c(0.07, 0.26, 0.26), c(0.24, 0.18, 0.12),
                    c(0.10, 0.34, 0.24), c(0.08, 0.20, 0.19), c(0.18, 0.15, 0.11),
                    c(0.07, 0.13, 0.11), c(0.06, 0.10, 0.10), c(0.10, 0.09, 0.08)]
        case .terheles:
            return [c(0.40, 0.20, 0.08), c(0.34, 0.17, 0.10), c(0.26, 0.14, 0.14),
                    c(0.44, 0.24, 0.10), c(0.24, 0.15, 0.11), c(0.18, 0.13, 0.14),
                    c(0.15, 0.10, 0.08), c(0.11, 0.09, 0.09), c(0.10, 0.09, 0.10)]
        case .alvas:
            return [c(0.18, 0.15, 0.40), c(0.14, 0.13, 0.32), c(0.22, 0.14, 0.30),
                    c(0.20, 0.17, 0.44), c(0.13, 0.12, 0.24), c(0.16, 0.12, 0.22),
                    c(0.09, 0.08, 0.15), c(0.08, 0.07, 0.11), c(0.09, 0.08, 0.11)]
        case .naplo:
            return [c(0.38, 0.24, 0.10), c(0.32, 0.18, 0.18), c(0.24, 0.14, 0.24),
                    c(0.40, 0.26, 0.12), c(0.22, 0.15, 0.17), c(0.18, 0.12, 0.20),
                    c(0.15, 0.11, 0.09), c(0.11, 0.09, 0.10), c(0.10, 0.08, 0.11)]
        case .kaja:
            return [c(0.22, 0.30, 0.08), c(0.16, 0.26, 0.10), c(0.08, 0.22, 0.22),
                    c(0.26, 0.34, 0.10), c(0.12, 0.19, 0.11), c(0.08, 0.16, 0.17),
                    c(0.10, 0.12, 0.07), c(0.08, 0.09, 0.08), c(0.07, 0.09, 0.10)]
        case .nodata:
            return [c(0.20, 0.20, 0.21), c(0.17, 0.17, 0.18), c(0.15, 0.15, 0.17),
                    c(0.21, 0.21, 0.22), c(0.14, 0.14, 0.15), c(0.13, 0.13, 0.14),
                    c(0.10, 0.10, 0.11), c(0.08, 0.08, 0.09), c(0.08, 0.08, 0.09)]
        }
    }
}

/// The page's top panel: only its bottom corners rounded (40), a 3 × 3 mesh of the tone, a 1 pt rim light at the
/// bottom, reaching up under the status bar. Use as `.background { VKHeroPanel(tone:) }` of the hero content.
public struct VKHeroPanel: View {
    let tone: VKHeroTone
    public init(tone: VKHeroTone) { self.tone = tone }
    public var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40, style: .continuous)
        shape.fill(MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.45], [1, 0.55], [0, 1], [0.5, 1], [1, 1],
        ], colors: tone.colors))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.clear, Color.vk(.white.opacity(0.12), light: .black.opacity(0.06))], startPoint: .top, endPoint: .bottom),
                                        lineWidth: 1))
            .padding(.top, -400)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
