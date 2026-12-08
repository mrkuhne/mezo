import SwiftUI

// The Kaja-minta look, app-wide (owner 2026-12-08, spec 2026-12-07-boop-vilagos-ujrahuzas §12; moved from the app's
// Kaja page into the kit in mezo-r36n9.288.22): the glass every card, row and tile sits on, its colour wash, the
// glossy 3D icon, the equalizer column and the mini score ring.

/// A card's glass (§12.2): a brighter rim catching light at the top-left, a soft white sheen, a light grey-white halo
/// and a drop shadow so it lifts off the dark ground.
public struct VKGlass: View {
    var radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    public init(radius: CGFloat = VK.cardRadius) { self.radius = radius }
    public var body: some View {
        if scheme == .light { VKPillow(radius: radius) }
        else if VKSpike.darkClassic { dark }
        else { VKPillow(radius: radius, dark: true) }
    }

    private var dark: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return         shape.fill(LinearGradient(colors: [VKGlassInk.fillTop, VKGlassInk.fillBottom], startPoint: .top, endPoint: .bottom))
            // sheen: a diagonal glint across the upper part
            .overlay(shape.fill(LinearGradient(stops: [.init(color: VKGlassInk.sheen, location: 0),
                                                       .init(color: .white.opacity(0.0), location: 0.45)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)))
            // rim: bright at the top-left, a second highlight bottom-right, quiet in between
            .overlay(shape.strokeBorder(LinearGradient(stops: [.init(color: VKGlassInk.rim0, location: 0),
                                                               .init(color: VKGlassInk.rim1, location: 0.35),
                                                               .init(color: VKGlassInk.rim2, location: 0.7),
                                                               .init(color: VKGlassInk.rim3, location: 1)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2))
            // halo + drop shadow (light: no glow, a soft grey lift instead)
            .background(shape.fill(Color.white.opacity(0.001))
                .shadow(color: VKGlassInk.halo, radius: 14, x: 0, y: 0)
                .shadow(color: VKGlassInk.drop, radius: 10, x: 0, y: 6))
            .accessibilityHidden(true)
    }
}

/// The light look's card (§13, owner 2026-12-08: the Bevel-like raised feel): an opaque white pillow — a bright top
/// rim, a glint from the top-left, a soft shade gathering inside the bottom edge, and a wide lavender-grey shadow
/// under it with a tight contact shadow, so it lifts off the pale ground the way the dark glass glows.
public struct VKPillow: View {
    var radius: CGFloat
    var dark: Bool
    public init(radius: CGFloat = VK.cardRadius, dark: Bool = false) { self.radius = radius; self.dark = dark }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let p = dark ? VKPillowPaint.dark : VKPillowPaint.light
        shape.fill(LinearGradient(colors: [p.top, p.bottom], startPoint: .top, endPoint: .bottom))
            // glint across the upper-left
            .overlay(shape.fill(LinearGradient(stops: [.init(color: p.glint, location: 0), .init(color: p.glint.opacity(0), location: 0.4)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)))
            // the inner shade along the bottom edge — the pillow's underside
            .overlay(shape.strokeBorder(LinearGradient(stops: [.init(color: p.underside.opacity(0), location: 0.55),
                                                               .init(color: p.underside, location: 1)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 8)
                .blur(radius: 5).clipShape(shape))
            // the bright top rim, then a hairline all round
            .overlay(shape.strokeBorder(LinearGradient(stops: [.init(color: p.rim, location: 0), .init(color: p.rim.opacity(0), location: 0.5)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1.5))
            .overlay(shape.strokeBorder(p.hairline, lineWidth: 0.6))
            .background(shape.fill(p.bottom)
                .shadow(color: p.halo, radius: 14, x: 0, y: 0)
                .shadow(color: p.shadow, radius: 18, x: 0, y: 10)
                .shadow(color: p.contact, radius: 1.5, x: 0, y: 1))
            .accessibilityHidden(true)
    }
}

/// The pillow's paint in each look (§13 light, §13.2 dark).
public struct VKPillowPaint: Sendable {
    let top, bottom, glint, underside, rim, hairline, halo, shadow, contact: Color
    static let light = VKPillowPaint(
        top: .white, bottom: Color(red: 0.962, green: 0.962, blue: 0.976), glint: .white,
        underside: Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.10), rim: .white,
        hairline: Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.07), halo: .clear,
        shadow: Color(red: 0.36, green: 0.33, blue: 0.55).opacity(0.16), contact: .black.opacity(0.06))
    static let dark = VKPillowPaint(
        top: Color(red: 0.205, green: 0.21, blue: 0.232), bottom: Color(red: 0.160, green: 0.165, blue: 0.182),
        glint: .white.opacity(0.07), underside: .black.opacity(0.35), rim: .white.opacity(0.24),
        hairline: .white.opacity(0.06), halo: Color(white: 0.85).opacity(0.06),
        shadow: .black.opacity(0.55), contact: .black.opacity(0.45))
}

/// Spike switches (simulator review only).
public enum VKSpike {
    /// `-vkDarkClassic YES`: the dark look's old see-through glass and flat dial, to compare with the pillow.
    public static var darkClassic: Bool { UserDefaults.standard.bool(forKey: "vkDarkClassic") }
}

/// The glass's layer colours in both looks (§12.2 dark; §13 light).
public enum VKGlassInk {
    public static let fillTop = Color.vk(.white.opacity(0.11), light: .white.opacity(0.92))
    public static let fillBottom = Color.vk(.white.opacity(0.04), light: .white.opacity(0.70))
    public static let sheen = Color.vk(.white.opacity(0.10), light: .white.opacity(0.60))
    public static let rim0 = Color.vk(.white.opacity(0.55), light: .white)
    public static let rim1 = Color.vk(.white.opacity(0.10), light: .black.opacity(0.05))
    public static let rim2 = Color.vk(.white.opacity(0.06), light: .black.opacity(0.06))
    public static let rim3 = Color.vk(.white.opacity(0.28), light: .black.opacity(0.10))
    public static let halo = Color.vk(Color(white: 0.85).opacity(0.16), light: .white.opacity(0.0))
    public static let drop = Color.vk(.black.opacity(0.45), light: Color(red: 0.20, green: 0.22, blue: 0.30).opacity(0.13))
    /// An unlit equalizer tick.
    public static let tickOff = Color.vk(.white.opacity(0.12), light: .black.opacity(0.09))
}

/// Content on the glass, the kit's standard card (§12.2 `KajaCard`).
public struct VKGlassCard<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    @ViewBuilder var content: Content
    public init(padding: CGFloat = 18, radius: CGFloat = VK.cardRadius, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.radius = radius; self.content = content()
    }
    public var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading).padding(padding).background { VKGlass(radius: radius) }
    }
}

extension View {
    /// A soft wash of colour under a card's glass, from one corner (§12.2): 22 % from top-leading for cards, 12–14 %
    /// from `.leading` for list rows, in the row's own hue.
    public func vkTint(_ color: Color, at corner: UnitPoint = .topLeading, strength: Double = 0.22,
                       radius: CGFloat = VK.cardRadius) -> some View {
        // the wash is clipped to the card's own corners: an unclipped gradient fill painted a square corner past the
        // rounded rim (mezo-r36n9.288.24)
        background(RadialGradient(colors: [color.opacity(strength), color.opacity(0)], center: corner, startRadius: 0, endRadius: 340)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous)))
    }
}

