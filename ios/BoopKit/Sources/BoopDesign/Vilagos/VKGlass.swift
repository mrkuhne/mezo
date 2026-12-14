import SwiftUI

// The Kaja-minta look, app-wide (owner 2026-12-08, spec 2026-12-07-boop-vilagos-ujrahuzas §12; moved from the app's
// Kaja page into the kit in mezo-r36n9.288.22): the glass every card, row and tile sits on, its colour wash, the
// glossy 3D icon, the equalizer column and the mini score ring.

/// A card's surface: the pillow of §13.3 in the current look (it replaced §12.2's see-through glass).
public struct VKGlass: View {
    var radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    public init(radius: CGFloat = VK.cardRadius) { self.radius = radius }
    public var body: some View { VKPillow(radius: radius, dark: scheme == .dark) }
}

/// The card in both looks (§13.3, owner 2026-12-08: the Bevel-like raised feel): an opaque pillow — a bright top
/// rim, a glint from the top-left, a soft shade gathering inside the bottom edge, and a wide lavender-grey shadow
/// under it with a tight contact shadow, so it lifts off the pale ground the way the dark glass glows.
public struct VKPillow: View {
    var radius: CGFloat
    var dark: Bool
    public init(radius: CGFloat = VK.cardRadius, dark: Bool = false) { self.radius = radius; self.dark = dark }
    @ViewBuilder public var body: some View {
        if VKSkin.atrium {
            VKCrystal(RoundedRectangle(cornerRadius: radius, style: .continuous), dark: dark)
        } else {
            pillow
        }
    }
    private var pillow: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let p = dark ? VKPillowPaint.dark : VKPillowPaint.light
        return shape.fill(LinearGradient(colors: [p.top, p.bottom], startPoint: .top, endPoint: .bottom))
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

/// Atrium round 2 (mezo-r36n9.428, owner: „sokkal áttetszőbb"): a block of clear, slightly milky glass the room's
/// photo shows through — a frosted face, a bright bevelled rim, the block's edge thickness visible under it, and a
/// soft shadow that falls only outside it (never darkening what is seen through the glass).
public struct VKCrystal<S: InsettableShape>: View {
    let shape: S
    var dark: Bool
    var depth: CGFloat
    /// Round 3/b demo control: 0 = round 3 as first shown, 1 = most contrast against the photo (frost, film, rim, glow,
    /// shadow and thickness all grow). Written by the app's contrast slider.
    @AppStorage("atriumContrast") private var contrast: Double = 0.62
    public init(_ shape: S, dark: Bool = false, depth: CGFloat = 6) { self.shape = shape; self.dark = dark; self.depth = depth }
    public var body: some View {
        let c = CGFloat(contrast)
        let d = depth * (1 + 0.9 * c)
        return ZStack {
            // the shadow, cut out under the block
            shape.fill(Color(hex: 0x4A3E28)).blur(radius: 16).offset(y: 10 + d).opacity(dark ? 0.55 : 0.15 + 0.22 * c)
                .mask { outside }
            // the block's thickness: its lower face catching the light, seen only outside the clear face
            shape.fill(LinearGradient(colors: [.white.opacity(dark ? 0.14 : 0.95), .white.opacity(dark ? 0.05 : 0.60)],
                                      startPoint: .top, endPoint: .bottom))
                .overlay(shape.strokeBorder(.white.opacity(dark ? 0.24 : 1), lineWidth: 1))
                .offset(x: d * 0.35, y: d)
                .mask { outside }
            // the face: real glass that blurs and bends the scene behind it (round 3, owner: „clean transparent glass”)
            face(c)
            // a faint milky film so type stays readable
            shape.fill(LinearGradient(colors: dark ? [.black.opacity(0.10), .black.opacity(0.22)]
                                                   : [.white.opacity(0.10 + 0.16 * c), .white.opacity(0.02 + 0.08 * c)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            // the reflections: a glint from the top-left and one diagonal streak across the slab
            shape.fill(LinearGradient(stops: [.init(color: .white.opacity(dark ? 0.12 : 0.50 + 0.30 * c), location: 0),
                                              .init(color: .white.opacity(0), location: 0.32),
                                              .init(color: .white.opacity(0), location: 0.52),
                                              .init(color: .white.opacity(dark ? 0.06 : 0.26 + 0.22 * c), location: 0.58),
                                              .init(color: .white.opacity(0), location: 0.66),
                                              .init(color: .white.opacity(0), location: 0.72),
                                              .init(color: .white.opacity(dark ? 0.04 : 0.16 + 0.12 * c), location: 0.75),
                                              .init(color: .white.opacity(0), location: 0.79)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            // the thick edge glowing from inside, as polished glass does
            shape.inset(by: 1.5).strokeBorder(.white.opacity(dark ? 0.16 : 0.60 + 0.35 * c), lineWidth: 5 + 3 * c).blur(radius: 3.5)
                .clipShape(shape)
            // the bevel: bright at the top-left edge, catching light again at the bottom-right
            shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(dark ? 0.60 : 1), location: 0),
                                                      .init(color: .white.opacity(dark ? 0.10 : 0.45), location: 0.5),
                                                      .init(color: .white.opacity(dark ? 0.34 : 0.95), location: 1)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.6 + 1.0 * c)
            shape.inset(by: 2.4).strokeBorder(.white.opacity(dark ? 0.10 : 0.45), lineWidth: 0.6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func face(_ c: CGFloat) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            // clear glass (it bends the photo) over a thin veil of frost (it softens it), so the tile reads as the
            // reference's see-through slab: neither a sharp window nor a white card
            ZStack {
                shape.fill(.ultraThinMaterial).opacity(dark ? 0.70 : 0.12 + 0.30 * c)
                Color.clear.glassEffect(.clear.tint(dark ? .black.opacity(0.20) : .white.opacity(0.04)), in: shape)
            }
        } else {
            shape.fill(.ultraThinMaterial).opacity(dark ? 1 : 0.6)
        }
    }

    /// Everything but the face, so what sits behind the clear glass never shows through it.
    private var outside: some View {
        Rectangle().padding(-80)
            .overlay { shape.blendMode(.destinationOut) }
            .compositingGroup()
    }
}

/// The pillow's paint in each look (§13 light, §13.2 dark).
public struct VKPillowPaint: Sendable {
    let top, bottom, glint, underside, rim, hairline, halo, shadow, contact: Color
    // Atrium (mezo-r36n9.428): the floor's quiet plates — warm ivory over the floor, a soft warm shadow, no halo.
    static let light = VKSkin.atrium ? VKPillowPaint(
        top: Color(hex: 0xFFFDF9), bottom: Color(hex: 0xF8F3EA), glint: .white,
        underside: Color(hex: 0x39402F).opacity(0.08), rim: .white,
        hairline: Color(hex: 0x1F2A24).opacity(0.07), halo: .clear,
        shadow: Color(hex: 0x39402F).opacity(0.12), contact: Color(hex: 0x39402F).opacity(0.06)) : VKPillowPaint(
        top: .white, bottom: Color(red: 0.962, green: 0.962, blue: 0.976), glint: .white,
        underside: Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.10), rim: .white,
        hairline: Color(red: 0.30, green: 0.28, blue: 0.45).opacity(0.07), halo: .clear,
        shadow: Color(red: 0.36, green: 0.33, blue: 0.55).opacity(0.16), contact: .black.opacity(0.06))
    static let dark = VKSkin.atrium ? VKPillowPaint(
        top: Color(hex: 0x222A26), bottom: Color(hex: 0x1C2320),
        glint: .white.opacity(0.05), underside: .black.opacity(0.35), rim: Color(hex: 0xF2EEE4).opacity(0.14),
        hairline: Color(hex: 0xF2EEE4).opacity(0.06), halo: .clear,
        shadow: .black.opacity(0.45), contact: .black.opacity(0.40)) : VKPillowPaint(
        top: Color(red: 0.205, green: 0.21, blue: 0.232), bottom: Color(red: 0.160, green: 0.165, blue: 0.182),
        glint: .white.opacity(0.07), underside: .black.opacity(0.35), rim: .white.opacity(0.24),
        hairline: .white.opacity(0.06), halo: Color(white: 0.85).opacity(0.06),
        shadow: .black.opacity(0.55), contact: .black.opacity(0.45))
}

/// Inks drawn on the glass in both looks.
public enum VKGlassInk {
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
            VKPicture(name).frame(width: size * 1.8, height: size * 1.8).accessibilityHidden(true)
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
