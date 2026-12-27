import SwiftUI
import BoopCore
import BoopDesign

/// Étel's own look (`mezo-r36n9.229`): the calm strength the owner picked (2026-11-29).
enum EtelLook {
    /// Small secondary text (white at this opacity): at least 4.5:1 on every card and on the ground.
    static let soft = 0.9

    /// A lit number or word on a card.
    static let lit = Color.vk(Color(hex: 0xC6F5B8), light: VKHue.kaja.text)

    static var room: NKRoomLook {
        var l = NKRoomLook()
        l.card = EtelTone.base.paint()
        l.ground = [Color.vk(Color(hex: 0x2C5650), light: Color(hex: 0xE4F0EC)), Color.vk(Color(hex: 0x264C47), light: Color(hex: 0xEDF3F1)),
                    Color.vk(Color(hex: 0x2A5750), light: Color(hex: 0xEAF2EF))]
        l.soft = soft
        l.hot = lit
        l.naturalPhotos = true
        l.landOpacity = 0.4
        l.landFades = true
        l.proseScales = true
        l.headInk = Color(hex: 0x0B2B27)
        l.headShade = Color.vk(Color(hex: 0x0F2F2B).opacity(0.68), light: Color.white.opacity(0.45))
        return l
    }

    /// The same pages opened from Kaja (`mezo-r36n9.288.8`): the Világos grey ground and cards, the Kaja lime for lit
    /// numbers. Per-card food tints stay (decision #187: Étel is the one place with tinted cards).
    static var kaja: NKRoomLook {
        var l = room
        l.card = NKCardPaint(fill: [Color(hex: 0x2C2D31), Color(hex: 0x26272B)], edge: [VK.fg.opacity(0.10), VK.fg.opacity(0.04)], shine: true)
        l.ground = [VK.ground, Color.vk(Color(hex: 0x1C1D21), light: Color(red: 0.925, green: 0.925, blue: 0.948)), VK.ground]
        l.hot = VKHue.kaja.text
        l.accent = VKHue.kaja.strong
        l.headInk = nil
        l.headShade = Color.vk(Color(hex: 0x15161A).opacity(0.7), light: Color.white.opacity(0.45))
        return l
    }
}

/// Secondary text: white at `EtelLook.soft`, full white with Increase Contrast.
struct EtelSoft: ShapeStyle {
    func opacity(_ contrast: ColorSchemeContrast) -> Double { contrast == .increased ? 1 : EtelLook.soft }
    func resolve(in env: EnvironmentValues) -> Color.Resolved {
        VK.fg.opacity(opacity(env.colorSchemeContrast)).resolve(in: env)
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
        case .base: (0x2B665B, 0x235A56)
        case .hero: (0x226B55, 0x225966)
        case .breakfast: (0x775A12, 0x6E4A1A)
        case .morningSnack: (0x804C28, 0x70402C)
        case .lunch: (0x1F6B4D, 0x1C5D58)
        case .afternoonSnack: (0x8A4636, 0x783A3C)
        case .dinner: (0x78405C, 0x643A5C)
        case .drink: (0x226865, 0x21596A)
        }
    }

    /// The card's opaque paint. `quiet` (skipped, still ahead) leans back into the green, yet keeps its tone.
    func paint(quiet: Bool = false, lit: Bool = false) -> NKCardPaint {
        let back = Color(hex: 0x28534D)
        let amount = quiet ? 0.45 : 0
        let fill = [Color(hex: deep.0).mix(with: back, by: amount), Color(hex: deep.1).mix(with: back, by: amount)]
        let edge = lit ? [bright, bright.opacity(0.7)]
            : [bright.opacity(0.40 * (quiet ? 0.6 : 1)), bright.opacity(0.14)]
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

/// A pantry food group: its own drawing and colour. `tile` is the picture's background, `deep` the opaque card paint.
/// The group's name is always written beside it.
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

/// The ground of a drawer that draws its own page (the room's green; outside Étel the app's dark ground).
struct EtelGround: View {
    @Environment(\.nkRoomLook) private var look
    var body: some View {
        // Zárás Z5: behind a sheet of the new look stands the Porcelán ground, never the old food gradient
        if PorcelanLook.on {
            PC.ground.ignoresSafeArea()
        } else {
            LinearGradient(colors: look.ground ?? [NK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
    }
}
