import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// SPIKE (mezo-r36n9.229): Étel's own colours. The owner picked the calm values (2026-11-29); `-etelSzin elenk` still shows the lively ones.

enum EtelLook {
    static let calm = UserDefaults.standard.string(forKey: "etelSzin") != "elenk"
    static func pick<T>(_ calmValue: T, _ livelyValue: T) -> T { calm ? calmValue : livelyValue }
    /// Small secondary text (white at this opacity): at least 4.5:1 on every card and on the ground.
    static let soft = 0.9

    /// A lit number or word on a card.
    static let lit = Color(hex: 0xC6F5B8)

    static var room: NKRoomLook {
        var l = NKRoomLook()
        l.card = EtelTone.base.paint()
        l.ground = pick([Color(hex: 0x2C5650), Color(hex: 0x264C47), Color(hex: 0x2A5750)],
                        [Color(hex: 0x2F6259), Color(hex: 0x2A5A52), Color(hex: 0x30695C)])
        l.soft = soft
        l.hot = Color(hex: 0xC6F5B8)
        l.naturalPhotos = true
        l.landOpacity = pick(0.4, 0.55)
        l.landFades = true
        l.proseScales = true
        l.headInk = Color(hex: 0x0B2B27)
        l.headShade = Color(hex: 0x0F2F2B).opacity(0.68)
        return l
    }
}

/// Secondary text: white at `EtelLook.soft`, full white with Increase Contrast.
struct EtelSoft: ShapeStyle {
    func resolve(in env: EnvironmentValues) -> Color.Resolved {
        Color.white.opacity(env.colorSchemeContrast == .increased ? 1 : EtelLook.soft).resolve(in: env)
    }
}
extension ShapeStyle where Self == EtelSoft { static var etelSoft: EtelSoft { EtelSoft() } }

/// What a card is about. A meal wears its own tone; the tone is a surface, macro colours are only data marks.
enum EtelTone: Hashable {
    case base, hero, breakfast, morningSnack, lunch, afternoonSnack, dinner, drink

    /// The vivid face: picture tiles, ticks, badges, mix bar.
    var bright: Color {
        switch self {
        case .base, .hero, .lunch: Color(hex: 0x57C785)
        case .breakfast: Color(hex: 0xF4C860)
        case .morningSnack: Color(hex: 0xF9AE78)
        case .afternoonSnack: Color(hex: 0xF28B6E)
        case .dinner: Color(hex: 0xE886AC)
        case .drink: Color(hex: 0x7FDCC0)
        }
    }

    /// A drawing's background.
    var tile: [Color] {
        switch self {
        case .base, .hero, .lunch: [Color(hex: 0xA5E3AE), Color(hex: 0x3FA873)]
        case .breakfast: [Color(hex: 0xFFE39A), Color(hex: 0xEFA93F)]
        case .morningSnack: [Color(hex: 0xFFD3A8), Color(hex: 0xEE8F55)]
        case .afternoonSnack: [Color(hex: 0xFFB9A0), Color(hex: 0xDD6A50)]
        case .dinner: [Color(hex: 0xF9BFD4), Color(hex: 0xC65E8B)]
        case .drink: [Color(hex: 0xBDF2E2), Color(hex: 0x43B3A0)]
        }
    }

    private var deep: (UInt32, UInt32) {
        switch self {
        case .base: EtelLook.pick((0x2B665B, 0x235A56), (0x217060, 0x1C6065))
        case .hero: EtelLook.pick((0x226B55, 0x225966), (0x117551, 0x17667A))
        case .breakfast: EtelLook.pick((0x775A12, 0x6E4A1A), (0x936300, 0x94500A))
        case .morningSnack: EtelLook.pick((0x804C28, 0x70402C), (0xA4521C, 0x9A3C2C))
        case .lunch: EtelLook.pick((0x1F6B4D, 0x1C5D58), (0x10764A, 0x0C6468))
        case .afternoonSnack: EtelLook.pick((0x8A4636, 0x783A3C), (0xB24A34, 0xA03C48))
        case .dinner: EtelLook.pick((0x78405C, 0x643A5C), (0xA23C68, 0x86336E))
        case .drink: EtelLook.pick((0x226865, 0x21596A), (0x107470, 0x146478))
        }
    }

