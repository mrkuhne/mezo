import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// SPIKE (mezo-r36n9.229): Étel's own colours. The owner picked the calm values (2026-11-29); `-etelSzin elenk` still shows the lively ones.

enum EtelLook {
    static let calm = UserDefaults.standard.string(forKey: "etelSzin") != "elenk"
    /// SPIKE: `-etelSor regi` shows the logged-meal rows of round 1 before they were tidied.
    static let tidyRows = UserDefaults.standard.string(forKey: "etelSor") != "regi"
    /// SPIKE: `-etelPont tal` = the score's bowl-and-spark icon instead of Boop's orb.
    static let pointsBowl = UserDefaults.standard.string(forKey: "etelPont") == "tal"
    static func pick<T>(_ calmValue: T, _ livelyValue: T) -> T { calm ? calmValue : livelyValue }
    /// Small secondary text (white at this opacity): at least 4.5:1 on every card and on the ground.
    static let soft = 0.9

    static var room: NKRoomLook {
        var l = NKRoomLook()
        l.card = EtelTone.base.paint()
        l.ground = pick([Color(hex: 0x2C5650), Color(hex: 0x264C47), Color(hex: 0x2A5750)],
                        [Color(hex: 0x2F6259), Color(hex: 0x2A5A52), Color(hex: 0x30695C)])
        l.soft = soft
        l.hot = Color(hex: 0xC6F5B8)
        l.naturalPhotos = true
        l.landOpacity = pick(0.4, 0.55)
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

/// „F 22 · Sz 62 · Zs 9" as labelled dots on a dark strip, so the macro colours never sink into a meal's tone.
struct EtelMacroStrip: View {
    let p: Double, c: Double, f: Double
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3)) : AnyLayout(HStackLayout(spacing: 9))
        row { part("F", p, .protein); part("Sz", c, .carbs); part("Zs", f, .fat) }
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.black.opacity(0.26)))
    }

    private func part(_ label: String, _ g: Double, _ macro: DayMacro) -> some View {
        HStack(spacing: 4) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 7, height: 7)
            Text("\(label) \(Int(g.rounded()))").nkFont(11.5, .medium).foregroundStyle(.white.opacity(0.95)).monospacedDigit().fixedSize()
        }
    }
}

/// The same three macros without a strip, in three equal columns, so the dots stand under each other row after row.
/// A dark ring keeps each dot apart from the card's own tone.
struct EtelMacroLine: View {
    let p: Double, c: Double, f: Double
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 66

    var body: some View {
        HStack(spacing: 0) { part("F", p, .protein); part("Sz", c, .carbs); part("Zs", f, .fat) }
    }

    private func part(_ label: String, _ g: Double, _ macro: DayMacro) -> some View {
        HStack(spacing: 5) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 8, height: 8)
                .background(Circle().fill(.black.opacity(0.3)).padding(-1.5))
            Text("\(label) \(Int(g.rounded()))").nkFont(12, .medium).foregroundStyle(.white.opacity(0.95)).monospacedDigit().fixedSize()
        }
        .padding(.leading, 2)
        .frame(minWidth: column, alignment: .leading)
    }
}

/// Boop's score of a meal: its own icon and the number (the row's VoiceOver label says „82 pont").
struct EtelPoints: View {
    let points: Int
    @ScaledMetric(relativeTo: .caption) private var side: CGFloat = 19

    var body: some View {
        HStack(spacing: 4) {
            EtelScoreIcon(level: Double(points) / 100).frame(width: side, height: side)
            Text("\(points)").nkFont(13, .semibold).foregroundStyle(.white).monospacedDigit()
        }
        .fixedSize()
    }
}

/// The score's icon, drawn flat so it stays clear this small: Boop's orb with a spark, filled to the score
/// (`-etelPont tal` = a bowl with a spark). The outlined icon family's 64 grid and round stroke.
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
            if EtelLook.pointsBowl {
                var bowl = Path()
                bowl.move(to: CGPoint(x: 6, y: 34)); bowl.addLine(to: CGPoint(x: 58, y: 34))
                bowl.addCurve(to: CGPoint(x: 6, y: 34), control1: CGPoint(x: 56, y: 68), control2: CGPoint(x: 8, y: 68))
                ctx.fill(bowl.applying(t), with: ink)
                ctx.fill(spark(32, 15, 15).applying(t), with: ink)
            } else {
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
}
