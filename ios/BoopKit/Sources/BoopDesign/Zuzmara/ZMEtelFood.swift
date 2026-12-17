import SwiftUI

/// The drawn foods of Atlas · Zúzmara (mezo-r36n9.439): small, soft-shaded objects — gradients, a highlight, a soft
/// shadow on the ground — in the Codex mockup's manner. Colour lives in them (with the sky and the status marks).
/// `ZMFood.match` picks one from a food's or meal's name the way the classic Étel room picks its drawing
/// (`etelFoodArt`): words in the name first, the noun before its attributes, then what the meal was for; a plain bowl
/// when nothing is known. Every drawing is decoration: hidden from VoiceOver.
public enum ZMFood: String, CaseIterable, Sendable {
    case porridge, oats, yoghurt, rice, drumstick, fish, broccoli, apple, blueberries, bread, egg
    case soup, salad, pasta, drink, nuts, pancake, cheese, bowl
    // the score factors' objects (they are also foods a name may ask for)
    case leaf, carrot, clock, water, salt, sugar, moon, wine, fries, box, pill, sausage, peak

    /// The words that pick a drawing (folded: no accents, lower case); the first match wins. A word of five letters or
    /// more may sit inside a longer one („zabkasa" holds „kasa"); a shorter one must start the word.
    static let words: [(ZMFood, [String])] = [
        (.pancake, ["palacsinta", "goffri", "gofri"]),
        (.soup, ["leves", "ragu", "curry", "porkolt", "fozelek"]),
        (.salad, ["salata"]),
        (.fish, ["lazac", "hal", "tonhal", "rak", "pisztrang", "tokehal"]),
        (.pasta, ["teszta", "spagetti", "lasagne", "makaroni", "penne"]),
        (.rice, ["rizs", "rizott", "sushi", "bulgur", "kuszkusz", "quinoa"]),
        (.sausage, ["kolbasz", "virsli", "szalami", "sonka", "bacon", "szalonna"]),
        (.fries, ["hasab", "chips", "pommes"]),
        (.drumstick, ["csirke", "pulyka", "hus", "marha", "sertes", "comb", "kacsa", "borju"]),
        (.egg, ["tojas", "rantotta", "omlett"]),
        (.porridge, ["zabkasa", "kasa", "granola", "chia", "puding", "muzli"]),
        (.oats, ["zabpehely", "zab", "gabona", "korpa"]),
        (.yoghurt, ["joghurt", "turo", "kefir", "skyr", "tej"]),
        (.cheese, ["sajt", "mozzarella", "feta", "parmezan"]),
        (.drink, ["turmix", "kave", "tea", "shake", "smoothie", "ital", "kakao"]),
        (.water, ["viz", "asvanyviz"]),
        (.nuts, ["mogyoro", "mandula", "dio", "mag", "kesu", "pisztacia"]),
        (.bread, ["kenyer", "pirit", "szendvics", "wrap", "kifli", "zsemle", "bagett", "tortilla"]),
        (.blueberries, ["afonya", "bogyo", "malna", "eper", "szeder", "ribizli"]),
        (.broccoli, ["brokkoli", "zoldseg", "spenot", "karfiol", "cukkini", "borso", "uborka"]),
        (.carrot, ["repa", "sargarepa"]),
        (.wine, ["bor", "pezsgo", "sor"]),
        (.apple, ["alma", "gyumolcs", "banan", "korte", "narancs", "barack", "szilva", "szolo"]),
    ]

    /// The drawing for a name: words first (the noun before „-s", „-val" attributes), then the meal's slot
    /// (`breakfast`, `lunch`, `dinner`, `snack`, `drink`), else the plain bowl.
    public static func match(_ name: String, slot: String? = nil) -> ZMFood {
        if slot == "drink" { return .drink }
        let t = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "hu_HU"))
        // words that only start like a food word
        let alike = ["rakott", "magyar", "halloumi", "teljes", "tejfol", "teli", "husz"]
        let parts = t.split(whereSeparator: { !$0.isLetter }).filter { p in !alike.contains { p.hasPrefix($0) } }
        func hit(_ part: Substring) -> ZMFood? {
            words.first { $0.1.contains { $0.count >= 5 ? part.contains($0) : part.hasPrefix($0) } }?.0
        }
        // the noun carries the dish: „Csirkés tészta" is pasta, „Túrós zabkása áfonyával" is porridge
        let nouns = parts.filter { p in p.hasSuffix("leves") || !["s", "val", "vel", "al", "el"].contains { p.hasSuffix($0) } }
        for part in nouns + parts { if let h = hit(part) { return h } }
        return switch slot {
        case "breakfast": .porridge
        case "lunch": .drumstick
        case "dinner": .salad
        case "snack": .apple
        default: .bowl
        }
    }
}

/// One drawn food, square, `size` points. Draws once (a still Canvas); no motion.
public struct ZMFoodView: View {
    let food: ZMFood
    let size: CGFloat
    let shadow: Bool
    @Environment(\.colorScheme) private var scheme

    public init(_ food: ZMFood, size: CGFloat = 64, shadow: Bool = true) {
        self.food = food; self.size = size; self.shadow = shadow
    }