    /// The card's opaque paint. `quiet` (skipped, still ahead) leans back into the green, yet keeps its tone.
    func paint(quiet: Bool = false, lit: Bool = false) -> NKCardPaint {
        let back = Color(hex: EtelLook.pick(0x28534D, 0x24584F))
        let amount = quiet ? EtelLook.pick(0.45, 0.40) : 0
        let fill = [Color(hex: deep.0).mix(with: back, by: amount), Color(hex: deep.1).mix(with: back, by: amount)]
        let edge = lit ? [bright, bright.opacity(0.7)]
            : [bright.opacity(EtelLook.pick(0.40, 0.60) * (quiet ? 0.6 : 1)), bright.opacity(0.14)]
        return NKCardPaint(fill: fill, edge: edge)
    }

    /// The plan calls both small meals `snack`: before noon it is the morning one. A recipe has no time → coral.
    static func meal(_ slot: String, hour: Int? = nil) -> EtelTone {
        switch slot {
        case "breakfast": .breakfast
        case "lunch": .lunch
        case "dinner": .dinner
        case "drink": .drink
        case "snack": (hour ?? 15) < 12 ? .morningSnack : .afternoonSnack
        default: .base
        }
    }
    static func window(_ w: PlanWindow) -> EtelTone { meal(w.slot, hour: Int(w.from.prefix(2))) }
    static func meal(_ m: BoopCore.Meal) -> EtelTone { meal(m.slot, hour: Calendar.current.component(.hour, from: m.loggedAt)) }
}

extension View {
    /// An Étel card in a tone: the paint, the section tick's colour, and the kit's own `nkGlass`.
    func etelTone(_ tone: EtelTone, quiet: Bool = false, lit: Bool = false) -> some View {
        transformEnvironment(\.nkRoomLook) { l in
            l.card = tone.paint(quiet: quiet, lit: lit)
            l.accent = tone.bright
        }
    }
}

// MARK: - Food groups (Kamra)

/// A pantry food group: its own drawing and colour. `tile` is the picture's background, `deep` the opaque card paint
/// (white at 90 % reads at least 7:1 on it). The group's name is always written beside it.
struct EtelGroup {
    let art: String
    let tile: [Color]
    let deep: [Color]

    private init(_ art: String, _ light: UInt32, _ dark: UInt32, _ a: UInt32, _ b: UInt32) {
        self.art = art; tile = [Color(hex: light), Color(hex: dark)]; deep = [a, b].map { Color(hex: $0).mix(with: Color(hex: 0x28534D), by: 0.25) }
    }

    static func of(_ key: String?) -> EtelGroup {
        switch key {
        case "vegetables": EtelGroup("zoldseg", 0xDDF5B4, 0x6DB548, 0x3B6227, 0x355823)
        case "fruits": EtelGroup("gyumolcs", 0xFFD0DD, 0xE0688E, 0x8A3650, 0x7B3049)
        case "meat": EtelGroup("csirke", 0xFFB9A0, 0xDD6A50, 0x8C4231, 0x7E3B2C)
        case "fish": EtelGroup("hal", 0xC5E6FA, 0x4E97CC, 0x2D5C7F, 0x285271)
        case "eggs": EtelGroup("tojas", 0xFFE39A, 0xE5A52E, 0x6D5426, 0x614B22)
        case "dairy": EtelGroup("tejtermek", 0xD7E3FF, 0x7F9FE0, 0x365698, 0x304D89)
        case "cheese": EtelGroup("sajt", 0xFFD9B0, 0xE0803C, 0x735229, 0x674824)
        case "legumes": EtelGroup("huvelyes", 0xD2F7EA, 0x4DB79A, 0x286252, 0x235749)
        case "grains": EtelGroup("gabona", 0xFBEFC8, 0xB98A3A, 0x6B5426, 0x604B22)
        case "pasta": EtelGroup("teszta", 0xFFD3BC, 0xDE7F52, 0x83492E, 0x754129)
        case "bakery": EtelGroup("kenyer", 0xF6E0C4, 0xC68A48, 0x745129, 0x684925)
        case "nuts_seeds": EtelGroup("magvak", 0xF0DCC8, 0xA8754A, 0x735033, 0x67482E)
        case "oils_fats": EtelGroup("olaj", 0xF1F7B8, 0xA9B93F, 0x545C20, 0x4B521D)
        case "condiments": EtelGroup("fuszer", 0xFFD2AE, 0xD8622F, 0x84482E, 0x764029)
        case "snacks": EtelGroup("csoki", 0xE2D4FF, 0x9A7FD6, 0x59468E, 0x4F3F80)
        case "beverages": EtelGroup("ital", 0xBDF2E2, 0x43B3A0, 0x246157, 0x21584E)
        default: EtelGroup("tanyer", 0xD5EAE2, 0x7FA89A, 0x405E54, 0x39544B)
        }
    }

