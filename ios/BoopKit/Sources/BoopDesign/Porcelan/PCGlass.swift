import SwiftUI

// ATLAS · Porcelán in glass (mezo-r36n9.548, owner 2026-12-28): the material of every surface in the app.
//
// Two materials on purpose. What content really scrolls under (header buttons, bottom bar, toasts) is the system's own
// Liquid Glass. A card lies on the page's still, blur-free ground, where a real blur would show the same picture for a
// far higher price on every frame, so it is drawn: a see-through pane, a hairline of light at the edge, a slanting
// shine. With „Reduce Transparency" on, the surfaces fall back to solid porcelain (`PCSurfaces.swift`).
public enum PCGlass {
    // the dark pane is smoked glass: the ground's light comes through, the small grey words stay readable on it
    static let smoke = PC.hex(0x131C2A, 0.50)
    public static let pane: Color = .white.opacity(0.12)
    public static let paneLow: Color = .white.opacity(0.02)
    /// A small pill drawn in the tile's colour, on a card.
    public static let chip = PC.hex(0x0C1420, 0.42)
    static let edgeLight: Color = .white.opacity(0.62)
    static let edgeMid: Color = .white.opacity(0.10)
    static let edgeLow: Color = .white.opacity(0.28)
    static let shine: Color = .white.opacity(0.13)
    static let well: Color = .black.opacity(0.24)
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
        Color.clear.glassEffect(.regular.tint(tint ?? PC.hex(0x121A26, 0.34)), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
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
                    .mask { shape.strokeBorder(.black, lineWidth: 0.6) }   // a hairline (owner, 2026-12-28: a thicker edge looks chunky)
            }
            .accessibilityHidden(true)
    }
}

/// Under the pinned buttons of a sheet or a step: a frosted strip that melts in at its top. A tap beside a button stops
/// here and never reaches the row scrolled under it; only the melting edge above the strip lets taps through.
public struct PCFootFloor: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init() {}
    public var body: some View {
        ZStack {
            skin.ground.opacity(0.01)   // catches the taps
            Group {
                if solid {
                    LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0), .init(color: skin.ground.opacity(0.94), location: 0.3),
                                           .init(color: skin.ground.opacity(0.94), location: 1)], startPoint: .top, endPoint: .bottom)
                } else {
                    Rectangle().fill(.ultraThinMaterial)
                        .padding(.top, -18)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.35)], startPoint: .top, endPoint: .bottom)
                            .padding(.top, -18))
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityHidden(true)
    }
}

/// Behind a head or a field pinned over a scrolling page: frosted, so what runs under it never reads through, and a tap
/// on it never reaches the row below.
public struct PCHeadFloor: View {
    @Environment(\.pcSkin) private var skin
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init() {}
    public var body: some View {
        ZStack {
            if !solid { Rectangle().fill(.ultraThinMaterial) }
            skin.ground.opacity(solid ? 0.96 : 0.5)
        }
        .accessibilityHidden(true)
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
                    .mask { shape.strokeBorder(.black, lineWidth: 0.5) }
            }
            .accessibilityHidden(true)
    }
}

/// What the glass needs behind it to be seen as glass: soft lights in the page's own hue and the ground's two washes.
struct PCGlassLights: View {
    @Environment(\.pcSkin) private var skin
    private static let strength: Color = .white.opacity(0.54)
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