    public var body: some View {
        let dark = scheme == .dark
        Canvas { ctx, sz in
            var c = ctx
            c.scaleBy(x: sz.width / 100, y: sz.height / 100)
            ZMFoodPainter(dark: dark).draw(food, shadow: shadow, in: &c)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - the painter (a 100 × 100 world, ground at y ≈ 88)

struct ZMFoodPainter {
    let dark: Bool

    private func h(_ v: UInt32, _ a: Double = 1) -> Color { ZM.hex(v, a) }
    private func lin(_ colors: [Color], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b)
    }
    private func rad(_ colors: [Color], _ c: CGPoint, _ r: CGFloat) -> GraphicsContext.Shading {
        .radialGradient(Gradient(colors: colors), center: c, startRadius: 0, endRadius: r)
    }
    private func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    func draw(_ food: ZMFood, shadow: Bool, in ctx: inout GraphicsContext) {
        if shadow { ground(&ctx, width: food == .fish || food == .bread ? 36 : 30) }
        switch food {
        case .porridge: porridge(&ctx)
        case .oats: oats(&ctx)
        case .yoghurt: yoghurt(&ctx)
        case .rice: rice(&ctx)
        case .drumstick: drumstick(&ctx)
        case .fish: fish(&ctx)
        case .broccoli: broccoli(&ctx)
        case .apple: apple(&ctx)
        case .blueberries: blueberries(&ctx)
        case .bread: bread(&ctx)
        case .egg: egg(&ctx)
        case .soup: soup(&ctx)
        case .salad: salad(&ctx)
        case .pasta: pasta(&ctx)
        case .drink: drink(&ctx)
        case .nuts: nuts(&ctx)
        case .pancake: pancake(&ctx)
        case .cheese: cheese(&ctx)
        case .bowl: plainBowl(&ctx)
        case .leaf: bigLeaf(&ctx)
        case .carrot: carrot(&ctx)
        case .clock: clock(&ctx)
        case .water: water(&ctx)
        case .salt: salt(&ctx)
        case .sugar: sugar(&ctx)
        case .moon: moon(&ctx)
        case .wine: wine(&ctx)
        case .fries: fries(&ctx)
        case .box: box(&ctx)
        case .pill: pill(&ctx)
        case .sausage: sausage(&ctx)
        case .peak: peak(&ctx)
        }
    }

    /// A soft shadow under the object.
    private func ground(_ ctx: inout GraphicsContext, width: CGFloat) {
        var s = ctx
        s.addFilter(.blur(radius: 2.2))
        s.fill(oval(50, 89, width, 4.2), with: .color(h(dark ? 0x000000 : 0x163550, dark ? 0.45 : 0.16)))
    }

    /// A gloss stroke (the light from the upper left).
    private func gloss(_ ctx: inout GraphicsContext, _ p: Path, width: CGFloat = 2.6, opacity: Double = 0.55) {
        ctx.stroke(p, with: .color(.white.opacity(opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    // MARK: the bowl family

    /// A bowl: foot, body, rim; `fill` draws what sits in it (clipped inside the rim ellipse).
    private func bowl(_ ctx: inout GraphicsContext, body: [Color], rim: Color, inner: Color, top: CGFloat = 50,
                      fill: (inout GraphicsContext) -> Void) {
        var b = Path()
        b.move(to: P(13, top))
        b.addCurve(to: P(50, 86), control1: P(14, top + 26), control2: P(30, 86))
        b.addCurve(to: P(87, top), control1: P(70, 86), control2: P(86, top + 26))
        b.closeSubpath()
        ctx.fill(Path(roundedRect: CGRect(x: 38, y: 82, width: 24, height: 5), cornerRadius: 2.5), with: .color(body.last!.opacity(0.9)))
        ctx.fill(b, with: lin(body, P(20, top), P(70, 88)))
        ctx.fill(oval(50, top, 37, 9.5), with: .color(rim))
        ctx.fill(oval(50, top + 0.8, 33, 7.2), with: .color(inner))
        var inside = ctx
        inside.clip(to: oval(50, top - 1, 33, 9))
        fill(&inside)
        var g = Path()
        g.move(to: P(22, top + 10)); g.addQuadCurve(to: P(36, top + 28), control: P(23, top + 22))
        gloss(&ctx, g, width: 3, opacity: 0.45)
    }

    private func porridge(_ ctx: inout GraphicsContext) {
        bowl(&ctx, body: [h(0xF7A589), h(0xE8735B), h(0xC85443)], rim: h(0xFBD2C2), inner: h(0xF2DDB2)) { c in
            c.fill(oval(50, 52, 33, 8), with: lin([h(0xF7E6C2), h(0xE6C792)], P(30, 44), P(60, 58)))
        }
        berry(&ctx, 38, 45, 6.2, [h(0x6D82C2), h(0x3B4D8F), h(0x26335F)])
        berry(&ctx, 50, 41, 6.6, [h(0xF2685E), h(0xD33B3B), h(0x9E2228)])
        berry(&ctx, 62, 46, 6.0, [h(0x6D82C2), h(0x3B4D8F), h(0x26335F)])
        leaf(&ctx, at: P(55, 35), angle: -40, length: 14, colors: [h(0x8BC86A), h(0x4E9A4A)])
    }

    private func rice(_ ctx: inout GraphicsContext) {
        var heap = Path()
        heap.move(to: P(18, 52)); heap.addCurve(to: P(82, 52), control1: P(26, 24), control2: P(74, 24))
        heap.closeSubpath()
        ctx.fill(heap, with: lin([h(0xFFFFFF), h(0xF1E8D4)], P(40, 30), P(60, 54)))
        for i in 0..<38 {
            let x = 24 + CGFloat((i * 37) % 52), y = 34 + CGFloat((i * 13) % 17) + abs(x - 50) * 0.22
            let r = Path(roundedRect: CGRect(x: -3.2, y: -1.3, width: 6.4, height: 2.6), cornerRadius: 1.3)
                .applying(CGAffineTransform(rotationAngle: CGFloat((i * 47) % 180) * .pi / 180))
                .applying(CGAffineTransform(translationX: x, y: y))
            ctx.fill(r, with: .color(i % 3 == 0 ? h(0xE3D2AC) : h(0xFFFCF2)))
        }
        var b = Path()
        b.move(to: P(13, 52))
        b.addCurve(to: P(50, 86), control1: P(14, 78), control2: P(30, 86))
        b.addCurve(to: P(87, 52), control1: P(70, 86), control2: P(86, 78))
        b.closeSubpath()
        ctx.fill(Path(roundedRect: CGRect(x: 38, y: 82, width: 24, height: 5), cornerRadius: 2.5), with: .color(h(0x3F6A92)))
        ctx.fill(b, with: lin([h(0x9CC0DE), h(0x6693BC), h(0x3F6A92)], P(20, 52), P(70, 88)))
        ctx.stroke(Path { p in p.move(to: P(14, 52)); p.addQuadCurve(to: P(86, 52), control: P(50, 66)) },
                   with: .color(h(0xE6F1F9)), lineWidth: 2.4)
        var g = Path(); g.move(to: P(22, 62)); g.addQuadCurve(to: P(36, 79), control: P(24, 74))
        gloss(&ctx, g, width: 3, opacity: 0.45)
    }

    private func soup(_ ctx: inout GraphicsContext) {
        bowl(&ctx, body: [h(0xF4F8FB), h(0xC9DAE7), h(0x8FA9BE)], rim: h(0xFFFFFF), inner: h(0xE7884A)) { c in
            c.fill(oval(50, 52, 33, 8), with: lin([h(0xF3A15E), h(0xD8682F)], P(30, 44), P(60, 58)))
            for (x, y) in [(40.0, 49.0), (56.0, 51.0), (48.0, 54.0)] {
                c.fill(oval(x, y, 3.2, 1.6), with: .color(h(0xFFD9A8, 0.8)))
            }
            c.fill(oval(62, 48, 2.6, 1.4), with: .color(h(0x5C9A4E)))
            c.fill(oval(36, 53, 2.4, 1.3), with: .color(h(0x5C9A4E)))
        }
        ctx.stroke(Path { p in p.move(to: P(66, 47)); p.addLine(to: P(88, 24)) }, with: .color(h(0x7C93A6)),
                   style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        ctx.stroke(Path { p in p.move(to: P(66, 46)); p.addLine(to: P(88, 23)) }, with: .color(h(0xE4EEF5)),
                   style: StrokeStyle(lineWidth: 2, lineCap: .round))
        steam(&ctx)
    }

    private func salad(_ ctx: inout GraphicsContext) {
        bowl(&ctx, body: [h(0xD9EFE4), h(0x9FD0BA), h(0x5E9F86)], rim: h(0xF1FAF5), inner: h(0x6FB463)) { c in
            c.fill(oval(50, 52, 33, 8), with: lin([h(0x8DCB70), h(0x4E9A45)], P(30, 44), P(60, 58)))
        }
        // leaves rising out of the bowl, a tomato and an egg slice among them
        for (i, a) in [-55.0, -22.0, 12.0, 40.0, -2.0].enumerated() {
            leaf(&ctx, at: P(32 + CGFloat(i) * 8, 52), angle: a - 90, length: 22 - CGFloat(i % 2) * 5,
                 colors: i % 2 == 0 ? [h(0xA6D877), h(0x4F9A45)] : [h(0x7CC36A), h(0x2F7A3E)])
        }
        berry(&ctx, 62, 44, 6.5, [h(0xFF8A70), h(0xE4473A), h(0xA82A22)])
        ctx.fill(oval(40, 46, 5.5, 3.4), with: .color(.white))
        ctx.fill(oval(40, 46, 2.6, 1.8), with: .color(h(0xF6C04A)))
        // the front of the rim over the leaves' feet
        var front = Path()
        front.addArc(center: .zero, radius: 1, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        ctx.stroke(front.applying(CGAffineTransform(a: 37, b: 0, c: 0, d: 9.5, tx: 50, ty: 50)),
                   with: .color(h(0xF1FAF5)), lineWidth: 3)
    }

    private func plainBowl(_ ctx: inout GraphicsContext) {
        bowl(&ctx, body: [h(0xFFFFFF), h(0xD4E3EE), h(0x9AB4C9)], rim: h(0xFFFFFF), inner: h(0xDCE8F1)) { c in
            c.fill(oval(50, 54, 33, 8), with: lin([h(0xC7D9E6), h(0xEEF4F8)], P(30, 46), P(60, 60)))
        }
        steam(&ctx)
    }

    private func steam(_ ctx: inout GraphicsContext) {
        for (i, x) in [42.0, 52.0, 62.0].enumerated() {
            var p = Path()
            p.move(to: P(x, 38 - CGFloat(i % 2) * 2))
            p.addCurve(to: P(x, 18), control1: P(x - 6, 31), control2: P(x + 6, 25))
            ctx.stroke(p, with: .color((dark ? Color.white : h(0x6F8BA3)).opacity(dark ? 0.35 : 0.4)),
                       style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
    }

    // MARK: berries, fruit, veg

    private func berry(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: [Color]) {
        ctx.fill(oval(x, y, r, r), with: rad(c, P(x - r * 0.35, y - r * 0.4), r * 1.5))
        ctx.fill(oval(x - r * 0.35, y - r * 0.4, r * 0.28, r * 0.22), with: .color(.white.opacity(0.75)))
    }

    private func leaf(_ ctx: inout GraphicsContext, at o: CGPoint, angle: Double, length l: CGFloat, colors: [Color]) {
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: P(l, 0), control: P(l * 0.5, -l * 0.42))
        p.addQuadCurve(to: .zero, control: P(l * 0.5, l * 0.42))
        let t = CGAffineTransform(translationX: o.x, y: o.y).rotated(by: angle * .pi / 180)
        ctx.fill(p.applying(t), with: lin(colors, o, P(o.x + l * 0.6, o.y + l * 0.3)))
        var vein = Path(); vein.move(to: P(l * 0.1, 0)); vein.addLine(to: P(l * 0.85, 0))
        ctx.stroke(vein.applying(t), with: .color(.white.opacity(0.35)), lineWidth: 0.9)
    }

    private func blueberries(_ ctx: inout GraphicsContext) {
        let pts: [(CGFloat, CGFloat)] = [(40, 46), (58, 42), (31, 60), (49, 59), (66, 57), (39, 74), (57, 74), (73, 71), (24, 74)]
        for (i, (x, y)) in pts.enumerated() {
            let c = i % 2 == 0 ? [h(0x7D93CF), h(0x46599B), h(0x263666)] : [h(0x6A80BE), h(0x3A4C8A), h(0x1F2D57)]
            berry(&ctx, x, y, 10.5, c)
            ctx.stroke(Path { p in
                for k in 0..<5 {
                    let a = Double(k) / 5 * 2 * .pi
                    p.move(to: P(x + 2, y - 1)); p.addLine(to: P(x + 2 + cos(a) * 2.4, y - 1 + sin(a) * 2.4))
                } }, with: .color(h(0x1A2547)), lineWidth: 1)
        }
    }

    private func apple(_ ctx: inout GraphicsContext) {
        var a = Path()
        a.move(to: P(50, 34))
        a.addCurve(to: P(22, 58), control1: P(36, 24), control2: P(20, 36))
        a.addCurve(to: P(50, 87), control1: P(24, 78), control2: P(38, 90))
        a.addCurve(to: P(78, 58), control1: P(62, 90), control2: P(76, 78))
        a.addCurve(to: P(50, 34), control1: P(80, 36), control2: P(64, 24))
        a.closeSubpath()
        ctx.fill(a, with: rad([h(0xFF7A6E), h(0xE03B3B), h(0xA51F28)], P(38, 46), 46))
        ctx.stroke(Path { p in p.move(to: P(50, 36)); p.addQuadCurve(to: P(54, 18), control: P(49, 26)) },
                   with: .color(h(0x6B4A2E)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        leaf(&ctx, at: P(53, 24), angle: -20, length: 17, colors: [h(0x9BD27A), h(0x3F8A3F)])
        ctx.fill(oval(34, 50, 4.5, 7), with: .color(.white.opacity(0.55)))
    }

    private func broccoli(_ ctx: inout GraphicsContext) {
        var stem = Path()
        stem.move(to: P(44, 86)); stem.addLine(to: P(47, 56)); stem.addLine(to: P(53, 56)); stem.addLine(to: P(57, 86))
        stem.closeSubpath()
        ctx.fill(stem, with: lin([h(0xC7E3A6), h(0x86B868)], P(44, 60), P(58, 86)))
        for (x, y) in [(36.0, 58.0), (50.0, 54.0), (64.0, 58.0)] {
            ctx.stroke(Path { p in p.move(to: P(50, 72)); p.addLine(to: P(x, y)) }, with: .color(h(0x96C277)), lineWidth: 5)
        }
        let heads: [(CGFloat, CGFloat, CGFloat)] = [(30, 48, 12), (70, 48, 12), (40, 36, 13), (60, 36, 13), (50, 28, 12), (50, 48, 13)]
        for (i, (x, y, r)) in heads.enumerated() {
            ctx.fill(oval(x, y, r, r), with: rad(i % 2 == 0 ? [h(0x86C072), h(0x4C8A4E), h(0x2F643A)]
                                                        : [h(0x95CB7C), h(0x5A9A55), h(0x386F40)], P(x - 4, y - 5), r * 1.5))
            ctx.fill(oval(x - 4, y - 5, 3, 2.2), with: .color(.white.opacity(0.4)))
        }
    }

    // MARK: grains, bread

    private func oats(_ ctx: inout GraphicsContext) {
        ctx.stroke(Path { p in p.move(to: P(50, 86)); p.addQuadCurve(to: P(50, 22), control: P(52, 56)) },
                   with: .color(h(0xC99A3E)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        let grain = [h(0xFBE08A), h(0xF0B945), h(0xC98A26)]
        for i in 0..<4 {
            let y = 32 + CGFloat(i) * 12
            for side in [-1.0, 1.0] {
                let g = Path(ellipseIn: CGRect(x: -5.5, y: -9, width: 11, height: 18))
                    .applying(CGAffineTransform(rotationAngle: CGFloat(side) * 0.55))
                    .applying(CGAffineTransform(translationX: 50 + CGFloat(side) * 9, y: y))
                ctx.fill(g, with: lin(grain, P(45, y - 9), P(55, y + 9)))
                ctx.fill(oval(50 + CGFloat(side) * 9 - 1.8, y - 4, 1.6, 3), with: .color(.white.opacity(0.6)))
            }
        }
        ctx.fill(oval(50, 19, 5, 9), with: lin(grain, P(45, 10), P(55, 28)))
        ctx.fill(oval(48.5, 15, 1.4, 2.6), with: .color(.white.opacity(0.6)))
    }

    private func bread(_ ctx: inout GraphicsContext) {
        var crust = Path()
        crust.move(to: P(18, 86)); crust.addLine(to: P(18, 50))
        crust.addCurve(to: P(50, 22), control1: P(8, 30), control2: P(30, 20))
        crust.addCurve(to: P(82, 50), control1: P(70, 20), control2: P(92, 30))
        crust.addLine(to: P(82, 86)); crust.closeSubpath()
        ctx.fill(crust, with: lin([h(0xE6AE6A), h(0xC27F3C), h(0x9A5E2A)], P(30, 24), P(70, 86)))
        var crumb = Path()
        crumb.move(to: P(23, 83)); crumb.addLine(to: P(23, 51))
        crumb.addCurve(to: P(50, 28), control1: P(16, 34), control2: P(33, 27))
        crumb.addCurve(to: P(77, 51), control1: P(67, 27), control2: P(84, 34))
        crumb.addLine(to: P(77, 83)); crumb.closeSubpath()
        ctx.fill(crumb, with: lin([h(0xFFF4DA), h(0xF3DDAE)], P(30, 30), P(70, 84)))
        for (x, y) in [(36.0, 48.0), (58.0, 42.0), (46.0, 64.0), (64.0, 70.0), (32.0, 72.0)] {
            ctx.fill(oval(x, y, 1.8, 1.2), with: .color(h(0xD9BC85)))
        }
    }

    private func pancake(_ ctx: inout GraphicsContext) {
        ctx.fill(oval(50, 80, 40, 7), with: .color(h(0xF3F7FA)))
        ctx.stroke(oval(50, 80, 40, 7), with: .color(h(0xB9CCDB)), lineWidth: 1)
        for i in 0..<4 {
            let y = 72 - CGFloat(i) * 9
            ctx.fill(oval(50, y + 2, 32, 7), with: .color(h(0xB8732F)))
            ctx.fill(oval(50, y, 32, 7), with: lin([h(0xF6C477), h(0xE29A45)], P(30, y - 6), P(60, y + 6)))
        }
        var syrup = Path()
        syrup.move(to: P(26, 44)); syrup.addQuadCurve(to: P(74, 44), control: P(50, 58))
        syrup.addQuadCurve(to: P(26, 44), control: P(50, 32))
        ctx.fill(syrup, with: .color(h(0xA9561C, 0.85)))
        ctx.stroke(Path { p in p.move(to: P(30, 47)); p.addQuadCurve(to: P(32, 58), control: P(29, 54)) }, with: .color(h(0xA9561C, 0.85)),
                   style: StrokeStyle(lineWidth: 3, lineCap: .round))
        berry(&ctx, 46, 40, 5, [h(0x7D93CF), h(0x46599B), h(0x263666)])
        berry(&ctx, 56, 41, 5, [h(0xF2685E), h(0xD33B3B), h(0x9E2228)])
    }

    // MARK: dairy, egg, cheese, nuts, drink

    private func yoghurt(_ ctx: inout GraphicsContext) {
        var cup = Path()
        cup.move(to: P(26, 40)); cup.addLine(to: P(74, 40)); cup.addLine(to: P(69, 84))
        cup.addQuadCurve(to: P(31, 84), control: P(50, 89)); cup.closeSubpath()
        ctx.fill(cup, with: lin([h(0xFFFFFF), h(0xE6EEF3), h(0xC4D3DE)], P(26, 40), P(74, 84)))
        var band = Path()
        band.move(to: P(28, 58)); band.addLine(to: P(72, 58)); band.addLine(to: P(70, 76)); band.addLine(to: P(30, 76)); band.closeSubpath()
        ctx.fill(band, with: lin([h(0x9FE0CC), h(0x5DB39C)], P(28, 58), P(72, 76)))
        ctx.fill(oval(50, 40, 25, 6), with: lin([h(0xFFFCF4), h(0xF1E6CF)], P(30, 36), P(70, 46)))
        ctx.stroke(oval(50, 40, 25, 6), with: .color(h(0xD6E2EA)), lineWidth: 1)
        berry(&ctx, 43, 36, 4.6, [h(0x7D93CF), h(0x46599B), h(0x263666)])
        berry(&ctx, 55, 35, 4.6, [h(0xF2685E), h(0xD33B3B), h(0x9E2228)])
        var g = Path(); g.move(to: P(33, 46)); g.addLine(to: P(36, 80))
        gloss(&ctx, g, width: 2.6, opacity: 0.7)
    }

    private func egg(_ ctx: inout GraphicsContext) {
        ctx.fill(oval(50, 70, 40, 12), with: lin([h(0xFFFFFF), h(0xD5E2EC)], P(30, 60), P(70, 82)))
        ctx.stroke(oval(50, 70, 40, 12), with: .color(h(0xB6C9D8)), lineWidth: 1)
        var white = Path()
        white.move(to: P(24, 66))
        white.addCurve(to: P(48, 52), control1: P(22, 56), control2: P(36, 50))
        white.addCurve(to: P(76, 62), control1: P(62, 52), control2: P(80, 54))
        white.addCurve(to: P(50, 78), control1: P(74, 74), control2: P(60, 80))
        white.addCurve(to: P(24, 66), control1: P(36, 78), control2: P(24, 74))
        ctx.fill(white, with: lin([h(0xFFFFFF), h(0xEEF2F5)], P(30, 52), P(60, 78)))
        ctx.fill(oval(50, 64, 10, 7.5), with: rad([h(0xFFE08A), h(0xF7B53A), h(0xE08F1E)], P(47, 61), 12))
        ctx.fill(oval(47, 61.5, 3, 1.8), with: .color(.white.opacity(0.75)))
    }

    private func cheese(_ ctx: inout GraphicsContext) {
        var top = Path()
        top.move(to: P(18, 56)); top.addLine(to: P(66, 36)); top.addLine(to: P(84, 52)); top.closeSubpath()
        var side = Path()
        side.move(to: P(18, 56)); side.addLine(to: P(84, 52)); side.addLine(to: P(84, 80)); side.addLine(to: P(18, 84)); side.closeSubpath()
        ctx.fill(side, with: lin([h(0xF8C94E), h(0xE3A72A)], P(18, 56), P(84, 84)))
        ctx.fill(top, with: lin([h(0xFFE89A), h(0xF7CF58)], P(30, 40), P(80, 56)))
        for (x, y, r) in [(34.0, 68.0, 4.0), (56.0, 72.0, 3.0), (70.0, 62.0, 3.5), (46.0, 50.0, 2.5)] {
            ctx.fill(oval(x, y, r, r * 0.8), with: .color(h(0xC98E1C, 0.7)))
        }
    }

    private func nuts(_ ctx: inout GraphicsContext) {
        let ns: [(CGFloat, CGFloat, Double)] = [(36, 66, -30), (58, 62, 20), (46, 78, 70), (68, 78, -10), (30, 82, 15)]
        for (x, y, a) in ns {
            var n = Path()
            n.move(to: P(0, -13)); n.addQuadCurve(to: P(0, 13), control: P(16, 0)); n.addQuadCurve(to: P(0, -13), control: P(-16, 0))
            let t = CGAffineTransform(translationX: x, y: y).rotated(by: a * .pi / 180)
            ctx.fill(n.applying(t), with: lin([h(0xD9A36A), h(0xA86C35), h(0x7A4A22)], P(x - 6, y - 10), P(x + 6, y + 10)))
            var v = Path(); v.move(to: P(0, -9)); v.addQuadCurve(to: P(0, 9), control: P(3, 0))
            ctx.stroke(v.applying(t), with: .color(h(0x6D421E, 0.5)), lineWidth: 1)
            var g = Path(); g.move(to: P(-3, -7)); g.addQuadCurve(to: P(-3, 4), control: P(-6, -2))
            gloss(&ctx, g.applying(t), width: 1.6, opacity: 0.5)
        }
    }

    private func drink(_ ctx: inout GraphicsContext) {
        var glass = Path()
        glass.move(to: P(30, 26)); glass.addLine(to: P(70, 26)); glass.addLine(to: P(65, 84)); glass.addLine(to: P(35, 84)); glass.closeSubpath()
        var liquid = Path()
        liquid.move(to: P(32, 40)); liquid.addLine(to: P(68, 40)); liquid.addLine(to: P(64.5, 82)); liquid.addLine(to: P(35.5, 82)); liquid.closeSubpath()
        ctx.stroke(Path { p in p.move(to: P(58, 70)); p.addLine(to: P(66, 12)); p.addLine(to: P(76, 8)) },
                   with: .color(h(0x5E8DB8)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
        ctx.fill(liquid, with: lin([h(0xF6A6B8), h(0xE06A88), h(0xB8496A)], P(32, 40), P(68, 82)))
        ctx.fill(oval(50, 40, 18, 3), with: .color(h(0xFFD0DB)))
        ctx.fill(glass, with: .color(.white.opacity(dark ? 0.10 : 0.22)))
        ctx.stroke(glass, with: .color(h(0xB8CCDC)), lineWidth: 1.4)
        var g = Path(); g.move(to: P(36, 32)); g.addLine(to: P(39, 78))
        gloss(&ctx, g, width: 2.4, opacity: 0.7)
        berry(&ctx, 40, 24, 5, [h(0xF2685E), h(0xD33B3B), h(0x9E2228)])
    }

    // MARK: meat, fish, pasta

    private func drumstick(_ ctx: inout GraphicsContext) {
        ctx.stroke(Path { p in p.move(to: P(56, 58)); p.addLine(to: P(74, 76)) }, with: .color(h(0xEFE6D6)),
                   style: StrokeStyle(lineWidth: 7, lineCap: .round))
        for (dx, dy) in [(-3.5, 3.5), (3.5, -3.5)] {
            ctx.fill(oval(77 + dx, 79 + dy, 5.2, 5.2), with: rad([h(0xFFFFFF), h(0xE3D8C4)], P(75 + dx, 77 + dy), 7))
        }
        var meat = Path()
        meat.move(to: P(60, 62))
        meat.addCurve(to: P(28, 64), control1: P(52, 72), control2: P(36, 74))
        meat.addCurve(to: P(30, 28), control1: P(16, 54), control2: P(16, 36))
        meat.addCurve(to: P(62, 34), control1: P(42, 18), control2: P(60, 20))
        meat.addCurve(to: P(60, 62), control1: P(66, 44), control2: P(64, 54))
        meat.closeSubpath()
        ctx.fill(meat, with: rad([h(0xE7A866), h(0xC07A3A), h(0x8E4F22)], P(36, 36), 40))
        for (x, y) in [(40.0, 46.0), (50.0, 38.0), (34.0, 56.0), (48.0, 58.0)] {
            ctx.fill(oval(x, y, 2.2, 1.6), with: .color(h(0x7A4119, 0.45)))
        }
        var g = Path(); g.move(to: P(30, 36)); g.addQuadCurve(to: P(44, 27), control: P(34, 29))
        gloss(&ctx, g, width: 3.2, opacity: 0.55)
    }

    private func fish(_ ctx: inout GraphicsContext) {
        var body = Path()
        body.move(to: P(14, 58))
        body.addCurve(to: P(66, 46), control1: P(26, 38), control2: P(50, 34))
        body.addLine(to: P(86, 34))
        body.addLine(to: P(80, 58))
        body.addLine(to: P(86, 80))
        body.addLine(to: P(66, 68))
        body.addCurve(to: P(14, 58), control1: P(50, 80), control2: P(26, 78))
        body.closeSubpath()
        var fin = Path()
        fin.move(to: P(36, 44)); fin.addQuadCurve(to: P(58, 42), control: P(46, 28)); fin.closeSubpath()
        ctx.fill(fin, with: .color(h(0xE56A53)))
        ctx.fill(body, with: lin([h(0xFFB49A), h(0xF07F64), h(0xD0574A)], P(20, 40), P(70, 76)))
        for x in [36.0, 46.0, 56.0] {
            ctx.stroke(Path { p in p.move(to: P(x, 47)); p.addQuadCurve(to: P(x, 70), control: P(x + 6, 58)) },
                       with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
        ctx.fill(oval(24, 54, 3.6, 3.6), with: .color(.white))
        ctx.fill(oval(24.6, 54.4, 2, 2), with: .color(h(0x1D2A3A)))
        var g = Path(); g.move(to: P(22, 48)); g.addQuadCurve(to: P(40, 42), control: P(28, 43))
        gloss(&ctx, g, width: 2.4, opacity: 0.6)
    }

    private func pasta(_ ctx: inout GraphicsContext) {
        ctx.fill(oval(50, 68, 40, 13), with: lin([h(0xFFFFFF), h(0xD3E1EC)], P(30, 56), P(70, 82)))
        ctx.stroke(oval(50, 68, 40, 13), with: .color(h(0xB6C9D8)), lineWidth: 1)
        ctx.fill(oval(50, 63, 27, 10), with: .color(h(0xE8BE5A)))
        let squash = CGAffineTransform(translationX: 0, y: 62).scaledBy(x: 1, y: 0.42).translatedBy(x: 0, y: -62)
        for i in 0..<7 {
            let r = 24 - CGFloat(i) * 3
            var s = Path()
            s.addArc(center: P(50, 62), radius: r, startAngle: .degrees(Double(190 + i * 23)), endAngle: .degrees(Double(340 + i * 17)), clockwise: false)
            ctx.stroke(s.applying(squash), with: .color(i % 2 == 0 ? h(0xF8D77C) : h(0xD9A940)),
                       style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
        ctx.fill(oval(50, 57, 12, 6), with: rad([h(0xF26A4B), h(0xC8392A)], P(47, 55), 12))
        leaf(&ctx, at: P(52, 53), angle: -40, length: 9, colors: [h(0x8BC86A), h(0x3F8A3F)])
    }

    // MARK: the factors' objects

    private func bigLeaf(_ ctx: inout GraphicsContext) {
        var p = Path()
        p.move(to: P(26, 82))
        p.addCurve(to: P(78, 18), control1: P(18, 46), control2: P(46, 20))
        p.addCurve(to: P(26, 82), control1: P(82, 52), control2: P(60, 80))
        ctx.fill(p, with: lin([h(0xB4E07E), h(0x5DA848), h(0x2E7A3A)], P(70, 20), P(30, 80)))
        ctx.stroke(Path { q in q.move(to: P(22, 88)); q.addQuadCurve(to: P(72, 25), control: P(44, 52)) },
                   with: .color(h(0xE8F6D8, 0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        for f in [0.3, 0.5, 0.7] as [CGFloat] {
            let a = P(22 + 50 * f, 88 - 63 * f - 4 * f)
            ctx.stroke(Path { q in q.move(to: a); q.addLine(to: P(a.x + 12, a.y + 4)) }, with: .color(h(0xE8F6D8, 0.6)), lineWidth: 1.2)
            ctx.stroke(Path { q in q.move(to: a); q.addLine(to: P(a.x - 4, a.y - 12)) }, with: .color(h(0xE8F6D8, 0.6)), lineWidth: 1.2)
        }
    }

    private func carrot(_ ctx: inout GraphicsContext) {
        for (i, a) in [-110.0, -80.0, -55.0].enumerated() {
            leaf(&ctx, at: P(62, 26), angle: a, length: 20 - CGFloat(i) * 2, colors: [h(0x9BD27A), h(0x3F8A3F)])
        }
        var c = Path()
        c.move(to: P(52, 24)); c.addQuadCurve(to: P(72, 36), control: P(68, 24))
        c.addLine(to: P(30, 86)); c.addQuadCurve(to: P(52, 24), control: P(36, 48))
        ctx.fill(c, with: lin([h(0xFFB259), h(0xF27F22), h(0xC85A12)], P(50, 28), P(70, 60)))
        for k in 0..<4 {
            let y = 40 + CGFloat(k) * 10
            ctx.stroke(Path { q in q.move(to: P(64 - CGFloat(k) * 7 - 6, y)); q.addLine(to: P(64 - CGFloat(k) * 7 + 2, y + 2)) },
                       with: .color(h(0xB65310, 0.6)), lineWidth: 1.2)
        }
        var g = Path(); g.move(to: P(54, 32)); g.addQuadCurve(to: P(42, 58), control: P(46, 42))
        gloss(&ctx, g, width: 2.2, opacity: 0.5)
    }

    private func clock(_ ctx: inout GraphicsContext) {
        ctx.fill(oval(50, 54, 32, 32), with: rad([h(0x9C8CF0), h(0x6B5BD0), h(0x3E3394)], P(42, 44), 42))
        ctx.fill(oval(50, 54, 25, 25), with: lin([h(0xFFFFFF), h(0xE4E8F6)], P(40, 34), P(60, 78)))
        for k in 0..<12 {
            let a = Double(k) / 12 * 2 * .pi
            ctx.fill(oval(50 + cos(a) * 20, 54 + sin(a) * 20, 1.3, 1.3), with: .color(h(0x4A3F9C)))
        }
        ctx.stroke(Path { q in q.move(to: P(50, 54)); q.addLine(to: P(50, 39)); q.move(to: P(50, 54)); q.addLine(to: P(61, 59)) },
                   with: .color(h(0x2D2670)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        ctx.fill(oval(50, 54, 2.4, 2.4), with: .color(h(0xE5484D)))
        ctx.fill(oval(38, 34, 5, 3), with: .color(.white.opacity(0.45)))
    }

    private func water(_ ctx: inout GraphicsContext) {
        var drop = Path()
        drop.move(to: P(50, 16))
        drop.addCurve(to: P(26, 62), control1: P(42, 30), control2: P(26, 44))
        drop.addCurve(to: P(74, 62), control1: P(26, 92), control2: P(74, 92))
        drop.addCurve(to: P(50, 16), control1: P(74, 44), control2: P(58, 30))
        ctx.fill(drop, with: lin([h(0xA8DBFF), h(0x5BA8EE), h(0x2F6FC0)], P(40, 20), P(60, 86)))
        var g = Path(); g.move(to: P(36, 56)); g.addQuadCurve(to: P(42, 74), control: P(35, 68))
        gloss(&ctx, g, width: 3.2, opacity: 0.7)
        ctx.fill(oval(58, 48, 3, 4.5), with: .color(.white.opacity(0.5)))
    }

    private func salt(_ ctx: inout GraphicsContext) {
        var body = Path()
        body.move(to: P(32, 42)); body.addLine(to: P(68, 42)); body.addLine(to: P(72, 84)); body.addLine(to: P(28, 84)); body.closeSubpath()
        ctx.fill(body, with: lin([h(0xFFFFFF), h(0xDDE6EE), h(0xB4C5D3)], P(30, 42), P(72, 84)))
        ctx.fill(Path(roundedRect: CGRect(x: 30, y: 22, width: 40, height: 22), cornerRadius: 9),
                 with: lin([h(0xD9E2EA), h(0x8EA3B6), h(0x5E7488)], P(30, 22), P(70, 44)))
        for (x, y) in [(42.0, 30.0), (50.0, 28.0), (58.0, 30.0), (46.0, 36.0), (54.0, 36.0)] {
            ctx.fill(oval(x, y, 1.5, 1.5), with: .color(h(0x3B4F62)))
        }
        for (x, y) in [(40.0, 60.0), (55.0, 66.0), (47.0, 74.0), (61.0, 56.0)] {
            ctx.fill(oval(x, y, 1.4, 1.4), with: .color(h(0xC6D3DE)))
        }
        var g = Path(); g.move(to: P(36, 48)); g.addLine(to: P(34, 80))
        gloss(&ctx, g, width: 2.6, opacity: 0.8)
    }

    private func sugar(_ ctx: inout GraphicsContext) {
        func cube(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
            var top = Path(); top.move(to: P(x, y)); top.addLine(to: P(x + s, y - s * 0.4)); top.addLine(to: P(x + s * 2, y))
            top.addLine(to: P(x + s, y + s * 0.4)); top.closeSubpath()
            var left = Path(); left.move(to: P(x, y)); left.addLine(to: P(x + s, y + s * 0.4)); left.addLine(to: P(x + s, y + s * 1.4))
            left.addLine(to: P(x, y + s)); left.closeSubpath()
            var right = Path(); right.move(to: P(x + s, y + s * 0.4)); right.addLine(to: P(x + s * 2, y)); right.addLine(to: P(x + s * 2, y + s))
            right.addLine(to: P(x + s, y + s * 1.4)); right.closeSubpath()
            ctx.fill(top, with: .color(h(0xFFFFFF)))
            ctx.fill(left, with: .color(h(0xE3E9F0)))
            ctx.fill(right, with: .color(h(0xC5D1DD)))
            for k in 0..<5 {
                ctx.fill(oval(x + s * (0.3 + 0.3 * CGFloat(k % 3)), y + s * (0.6 + 0.25 * CGFloat(k % 2)), 0.9, 0.9),
                         with: .color(h(0xAFBFCD)))
            }
        }
        cube(18, 58, 16); cube(50, 60, 15); cube(34, 36, 16)
        berry(&ctx, 74, 44, 6, [h(0xFF8FB0), h(0xE8507E), h(0xB02A58)])
    }

    private func moon(_ ctx: inout GraphicsContext) {
        var c = ctx
        c.clip(to: oval(64, 40, 24, 24), options: .inverse)
        c.fill(oval(48, 54, 30, 30), with: lin([h(0xFFF0B8), h(0xF2C65A), h(0xC9962B)], P(26, 40), P(70, 84)))
        c.fill(oval(34, 66, 3, 2.2), with: .color(h(0xD6A847, 0.6)))
        c.fill(oval(28, 52, 2.2, 1.8), with: .color(h(0xD6A847, 0.6)))
        c.fill(oval(44, 76, 2.6, 1.8), with: .color(h(0xD6A847, 0.5)))
        for (x, y, r) in [(80.0, 26.0, 2.4), (84.0, 70.0, 1.6), (58.0, 16.0, 1.6)] {
            ctx.fill(oval(x, y, r, r), with: .color(h(0xB3A6D9)))
        }
    }

    private func wine(_ ctx: inout GraphicsContext) {
        var bowlP = Path()
        bowlP.move(to: P(30, 20)); bowlP.addLine(to: P(70, 20))
        bowlP.addCurve(to: P(50, 58), control1: P(72, 44), control2: P(62, 58))
        bowlP.addCurve(to: P(30, 20), control1: P(38, 58), control2: P(28, 44))
        var liquid = Path()
        liquid.move(to: P(31, 32)); liquid.addLine(to: P(69, 32))
        liquid.addCurve(to: P(50, 56), control1: P(68, 48), control2: P(60, 56))
        liquid.addCurve(to: P(31, 32), control1: P(40, 56), control2: P(32, 48))
        ctx.fill(liquid, with: lin([h(0xD2496B), h(0x8E1F3E)], P(31, 32), P(60, 56)))
        ctx.fill(bowlP, with: .color(.white.opacity(dark ? 0.10 : 0.2)))
        ctx.stroke(bowlP, with: .color(h(0xB8CCDC)), lineWidth: 1.4)
        ctx.stroke(Path { q in q.move(to: P(50, 58)); q.addLine(to: P(50, 82)) }, with: .color(h(0xB8CCDC)), lineWidth: 2.6)
        ctx.fill(oval(50, 84, 14, 3.4), with: .color(h(0xCFDCE6)))
        var g = Path(); g.move(to: P(35, 26)); g.addQuadCurve(to: P(40, 46), control: P(35, 38))
        gloss(&ctx, g, width: 2.2, opacity: 0.7)
    }

    private func fries(_ ctx: inout GraphicsContext) {
        for (i, x) in [34.0, 41.0, 48.0, 55.0, 62.0, 45.0, 58.0].enumerated() {
            let top = 18 + CGFloat((i * 7) % 12)
            let r = Path(roundedRect: CGRect(x: x - 3, y: top, width: 6, height: 50), cornerRadius: 1.5)
                .applying(CGAffineTransform(translationX: 50, y: 60).rotated(by: CGFloat(i - 3) * 0.06).translatedBy(x: -50, y: -60))
            ctx.fill(r, with: lin([h(0xFFE08A), h(0xF2B43C)], P(x - 3, top), P(x + 3, top + 40)))
        }
        var box = Path()
        box.move(to: P(26, 48)); box.addLine(to: P(74, 48)); box.addLine(to: P(68, 86)); box.addLine(to: P(32, 86)); box.closeSubpath()
        ctx.fill(box, with: lin([h(0xF0605A), h(0xC8302F)], P(26, 48), P(74, 86)))
        ctx.stroke(Path { q in q.move(to: P(26, 48)); q.addQuadCurve(to: P(74, 48), control: P(50, 60)) }, with: .color(h(0xFF9A8F)), lineWidth: 2)
        var g = Path(); g.move(to: P(32, 56)); g.addLine(to: P(36, 80))
        gloss(&ctx, g, width: 2.4, opacity: 0.45)
    }

    private func box(_ ctx: inout GraphicsContext) {
        var front = Path(); front.move(to: P(22, 40)); front.addLine(to: P(56, 48)); front.addLine(to: P(56, 86)); front.addLine(to: P(22, 78)); front.closeSubpath()
        var side = Path(); side.move(to: P(56, 48)); side.addLine(to: P(80, 38)); side.addLine(to: P(80, 76)); side.addLine(to: P(56, 86)); side.closeSubpath()
        var top = Path(); top.move(to: P(22, 40)); top.addLine(to: P(46, 30)); top.addLine(to: P(80, 38)); top.addLine(to: P(56, 48)); top.closeSubpath()
        ctx.fill(front, with: lin([h(0xFF8A65), h(0xE0573A)], P(22, 40), P(56, 86)))
        ctx.fill(side, with: lin([h(0xC94A30), h(0x9E3522)], P(56, 40), P(80, 86)))
        ctx.fill(top, with: .color(h(0xFFB199)))
        ctx.fill(oval(38, 62, 9, 7), with: .color(h(0xFFE27A)))
        ctx.fill(oval(36, 60, 3, 2), with: .color(.white.opacity(0.7)))
        ctx.stroke(Path { q in q.move(to: P(26, 74)); q.addLine(to: P(52, 80)) }, with: .color(.white.opacity(0.6)), lineWidth: 2)
    }

    private func pill(_ ctx: inout GraphicsContext) {
        let t = CGAffineTransform(translationX: 50, y: 52).rotated(by: -0.7)
        let left = Path(roundedRect: CGRect(x: -30, y: -12, width: 30, height: 24), cornerRadii: .init(topLeading: 12, bottomLeading: 12))
        let right = Path(roundedRect: CGRect(x: 0, y: -12, width: 30, height: 24), cornerRadii: .init(bottomTrailing: 12, topTrailing: 12))
        ctx.fill(left.applying(t), with: lin([h(0xC7B6FF), h(0x8C72E6)], P(30, 40), P(50, 70)))
        ctx.fill(right.applying(t), with: lin([h(0xFFFFFF), h(0xDCE3EC)], P(50, 30), P(70, 60)))
        var g = Path(); g.move(to: P(-22, -6)); g.addLine(to: P(20, -6))
        gloss(&ctx, g.applying(t), width: 3, opacity: 0.6)
        berry(&ctx, 76, 76, 5, [h(0xFFE08A), h(0xF7B53A), h(0xC98A26)])
    }

    private func sausage(_ ctx: inout GraphicsContext) {
        var p = Path()
        p.move(to: P(18, 50)); p.addQuadCurve(to: P(82, 50), control: P(50, 22))
        let s = p.strokedPath(StrokeStyle(lineWidth: 20, lineCap: .round))
        ctx.fill(s.offsetBy(dx: 0, dy: 16), with: lin([h(0xE07A5C), h(0xB4472E), h(0x7E2A1A)], P(30, 40), P(60, 78)))
        for x in [36.0, 50.0, 64.0] {
            ctx.stroke(Path { q in q.move(to: P(x - 3, 56 - (x == 50 ? 6 : 2))); q.addLine(to: P(x + 3, 62 - (x == 50 ? 6 : 2))) },
                       with: .color(h(0x5E1E12, 0.6)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        var g = Path(); g.move(to: P(26, 56)); g.addQuadCurve(to: P(50, 42), control: P(36, 44))
        gloss(&ctx, g, width: 2.6, opacity: 0.5)
    }

    private func peak(_ ctx: inout GraphicsContext) {
        var hill = Path()
        hill.move(to: P(12, 84)); hill.addCurve(to: P(50, 24), control1: P(34, 84), control2: P(38, 24))
        hill.addCurve(to: P(88, 84), control1: P(62, 24), control2: P(66, 84)); hill.closeSubpath()
        ctx.fill(hill, with: lin([h(0xFFB27A, 0.9), h(0xF07A3A, 0.55), h(0xF07A3A, 0.05)], P(50, 24), P(50, 86)))
        var line = Path()
        line.move(to: P(10, 82)); line.addCurve(to: P(50, 24), control1: P(34, 82), control2: P(38, 24))
        line.addCurve(to: P(90, 82), control1: P(62, 24), control2: P(66, 82))
        ctx.stroke(line, with: .color(h(0xD9601F)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        ctx.fill(oval(50, 24, 5, 5), with: .color(h(0xFFFFFF)))
        ctx.stroke(oval(50, 24, 5, 5), with: .color(h(0xD9601F)), lineWidth: 2.4)
    }
}