    var paint: NKCardPaint { NKCardPaint(fill: deep, edge: [tile[0].opacity(0.45), tile[0].opacity(0.14)]) }
}

/// A food group's drawing on its own colour.
struct EtelGroupTile: View {
    let category: String?
    var size: CGFloat = 60

    var body: some View {
        let g = EtelGroup.of(category)
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        shape.fill(LinearGradient(colors: g.tile, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { Image("food-\(g.art)").resizable().scaledToFit().padding(size * 0.1) }
            .overlay(shape.stroke(.white.opacity(0.22), lineWidth: 1))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// How processed a food is: one blue-violet scale of its own (no meal or macro wears it), lightest = least processed.
/// Always with its words.
func etelNovaTone(_ level: Int) -> Color {
    switch level {
    case ...1: Color(hex: 0xE3F5FF)
    case 2: Color(hex: 0xC4E4FB)
    case 3: Color(hex: 0x93C0F7)
    default: Color(hex: 0xB09DF8)
    }
}

// MARK: - Macro marks

/// Each macro's share of the kcal (4 · 4 · 9), in the fixed order protein · carbs · fat; nil when a macro is missing.
func etelMacroShares(_ p: Int?, _ c: Int?, _ f: Int?) -> [(macro: DayMacro, share: Double)]? {
    guard let p, let c, let f else { return nil }
    let parts: [(DayMacro, Double)] = [(.protein, Double(p) * 4), (.carbs, Double(c) * 4), (.fat, Double(f) * 9)]
    let total = parts.reduce(0) { $0 + $1.1 }
    return total > 0 ? parts.map { (macro: $0.0, share: $0.1 / total) } : nil
}

/// „● Fehérje ● Szénhidrát ● Zsír": what the colours on a split bar mean.
struct EtelMacroLegend: View {
    var body: some View {
        NKFlowRow(spacing: 14, rowSpacing: 6) {
            mark("Fehérje", .protein); mark("Szénhidrát", .carbs); mark("Zsír", .fat)
        }
    }

    private func mark(_ name: String, _ macro: DayMacro) -> some View {
        HStack(spacing: 6) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 9, height: 9)
            Text(name).nkFont(12).foregroundStyle(.etelSoft)
        }
    }
}

/// A level bar in one colour, or split by macro share. Never red: over is just a full bar.
struct EtelLevelBar: View {
    let level: Double
    var color = EtelTone.base.bright
    var shares: [(macro: DayMacro, share: Double)]? = nil
    /// A kímélő day: the bar is only an outline.
    var hollow = false
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { g in
            let w = max(height, g.size.width * min(1, max(0, level)))
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.28))
                if level > 0 {
                    if hollow {
                        Capsule().strokeBorder(.white.opacity(0.85), lineWidth: 1.5).frame(width: w)
                    } else if let shares {
                        HStack(spacing: 2) {
                            ForEach(shares, id: \.macro) { s in
                                Rectangle().fill(EtelPalette.dayMacro(s.macro)).frame(width: max(0, (w - 4) * s.share))
                            }
                        }
                        .frame(width: w, alignment: .leading).clipShape(Capsule())
                    } else {
                        Capsule().fill(color).frame(width: w)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The ground of a drawer that draws its own page (the room's green; outside Étel the app's dark ground).
struct EtelGround: View {
    @Environment(\.nkRoomLook) private var look
    var body: some View {
        LinearGradient(colors: look.ground ?? [NK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
    }
}

// MARK: - Drawn food

/// Which drawing a dish wears: words in its name first, then what it is for.
func etelFoodArt(_ name: String, slot: String? = nil) -> String {
    let t = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "hu_HU"))
    let words: [(String, [String])] = [
        ("palacsinta", ["palacsinta", "goffri"]), ("leves", ["leves", "ragu", "curry", "porkolt"]),
        ("salata", ["salata"]), ("hal", ["lazac", "hal", "tonhal", "rak"]), ("csirke", ["csirke", "pulyka", "hus", "marha", "sertes"]),
        ("teszta", ["teszta", "spagetti", "lasagne", "tortilla"]), ("tojas", ["tojas", "rantotta", "omlett"]),
        ("kasa", ["kasa", "zab", "granola", "chia", "puding"]), ("tejtermek", ["joghurt", "turo", "sajt", "kefir", "skyr"]),
        ("ital", ["turmix", "kave", "tea", "shake", "smoothie"]), ("magvak", ["mogyoro", "mandula", "dio", "mag"]),
        ("kenyer", ["kenyer", "pirit", "szendvics", "wrap"]), ("gyumolcs", ["gyumolcs", "alma", "banan", "bogyo"]),
    ]
    // A short word must start a word: "hal", "tea" and "mag" hide inside many others.
    let parts = t.split(whereSeparator: { !$0.isLetter })
    func hit(_ part: Substring) -> String? {
        words.first { $0.1.contains { $0.count >= 5 ? part.contains($0) : part.hasPrefix($0) } }?.0
    }
    if slot == "drink" { return "ital" }
    // The noun carries the dish: "Csirkés tészta salátával" is pasta, "Túrós zabkása áfonyával" is porridge.
    let nouns = parts.filter { p in p.hasSuffix("leves") || !["s", "val", "vel", "al", "el"].contains { p.hasSuffix($0) } }
    for part in nouns + parts { if let h = hit(part) { return h } }
    return switch slot {
    case "breakfast": "kasa"
    case "lunch": "csirke"
    case "dinner": "salata"
    case "snack": "gyumolcs"
    case "drink": "ital"
    default: "tanyer"
    }
}

/// A dish's picture: its photo in natural colour, or its drawing on the tone's tile.
struct EtelDish: View {
    var image: UIImage? = nil
    let art: String
    let tone: EtelTone
    var size: CGFloat = 64
    var quiet = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() } else { EtelArtTile(art: art, tone: tone, scale: 0.8) }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(.white.opacity(0.22), lineWidth: 1))
        .opacity(quiet ? 0.8 : 1)
        .accessibilityHidden(true)
    }
}

struct EtelArtTile: View {
    let art: String
    let tone: EtelTone
    /// How much of the shorter side the drawing takes.
    var scale: CGFloat = 0.8

