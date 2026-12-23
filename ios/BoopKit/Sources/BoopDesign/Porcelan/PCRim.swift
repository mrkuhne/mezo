import SwiftUI

// ATLAS · Porcelán — the bevelled edge of a round icon seat (owner, 2026-12-22, #301: „Mehet a finom").

private struct PCSeatLiftKey: EnvironmentKey { static let defaultValue = true }
public extension EnvironmentValues {
    /// Whether a round seat stands off its surface. The pressed-in surfaces (`PCWell` and its like) say no: a seat
    /// there keeps its bevelled edge but casts no shadow, because raised means tappable.
    var pcSeatLift: Bool {
        get { self[PCSeatLiftKey.self] }
        set { self[PCSeatLiftKey.self] = newValue }
    }
}

/// The disc under a round icon, in the icon's soft hue. Light comes from the upper left: the edge catches it there and
/// turns to blue-grey shade at the lower right, the face is graded the same way. The cast shadow is a radial gradient,
/// not a blur, so a scrolling list pays for a few plain fills only. With the new look off it is the flat disc.
///
/// For icons only: rings, charts, status dots, number badges and faces (an initial, the Atlas mark) stay as they are,
/// and a round button already has its own raised surface (`PCRoundButton`).
public struct PCSeatDisc: View {
    let fill: Color
    let size: CGFloat
    let look: Bool
    @Environment(\.pcSeatLift) private var lift
    @Environment(\.pcSkin) private var skin
    public init(fill: Color, size: CGFloat, look: Bool = PCLook.on) {
        self.fill = fill; self.size = size; self.look = look
    }

    public var body: some View {
        if look { bevelled } else { Circle().fill(fill).frame(width: size, height: size) }
    }

    private var bevelled: some View {
        ZStack {
            if lift { Circle().fill(skin.tile) }   // on a pressed-in surface the seat keeps that surface's quieter tone
            Circle().fill(fill)
            Circle().fill(LinearGradient(colors: [Self.faceLight, .clear, Self.faceShade],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)).opacity(PCRelief.k)
            Circle().strokeBorder(LinearGradient(stops: [.init(color: Self.edgeLight, location: 0.12),
                                                         .init(color: Self.edgeLight.opacity(0.25), location: 0.48),
                                                         .init(color: Self.edgeShade, location: 0.90)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: Self.edge(size))
                .opacity(PCRelief.k)
        }
        .frame(width: size, height: size)
        .background { if lift { cast.opacity(PCRelief.k) } }   // behind, so its reach never stretches the disc
        .accessibilityHidden(true)
    }

    /// The edge grows a little with the seat, between a hairline and a rim that would look like a ring.
    static func edge(_ size: CGFloat) -> CGFloat { 1.4 * Swift.min(1.2, Swift.max(0.8, size / 40)) }

    /// The glow above left and the shade below right, as two soft discs.
    private var cast: some View {
        let reach = size * 0.62, d = size * 0.05
        return ZStack {
            Self.soft(Self.castLight, reach: reach).offset(x: -d, y: -d)
            Self.soft(PC.shade(0.22), reach: reach).offset(x: d, y: d * 1.5)
        }
    }

    private static func soft(_ color: Color, reach: CGFloat) -> some View {
        Circle().fill(RadialGradient(stops: [.init(color: color, location: 0.68), .init(color: color.opacity(0.35), location: 0.84),
                                             .init(color: color.opacity(0), location: 1)],
                                     center: .center, startRadius: 0, endRadius: reach))
            .frame(width: reach * 2, height: reach * 2)
    }

    // the porcelain's own light and its blue-grey shade, never a neutral grey outline
    private static let edgeLight = Color.vk(.white.opacity(0.26), light: .white)
    private static let edgeShade = Color.vk(.black.opacity(0.32), light: PC.hex(0x26405C, 0.20))
    private static let faceLight = Color.vk(.white.opacity(0.06), light: .white.opacity(0.5))
    private static let faceShade = Color.vk(.black.opacity(0.15), light: PC.hex(0x26405C, 0.07))
    private static let castLight = Color.vk(.white.opacity(0.06), light: .white.opacity(0.9))
}
