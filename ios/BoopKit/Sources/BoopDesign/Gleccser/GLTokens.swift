import SwiftUI

// Atlas „Gleccser” (design experiment, mezo-r36n9.430): the tokens of the ice look. One hue family, depth instead
// of colour: the higher a thing floats, the brighter and more solid it is. Light = on the ice in daylight,
// dark = under the ice at night; both come from the same tokens, neither is the other inverted.

/// Is the Gleccser look on? Default yes on the experiment branch; `-look eredeti` shows the app as it is on main.
public enum GLLook {
    public static let on: Bool = UserDefaults.standard.string(forKey: "look") != "eredeti"
        // the test runs keep asserting the shipped look; the experiment never changes what the tests pin
        && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
}

public enum GL {
    // MARK: ground (the atmosphere's three stops, top to bottom) and the one flat ground colour
    public static let skyTop = Color.vk(Color(hex: 0x0D2743), light: Color(hex: 0xD3E6F6))
    public static let skyMid = Color.vk(Color(hex: 0x091C31), light: Color(hex: 0xE4F0FA))
    public static let skyLow = Color.vk(Color(hex: 0x061321), light: Color(hex: 0xF2F7FC))
    public static let ground = Color.vk(Color(hex: 0x081A2D), light: Color(hex: 0xEAF2FA))

    // MARK: ink
    public static let ink = Color.vk(Color(hex: 0xEAF4FF), light: Color(hex: 0x0F2944))
    public static let ink2 = Color.vk(Color(hex: 0xB3C8DD), light: Color(hex: 0x3B5B7B))
    public static let ink3 = Color.vk(Color(hex: 0x7F9BB8), light: Color(hex: 0x527091))
    /// Ink on a filled (azure) control: white in both looks.
    public static let onFill = Color.white

    // MARK: the brand blue (controls, selection) and its bright end
    public static let azure = Color.vk(Color(hex: 0x4FB3FF), light: Color(hex: 0x1273D4))
    public static let cyan = Color.vk(Color(hex: 0x62E0F5), light: Color(hex: 0x2FC3E6))
    /// The filled control's two stops — white text stays readable on both ends, in both looks.
    public static let fillA = Color.vk(Color(hex: 0x1A78E0), light: Color(hex: 0x1273D4))
    public static let fillB = Color.vk(Color(hex: 0x1E9CE4), light: Color(hex: 0x1894DB))

    // MARK: signals — the only warm things in the app
    public static let amber = Color.vk(Color(hex: 0xFFBE5C), light: Color(hex: 0xE8962E))
    public static let amberText = Color.vk(Color(hex: 0xFFCB7A), light: Color(hex: 0x9C5B00))
    public static let done = Color.vk(Color(hex: 0x4FD6A0), light: Color(hex: 0x1E9E6A))
    public static let doneText = Color.vk(Color(hex: 0x6BE0B0), light: Color(hex: 0x0F7A50))
    public static let worse = Color.vk(Color(hex: 0xFF8A75), light: Color(hex: 0xD9503C))
    public static let worseText = Color.vk(Color(hex: 0xFF9E8C), light: Color(hex: 0xB93A28))

    // MARK: frost — the Explore layer's surface
    public static let frost = Color.vk(.white.opacity(0.07), light: .white.opacity(0.64))
    public static let frostHigh = Color.vk(.white.opacity(0.12), light: .white.opacity(0.86))
    public static let frostLow = Color.vk(.white.opacity(0.04), light: .white.opacity(0.38))
    public static let rimTop = Color.vk(.white.opacity(0.28), light: .white.opacity(0.98))
    public static let rimLow = Color.vk(.white.opacity(0.03), light: .white.opacity(0.30))
    public static let shadow = Color.vk(.black.opacity(0.34), light: Color(hex: 0x2B6CB0).opacity(0.13))
    public static let track = Color.vk(.white.opacity(0.10), light: Color(hex: 0x0F2944).opacity(0.08))
    public static let hairline = Color.vk(.white.opacity(0.09), light: Color(hex: 0x0F2944).opacity(0.09))

    // MARK: macro colours (data, not decoration), tuned to sit in the cold family
    // The old kit's identity hues, moved into the cold family (the look switch remaps `VK.terheles` … to these):
    // load = cyan (Edzés), recovery = azure (Ma), sleep = polar violet (Test), food = teal (Étel).
    public static let hTerheles = Color.vk(Color(hex: 0x4FD4F7), light: Color(hex: 0x1BA3D6))
    public static let hTerheles2 = Color.vk(Color(hex: 0x9BE7FB), light: Color(hex: 0x56C2E8))
    public static let hRegen = Color.vk(Color(hex: 0x4FB3FF), light: Color(hex: 0x2A8AE6))
    public static let hRegen2 = Color.vk(Color(hex: 0x9AD3FF), light: Color(hex: 0x5AA9F0))
    public static let hAlvas = Color.vk(Color(hex: 0x9D8CFF), light: Color(hex: 0x6E5CF2))
    public static let hAlvas2 = Color.vk(Color(hex: 0xC2B5FF), light: Color(hex: 0x9485FF))
    public static let hKaja = Color.vk(Color(hex: 0x45D9C8), light: Color(hex: 0x12A898))
    public static let hKaja2 = Color.vk(Color(hex: 0x9AEBDF), light: Color(hex: 0x4CC9BA))