    var body: some View {
        LinearGradient(colors: tone.tile, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                GeometryReader { g in
                    let side = min(g.size.width, g.size.height) * scale
                    Image("food-\(art)").resizable().scaledToFit().frame(width: side, height: side)
                        .position(x: g.size.width / 2, y: g.size.height / 2)
                }
            }
    }
}

/// „F 22 · Sz 62 · Zs 9": the three macros in three equal columns, so the dots stand under each other row after row.
/// A dark ring keeps each dot apart from the card's own tone.
struct EtelMacroLine: View {
    let p: Double, c: Double, f: Double
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 66

    /// Equal columns; where they do not fit, closer together; at the largest text sizes under each other.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { parts(column) }
            HStack(spacing: 12) { parts(0) }
            VStack(alignment: .leading, spacing: 3) { parts(0) }
        }
    }

    @ViewBuilder private func parts(_ width: CGFloat) -> some View {
        part("F", p, .protein, width); part("Sz", c, .carbs, width); part("Zs", f, .fat, width)
    }

    private func part(_ label: String, _ g: Double, _ macro: DayMacro, _ width: CGFloat) -> some View {
        HStack(spacing: 5) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 8, height: 8)
                .background(Circle().fill(.black.opacity(0.3)).padding(-1.5))
            Text("\(label) \(Int(g.rounded()))").nkFont(12, .medium).foregroundStyle(.white.opacity(0.95)).monospacedDigit().fixedSize()
        }
        .padding(.leading, 2)
        .frame(minWidth: width, alignment: .leading)
    }
}

