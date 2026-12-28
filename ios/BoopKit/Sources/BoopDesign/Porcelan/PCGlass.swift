import SwiftUI

// ATLAS · Porcelán — SPIKE (mezo-r36n9.548): the same look in glass. Launch argument `-pcGlass 1|2`, nothing = today's look.
// 1 = only what floats over the page (header buttons, bottom bar, toasts); 2 = every card and well too.
//
// Two materials on purpose. What content really scrolls under is the system's own Liquid Glass. A card lies on the
// page's still, blur-free ground, where a real blur would show the same picture for a far higher price on every
// frame, so it is drawn: a see-through pane, a lit edge, a slanting shine.
public enum PCGlass {
    public static let mode: Int = {
        #if DEBUG
        return UserDefaults.standard.integer(forKey: "pcGlass")
        #else
        return 0
        #endif
    }()
    static var floats: Bool { mode >= 1 }
    static var cards: Bool { mode >= 2 }

    // the dark pane is smoked glass: the ground's light comes through, the small grey words stay readable on it
    static let smoke = Color.vk(PC.hex(0x131C2A, 0.50), light: .white.opacity(0.30))
    static let pane = Color.vk(.white.opacity(0.12), light: .white.opacity(0.46))
    static let paneLow = Color.vk(.white.opacity(0.02), light: .white.opacity(0.22))
    /// A small pill drawn in the tile's colour, on a card.
    public static var chip: Color { cards ? Color.vk(PC.hex(0x0C1420, 0.42), light: .white.opacity(0.62)) : PC.tile }
    static let edgeLight = Color.vk(.white.opacity(0.78), light: .white)
    static let edgeMid = Color.vk(.white.opacity(0.10), light: .white.opacity(0.45))
    static let edgeLow = Color.vk(.white.opacity(0.38), light: PC.hex(0x26405C, 0.14))
    static let shine = Color.vk(.white.opacity(0.13), light: .white.opacity(0.55))
    static let well = Color.vk(.black.opacity(0.24), light: PC.hex(0x26405C, 0.075))
}

private struct PCGlassFloatKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Surfaces under this view float over scrolling content (the header), so they are real glass.
    public var pcGlassFloat: Bool { get { self[PCGlassFloatKey.self] } set { self[PCGlassFloatKey.self] = newValue } }
}

/// The system's glass, for what content scrolls under.
struct PCGlassFloat: View {
    var radius: CGFloat
    var tint: Color?
    var body: some View {
        #if os(iOS)
        Color.clear.glassEffect(.regular.tint(tint ?? Color.vk(PC.hex(0x121A26, 0.34), light: .white.opacity(0.35))), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
        #else
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.regularMaterial)
        #endif
    }
}

/// A card's pane: the ground's colours come through, the edge catches light top-left and, fainter, bottom-right.
struct PCGlassPane: View {
    var radius: CGFloat
    var tint: PCHue?
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(PCGlass.smoke)
            .overlay { if tint != nil { shape.fill(PCGlass.smoke.opacity(0.8)) } }   // under a coloured pane the words need more smoke
            .overlay(shape.fill(LinearGradient(colors: [PCGlass.pane, PCGlass.paneLow], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay {
                ZStack {
                    if let tint {
                        LinearGradient(colors: [tint.strong.opacity(0.20), tint.strong.opacity(0.08)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading)
                    }
                    LinearGradient(stops: [.init(color: PCGlass.shine, location: 0), .init(color: PCGlass.shine.opacity(0), location: 0.42)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                .clipShape(shape)
            }
            .overlay {
                LinearGradient(stops: [.init(color: PCGlass.edgeLight, location: 0), .init(color: PCGlass.edgeMid, location: 0.38),
                                       .init(color: PCGlass.edgeMid, location: 0.66), .init(color: PCGlass.edgeLow, location: 1)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .mask {
                        // the bright cut edge, and inside it a faint wider one: the pane has a thickness
                        ZStack {
                            shape.strokeBorder(.black.opacity(0.20), lineWidth: 4)
                            shape.strokeBorder(.black, lineWidth: 1.2)
                        }
                    }
            }
            .accessibilityHidden(true)
    }
}

/// Under the pinned buttons of a sheet: the ground in today's look, in glass a frosted strip that melts in at its top.
public struct PCFootFloor: View {
    @Environment(\.pcSkin) private var skin
    public init() {}
    public var body: some View {
        if PCGlass.cards {
            Rectangle().fill(.ultraThinMaterial)
                .padding(.top, -18)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35)], startPoint: .top, endPoint: .bottom)
                    .padding(.top, -18))
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            skin.ground.opacity(0.92)
        }
    }
}

/// A pressed-in reading in glass: a darker, see-through hollow.
struct PCGlassWell: View {
    var radius: CGFloat
    var tint: PCHue?
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill((tint?.strong.opacity(0.24) ?? PCGlass.well).shadow(.inner(color: PC.shade(0.14), radius: 3, x: 1.5, y: 2)))
            .overlay {
                LinearGradient(colors: [PCGlass.edgeMid.opacity(0.3), PCGlass.edgeLow], startPoint: .top, endPoint: .bottom)
                    .mask { shape.strokeBorder(.black, lineWidth: 0.75) }
            }
            .accessibilityHidden(true)
    }
}

/// What the glass needs behind it to be seen as glass: soft lights in the page's own hue and the ground's two washes.
struct PCGlassLights: View {
    @Environment(\.pcSkin) private var skin
    private static let strength = Color.vk(.white.opacity(0.54), light: .white.opacity(0.42))
    var body: some View {
        ZStack {
            light(skin.hue.strong, x: 0.95, y: 0.10, r: 380)
            light(PC.blue, x: 0.0, y: 0.42, r: 360)
            light(skin.hue.strong, x: 0.85, y: 0.72, r: 340)
            light(PC.rose, x: 0.05, y: 0.98, r: 320)
        }
        .mask(Self.strength)
    }
    private func light(_ c: Color, x: Double, y: Double, r: CGFloat) -> some View {
        RadialGradient(stops: [.init(color: c.opacity(0.85), location: 0), .init(color: c.opacity(0.34), location: 0.45), .init(color: c.opacity(0), location: 1)],
                       center: .init(x: x, y: y), startRadius: 0, endRadius: r)
    }
}
