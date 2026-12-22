import SwiftUI

// LOOK TRIAL (mezo-r36n9.421.46), not for main before the owner's OK: a round icon seat with a bevelled edge.

/// How strong the bevelled edge of a round seat is. DEBUG `-pcRim finom|eros` picks one for the comparison;
/// without it the seat is the flat disc it always was.
public enum PCRimLevel: Sendable {
    case off, fine, strong
    public static let current: PCRimLevel = {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "pcRim") {
        case "finom": return .fine
        case "eros": return .strong
        default: return .off
        }
        #else
        return .off
        #endif
    }()
}

private struct PCSeatLiftKey: EnvironmentKey { static let defaultValue = true }
public extension EnvironmentValues {
    /// Whether a round seat stands off its surface. A pressed-in surface says no: there the seat keeps its bevelled
    /// edge but casts no shadow, because raised means tappable.
    var pcSeatLift: Bool {
        get { self[PCSeatLiftKey.self] }
        set { self[PCSeatLiftKey.self] = newValue }
    }
}

/// The disc under a round icon. Light comes from the upper left: the edge catches it there and turns to teal-grey
/// shade at the lower right, the face is graded the same way. The cast shadow is a radial gradient, not a blur, so a
/// scrolling list pays for a few plain fills only.
public struct PCSeatDisc: View {
    let fill: Color
    let size: CGFloat
    let level: PCRimLevel
    @Environment(\.pcSeatLift) private var lift
    @Environment(\.pcSkin) private var skin
    public init(fill: Color, size: CGFloat, level: PCRimLevel = .current) { self.fill = fill; self.size = size; self.level = level }

    public var body: some View {
        if level == .off {
            Circle().fill(fill)
        } else {
            let strong = level == .strong
            let edge = (strong ? 2.0 : 1.4) * Swift.min(1.2, Swift.max(0.8, size / 40))
            ZStack {
                if lift { Circle().fill(skin.tile) }   // on a pressed-in surface the seat keeps that surface's quieter tone
                Circle().fill(fill)
                // the face: a breath of light on top, of shade below
                Circle().fill(LinearGradient(colors: [PCRimInk.faceLight(strong), .clear, PCRimInk.faceShade(strong)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                // the inner side of the bevel, lit the other way round
                if strong {
                    Circle().inset(by: edge)
                        .strokeBorder(LinearGradient(colors: [PCRimInk.edgeShade(false).opacity(0.55), .clear, PCRimInk.edgeLight(false).opacity(0.55)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                }
                // the edge itself
                Circle().strokeBorder(LinearGradient(stops: [.init(color: PCRimInk.edgeLight(strong), location: 0.12),
                                                             .init(color: PCRimInk.edgeLight(strong).opacity(0.25), location: 0.48),
                                                             .init(color: PCRimInk.edgeShade(strong), location: 0.90)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: edge)
            }
            .frame(width: size, height: size)
            .background { if lift { cast(strong) } }   // behind, so its reach never stretches the disc
        }
    }

    /// The shade below right and the glow above left, as two soft discs.
    private func cast(_ strong: Bool) -> some View {
        let shade = PC.shade(strong ? 0.34 : 0.22), reach = size * (strong ? 0.68 : 0.62), d = size * (strong ? 0.075 : 0.05)
        return ZStack {
            soft(PCRimInk.castLight(strong), reach: reach).offset(x: -d, y: -d)
            soft(shade, reach: reach).offset(x: d, y: d * 1.5)
        }
    }

    private func soft(_ color: Color, reach: CGFloat) -> some View {
        Circle().fill(RadialGradient(stops: [.init(color: color, location: 0.68), .init(color: color.opacity(0.35), location: 0.84),
                                             .init(color: color.opacity(0), location: 1)],
                                     center: .center, startRadius: 0, endRadius: reach))
            .frame(width: reach * 2, height: reach * 2)
    }
}

/// The light and shade of the edge, in both looks. The shade is the porcelain's blue-grey, never a neutral grey.
private enum PCRimInk {
    static func edgeLight(_ strong: Bool) -> Color { Color.vk(.white.opacity(strong ? 0.42 : 0.26), light: .white) }
    static func edgeShade(_ strong: Bool) -> Color {
        Color.vk(.black.opacity(strong ? 0.50 : 0.32), light: PC.hex(0x26405C, strong ? 0.34 : 0.20))
    }
    static func faceLight(_ strong: Bool) -> Color { Color.vk(.white.opacity(strong ? 0.10 : 0.06), light: .white.opacity(strong ? 0.75 : 0.5)) }
    static func faceShade(_ strong: Bool) -> Color {
        Color.vk(.black.opacity(strong ? 0.26 : 0.15), light: PC.hex(0x26405C, strong ? 0.13 : 0.07))
    }
    static func castLight(_ strong: Bool) -> Color { Color.vk(.white.opacity(strong ? 0.10 : 0.06), light: .white.opacity(0.9)) }
}