    public static let protein = Color.vk(Color(hex: 0xF58FAE), light: Color(hex: 0xD9557F))
    public static let carbs = Color.vk(Color(hex: 0xFFC96B), light: Color(hex: 0xDE9A26))
    public static let fat = Color.vk(Color(hex: 0x7FB8FF), light: Color(hex: 0x3F8BE8))

    // MARK: spacing (4-pt scale), radii
    public static let s1: CGFloat = 4, s2: CGFloat = 8, s3: CGFloat = 12, s4: CGFloat = 16, s5: CGFloat = 20,
                      s6: CGFloat = 24, s8: CGFloat = 32, s10: CGFloat = 40
    /// The page's side margin.
    public static let margin: CGFloat = 20
    public static let rChip: CGFloat = 12, rTile: CGFloat = 18, rPane: CGFloat = 28
    /// Room for the tab bar and the „Kérdezd Atlastól” row under a main page.
    public static let barRoom: CGFloat = 150
}

/// A main page's own cold tint: only in the atmosphere, the porcelain object's light and data fills — controls stay azure.
public struct GLTint: Sendable, Equatable {
    public let strong: Color
    public let soft: Color
    public init(strong: Color, soft: Color) { self.strong = strong; self.soft = soft }

    public static let ma = GLTint(strong: Color.vk(Color(hex: 0x4FB3FF), light: Color(hex: 0x1273D4)),
                                  soft: Color.vk(Color(hex: 0x2E7FD0), light: Color(hex: 0x8CC8FF)))
    public static let etel = GLTint(strong: Color.vk(Color(hex: 0x45D9C8), light: Color(hex: 0x0C968E)),
                                    soft: Color.vk(Color(hex: 0x1F8F88), light: Color(hex: 0x8FE3D6)))
    public static let naplo = GLTint(strong: Color.vk(Color(hex: 0x93A4FF), light: Color(hex: 0x4E61D6)),
                                     soft: Color.vk(Color(hex: 0x4A58C2), light: Color(hex: 0xB6C0FF)))
    public static let edzes = GLTint(strong: Color.vk(Color(hex: 0x4FD4F7), light: Color(hex: 0x0A86B8)),
                                     soft: Color.vk(Color(hex: 0x1C88B0), light: Color(hex: 0x7DDCF5)))
    public static let test = GLTint(strong: Color.vk(Color(hex: 0xB49CFF), light: Color(hex: 0x6A4FD8)),
                                    soft: Color.vk(Color(hex: 0x5D45BF), light: Color(hex: 0xC9BCFF)))
}

/// Type: Outfit for names and numbers, Manrope for reading. Every size follows Dynamic Type.
public enum GLType {
    public static func display(_ size: CGFloat, _ weight: Font.Weight = .semibold,
                               relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    public static func text(_ size: CGFloat, _ weight: Font.Weight = .medium,
                            relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Lagy.manropeFamily, size: size, relativeTo: style).weight(weight)
    }
    /// The page's name in the header.
    public static let page = display(36, .semibold, relativeTo: .largeTitle)
    /// Atlas's one-sentence reading at the top of a page.
    public static let reading = display(25, .medium, relativeTo: .title2)
    public static let title = display(20, .semibold, relativeTo: .title3)
    public static let numberXL = display(46, .medium, relativeTo: .largeTitle)
    public static let numberL = display(30, .medium, relativeTo: .title)
    public static let numberM = display(21, .medium, relativeTo: .title3)
    public static let body = text(16, .medium)
    public static let callout = text(15, .medium, relativeTo: .callout)
    public static let strong = text(15, .bold, relativeTo: .callout)
    public static let caption = text(13, .semibold, relativeTo: .footnote)
    /// The small spaced label above a value or a section.
    public static let label = text(11.5, .bold, relativeTo: .caption2)
    public static let button = display(16.5, .semibold, relativeTo: .headline)
}

/// Motion: three speeds, one spring character. With Reduce Motion every move becomes a short fade.
public enum GLMotion {
    /// A press, a tick, a chip (≈ 0.16 s).
    public static let micro = Animation.snappy(duration: 0.16)
    /// A component changing state: a lens filling, a pane opening (≈ 0.3 s).
    public static let component = Animation.spring(response: 0.34, dampingFraction: 0.84)
    /// A whole surface moving: the day changing, the header folding (≈ 0.4 s).
    public static let navigation = Animation.spring(response: 0.44, dampingFraction: 0.88)
    /// The calm fade used instead of movement.
    public static let fade = Animation.easeOut(duration: 0.2)
    /// Delay between two neighbours arriving one after the other.
    public static let stagger: Double = 0.045

    public static func pick(_ animation: Animation, reduce: Bool) -> Animation { reduce ? fade : animation }
}

public extension View {
    /// The small spaced label style („REGENERÁCIÓ”).
    func glLabel(_ color: Color = GL.ink3) -> some View {
        font(GLType.label).tracking(1.1).textCase(.uppercase).foregroundStyle(color)
    }

    /// Arrives with a short rise and fade, one after the other by `index`; a plain fade with Reduce Motion.
    func glReveal(_ index: Int = 0) -> some View { modifier(GLReveal(index: index)) }
}

private struct GLReveal: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 14)
            .onAppear {
                guard !shown else { return }
                withAnimation(GLMotion.pick(GLMotion.navigation, reduce: reduce).delay(Double(min(index, 8)) * GLMotion.stagger)) {
                    shown = true
                }
            }
    }
}