/// A bare glossy 3D icon (§12.6): the hand-drawn picture `kaja-<art>` from the app's asset catalog when there is one,
/// else a code-drawn gloss over the system glyph (a stand-in, never the target).
public struct VKGlossIcon: View {
    let symbol: String
    let hue: Color
    var size: CGFloat
    var art: String?

    /// Glyphs that have a drawn picture without naming one.
    public static let bySymbol: [String: String] = [
        "cup.and.saucer.fill": "meal-breakfast", "fork.knife": "meal-main", "mug.fill": "meal-drink",
        "takeoutbag.and.cup.and.straw.fill": "meal-snack", "book.closed.fill": "search-recipe",
        "arrow.counterclockwise": "search-usual", "cabinet.fill": "search-pantry",
    ]

    public init(symbol: String, hue: Color, size: CGFloat = 20, art: String? = nil) {
        self.symbol = symbol; self.hue = hue; self.size = size; self.art = art
    }

    public var body: some View {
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

/// One value as the dial's ticks stood up (§12.5 equalizer): short rounded dashes from the bottom, the lit ones
/// running from the hue's deep end to its light end with a soft glow, the rest dim grey.
public struct VKTickColumn: View {
    let fraction: Double?
    let color: Color
    var picked: Bool
    private let count = 20

    public init(fraction: Double?, color: Color, picked: Bool = false) {
        self.fraction = fraction; self.color = color; self.picked = picked
    }

    public var body: some View {
        Canvas { ctx, sz in
            let step = sz.height / CGFloat(count)
            let lit = fraction.map { f in f > 0 ? max(1, Int((f * Double(count)).rounded())) : 0 } ?? 0
            var glow = ctx
            glow.addFilter(.shadow(color: color.opacity(picked ? 0.9 : 0.55), radius: picked ? 6 : 4))
            let inset = sz.width * 0.14
            for i in 0..<count {
                let y = sz.height - step * (CGFloat(i) + 0.5)
                var p = Path()
                p.move(to: CGPoint(x: inset, y: y)); p.addLine(to: CGPoint(x: sz.width - inset, y: y))
                if i < lit {
                    let t = Double(i) / Double(max(count - 1, 1))
                    glow.stroke(p, with: .color(color.mix(with: .white, by: 0.08 + 0.4 * t)),
                                style: StrokeStyle(lineWidth: min(step * 0.5, 4), lineCap: .round))
                } else {
                    ctx.stroke(p, with: .color(VKGlassInk.tickOff), style: StrokeStyle(lineWidth: min(step * 0.42, 3), lineCap: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A small score ring with the number (§12.4): track 3.5 pt, the arc in the area's strong hue.
public struct VKMiniScore: View {
    let score: Int?
    var size: CGFloat
    var hue: Color
    public init(score: Int?, size: CGFloat = 34, hue: Color = VKHue.kaja.strong) {
        self.score = score; self.size = size; self.hue = hue
    }
    public var body: some View {
        ZStack {
            Circle().stroke(VK.track, lineWidth: 3.5)
            Circle().trim(from: 0, to: Double(score ?? 0) / 100)
                .stroke(hue, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text(score.map(String.init) ?? "–").font(.system(size: size * 0.34, weight: .semibold, design: .rounded))
                .monospacedDigit().foregroundStyle(VK.ink)
        }
        .frame(width: size, height: size)
    }
}