/// Boop's score of a meal: its own icon and the number (the row's VoiceOver label says „82 pont").
struct EtelPoints: View {
    let points: Int
    @ScaledMetric(relativeTo: .title3) private var side: CGFloat = 30

    var body: some View {
        HStack(spacing: 6) {
            EtelScoreIcon(level: Double(points) / 100).frame(width: side, height: side)
            Text("\(points)").font(.custom(Lagy.outfitFamily, size: 23, relativeTo: .title3).weight(.medium)).foregroundStyle(.white).monospacedDigit()
        }
        .fixedSize()
    }
}

/// The score's icon, drawn flat so it stays clear this small: Boop's orb with a spark, filled to the score
/// (the owner's pick, 2026-11-29). The outlined icon family's 64 grid and round stroke.
struct EtelScoreIcon: View {
    let level: Double

    var body: some View {
        Canvas { ctx, s in
            let t = CGAffineTransform(scaleX: s.width / 64, y: s.height / 64)
            let ink = GraphicsContext.Shading.color(Color(hex: 0xC6F5B8))
            let line = StrokeStyle(lineWidth: 5 * s.width / 64, lineCap: .round, lineJoin: .round)
            func spark(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
                var p = Path()
                let tips = [CGPoint(x: x, y: y - r), CGPoint(x: x + r, y: y), CGPoint(x: x, y: y + r), CGPoint(x: x - r, y: y)]
                p.move(to: tips[0])
                for i in 1...4 { p.addQuadCurve(to: tips[i % 4], control: CGPoint(x: x, y: y)) }
                p.closeSubpath()
                return p
            }
            let orb = CGRect(x: 4, y: 12, width: 48, height: 48)
            // Open at the top right, where the spark sits.
            var rim = Path()
            rim.addArc(center: CGPoint(x: 28, y: 36), radius: 23, startAngle: .degrees(-8), endAngle: .degrees(-82), clockwise: false)
            ctx.stroke(rim.applying(t), with: ink, style: line)
            ctx.drawLayer { c in
                c.clip(to: Path(ellipseIn: orb.insetBy(dx: 6, dy: 6)).applying(t))
                let top = 54 - 36 * min(1, max(0, level))
                var water = Path()
                water.move(to: CGPoint(x: 4, y: top + 1.5))
                water.addCurve(to: CGPoint(x: 52, y: top), control1: CGPoint(x: 20, y: top - 5), control2: CGPoint(x: 36, y: top + 6))
                water.addLine(to: CGPoint(x: 52, y: 62)); water.addLine(to: CGPoint(x: 4, y: 62)); water.closeSubpath()
                c.fill(water.applying(t), with: .color(Color(hex: 0x57C785)))
            }
            ctx.fill(spark(50, 14, 13).applying(t), with: ink)
        }
        .accessibilityHidden(true)
    }
}

extension EtelStore {
    /// A meal's picture: its own photo, then its recipe's when the meal is exactly one recipe (display only).
    func picture(of m: BoopCore.Meal) -> UIImage? {
        if let own = photos[m.id] { return own }
        guard let id = m.items.first?.recipeId, m.items.allSatisfy({ $0.recipeId == id }) else { return nil }
        return recipeImages[id]
    }

    /// A planned menu meal wears its recipe's photo.
    func picture(of m: EvadMenuMeal) -> UIImage? {
        #if DEBUG
        if let sample = EtelMinta.menuPhoto(m.name) { return sample }
        #endif
        return m.recipeId.flatMap(UUID.init(uuidString:)).flatMap { recipeImages[$0] }
    }
}
