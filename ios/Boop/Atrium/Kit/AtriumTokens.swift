import SwiftUI
import BoopDesign

// ATLAS · Atrium — the design experiment's tokens (mezo-r36n9.428, docs/design_2.0/prototypes/atlas-atrium).
// "A sunlit room for your data": ivory wall, stone floor, one sage accent, champagne hairlines, mineral data hues.
// Light and dark are two times of day of the same room — dark is the night atrium, not an inversion.

/// The look switch. On by default on this branch; `-atrium NO` shows the baseline look for comparison.
enum AtriumLook {
    static let isOn: Bool = {
        let d = UserDefaults.standard
        return d.object(forKey: "atrium") == nil ? true : d.bool(forKey: "atrium")
    }()
}

/// Colour, shape and spacing tokens.
enum AT {
    // Surfaces
    /// The wall behind the hero (the room itself).
    static let wall = Color.vk(Color(hex: 0x101513), light: Color(hex: 0xF4EFE6))
    static let wallDeep = Color.vk(Color(hex: 0x0B0F0D), light: Color(hex: 0xEAE3D6))
    /// The floor: the opaque panel the page's content rests on.
    static let floor = Color.vk(Color(hex: 0x161C19), light: Color(hex: 0xF7F3EC))
    /// A quiet card on the floor.
    static let plate = Color.vk(Color(hex: 0x1F2622), light: Color.white.opacity(0.72))
    /// A pressed / selected fill on the floor.
    static let well = Color.vk(Color(hex: 0x252E29), light: Color(hex: 0xF0EBE0))

    // Ink
    static let ink = Color.vk(Color(hex: 0xF2EEE4), light: Color(hex: 0x3A3B35))
    static let ink2 = Color.vk(Color(hex: 0xF2EEE4).opacity(0.70), light: Color(hex: 0x5F6058))
    static let ink3 = Color.vk(Color(hex: 0xF2EEE4).opacity(0.50), light: Color(hex: 0x86877E))
    static let hairline = Color.vk(Color(hex: 0xF2EEE4).opacity(0.11), light: Color(hex: 0x3A3B35).opacity(0.10))
    static let track = Color.vk(Color(hex: 0xF2EEE4).opacity(0.09), light: Color(hex: 0x3A3B35).opacity(0.08))
    /// Text on a sage fill.
    static let onSage = Color.vk(Color(hex: 0x101513), light: Color(hex: 0xFBF8F2))

    // The accent
    static let sage = Color.vk(Color(hex: 0x9DB38F), light: Color(hex: 0x7E9579))
    /// Sage that is safe as small text.
    static let sageDeep = Color.vk(Color(hex: 0xB7CBAA), light: Color(hex: 0x586E54))
    static let sageSoft = Color.vk(Color(hex: 0x2B372C), light: Color(hex: 0xDCE3D5))

    // Champagne
    static let gold = Color.vk(Color(hex: 0xD9BE86), light: Color(hex: 0xC8B07F))
    static let goldDeep = Color.vk(Color(hex: 0xE3CB98), light: Color(hex: 0x8C7442))

    // Mineral data hues
    static let jade = Color.vk(Color(hex: 0x8FC0B3), light: Color(hex: 0x86A08E))
    static let dusk = Color.vk(Color(hex: 0x9DB8CB), light: Color(hex: 0x8C9BA1))
    static let sand = Color.vk(Color(hex: 0xDDBB72), light: Color(hex: 0xC8B07F))
    static let clay = Color.vk(Color(hex: 0xD98C6F), light: Color(hex: 0xA88763))
    static let stone = Color.vk(Color(hex: 0x8C9189), light: Color(hex: 0x9A9C93))

    /// The colour of shadows (a deep olive, never pure black).
    static let shade = Color.vk(Color(hex: 0x000000), light: Color(hex: 0x4A3E28))

    // Shape
    static let slabRadius: CGFloat = 28
    static let plateRadius: CGFloat = 24
    static let chipRadius: CGFloat = 14
    /// The page's side margin.
    static let margin: CGFloat = 16
    static let gap: CGFloat = 12
    /// Room the bottom bar needs under the last content.
    static let barRoom: CGFloat = 112
}

/// A data hue with its text-safe partner.
struct ATHue: Equatable, Sendable {
    let color: Color
    let text: Color
    static let sage = ATHue(color: AT.sage, text: AT.sageDeep)
    static let gold = ATHue(color: AT.gold, text: AT.goldDeep)
    static let jade = ATHue(color: AT.jade, text: Color.vk(Color(hex: 0x9FCDC1), light: Color(hex: 0x5A7563)))
    static let dusk = ATHue(color: AT.dusk, text: Color.vk(Color(hex: 0xAEC6D7), light: Color(hex: 0x5E6D73)))
    static let sand = ATHue(color: AT.sand, text: Color.vk(Color(hex: 0xE5C988), light: Color(hex: 0x7C6640)))
    static let clay = ATHue(color: AT.clay, text: Color.vk(Color(hex: 0xE39F85), light: Color(hex: 0x7E6243)))
    static let stone = ATHue(color: AT.stone, text: AT.ink2)

    // The app's existing meanings
    static let terheles = clay
    static let regeneracio = sage
    static let alvas = dusk
    static let protein = clay
    static let carbs = sand
    static let fat = jade
}

// MARK: - Type

extension Font {
    /// Measurements: Outfit Light, scaling with the user's text size.
    static func atNumber(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(.light)
    }
    /// Titles and names of things: Outfit, a touch heavier.
    static func atTitle(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// Atlas speaking: round 2 follows the reference — a clean sans, a touch heavier (no serif).
    static func atVoice(_ style: Font.TextStyle = .title3) -> Font { .system(style, design: .default).weight(.semibold) }
}

extension View {
    /// A small uppercase label: what a number or a section is.
    func atLabel(_ color: Color = AT.ink3) -> some View {
        font(.caption2.weight(.semibold)).tracking(1.2).textCase(.uppercase).foregroundStyle(color)
    }
    /// The ATLAS wordmark's type.
    func atWordmark() -> some View {
        font(.custom(Lagy.outfitFamily, size: 12, relativeTo: .caption).weight(.medium)).tracking(4.2)
    }
}

// MARK: - Motion

/// The motion words of the Atrium. Every view uses these; none has its own curve.
enum ATMotion {
    /// A control answering the finger (100–180 ms).
    static let micro = Animation.snappy(duration: 0.14)
    /// A component changing in place (180–300 ms).
    static let component = Animation.smooth(duration: 0.26)
    /// The bar's morph, a header settling, a sheet-like move: a spring that can be interrupted mid-flight.
    static let nav = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// One main page taking another's place.
    static let page = Animation.smooth(duration: 0.30)
    /// Loaded content replacing its skeleton; a gauge filling.
    static let reveal = Animation.smooth(duration: 0.42)
    /// The n-th item of a group arriving.
    static func stagger(_ index: Int) -> Animation { .smooth(duration: 0.36).delay(Double(index) * 0.045) }
}

/// The press feel of every Atrium button: it sinks a little and ticks. Reduce Motion: it only dims.
struct ATPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scale: CGFloat = 0.965
    var tick = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(ATMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: configuration.isPressed) { _, now in now && tick }
    }
}
