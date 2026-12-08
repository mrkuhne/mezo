import SwiftUI

// A room may wear its own card paint, ground and text strength (mezo-r36n9.229). The defaults are the shared look,
// so a room that sets nothing looks the same as without this.

/// An opaque card: a static gradient and a matching edge. No blur, no material.
public struct NKCardPaint: Equatable, Sendable {
    public var fill: [Color], edge: [Color]
    /// The Kaja glass (mezo-r36n9.298): a rim that catches light at the top-left, a soft sheen and a light halo
    /// around the card. Off everywhere else.
    public var shine: Bool
    public init(fill: [Color], edge: [Color], shine: Bool = false) { self.fill = fill; self.edge = edge; self.shine = shine }
}

public struct NKRoomLook: Equatable, Sendable {
    /// nil = white 7 % glass.
    public var card: NKCardPaint?
    /// nil = the sky's own deep ground.
    public var ground: [Color]?
    /// nil = the hue's glow (the section head's tick and glyph).
    public var accent: Color?
    /// nil = the hue's glow (a lit number).
    public var hot: Color?
    /// nil = each element's own secondary opacity.
    public var soft: Double?
    public var naturalPhotos = false
    public var landOpacity = 0.28
    /// The mirrored land fades out at its lower edge too, so the page does not end in a line.
    public var landFades = false
    /// nil = white. The area head's name and icons, where they lie on the light top of the sky.
    public var headInk: Color?
    /// nil = no shade. A soft shade over the lower half of the area head's sky, behind its words.
    public var headShade: Color?
    /// `NKHueText` grows with the text size; false = its fixed size.
    public var proseScales = false
    public init() {}

    /// The opacity of secondary text: never below the element's own, full with Increase Contrast. Without a room
    /// strength it stays the element's own, also with Increase Contrast.
    func softOpacity(_ own: Double, _ contrast: ColorSchemeContrast) -> Double {
        guard let soft else { return own }
        return contrast == .increased ? 1 : max(own, soft)
    }

    func soft(_ own: Double, _ contrast: ColorSchemeContrast) -> Color {
        VK.fg.opacity(softOpacity(own, contrast))
    }
}

public extension EnvironmentValues {
    @Entry var nkRoomLook = NKRoomLook()
}

struct NKGlassModifier: ViewModifier {
    let radius: CGFloat
    @Environment(\.nkRoomLook) private var look
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if scheme == .light || look.card == nil || look.card?.shine == true {
            // light mode and the Kaja-minta rooms: the pillow card (§13.3)
            content.background(VKPillow(radius: radius, dark: scheme == .dark)
                .overlay(contrast == .increased ? shape.strokeBorder(VK.fg.opacity(0.6), lineWidth: 1) : nil))
        } else if let p = look.card, p.shine {
            content.background(
                shape.fill(LinearGradient(colors: p.fill, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.10), location: 0),
                                                               .init(color: .white.opacity(0), location: 0.45)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .overlay(shape.strokeBorder(contrast == .increased
                        ? AnyShapeStyle(Color.white.opacity(0.75))
                        : AnyShapeStyle(LinearGradient(stops: [.init(color: .white.opacity(0.55), location: 0),
                                                               .init(color: .white.opacity(0.10), location: 0.35),
                                                               .init(color: .white.opacity(0.06), location: 0.7),
                                                               .init(color: .white.opacity(0.28), location: 1)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing)), lineWidth: 1.2))
                    .background(shape.fill(Color.white.opacity(0.001))
                        .shadow(color: Color(white: 0.85).opacity(0.16), radius: 14)
                        .shadow(color: .black.opacity(0.45), radius: 10, y: 6))
            )
        } else if let p = look.card {
            content.background(
                shape.fill(LinearGradient(colors: p.fill, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.stroke(LinearGradient(colors: contrast == .increased ? [.white.opacity(0.75)] : p.edge,
                                                         startPoint: .top, endPoint: .bottom), lineWidth: 1))
            )
        } else {
            content.background(
                shape.fill(.white.opacity(0.07))
                    .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.03)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            )
        }
    }
}

struct NKPhotoToneModifier: ViewModifier {
    @Environment(\.nkRoomLook) private var look
    func body(content: Content) -> some View {
        content.saturation(look.naturalPhotos ? 1 : 0.8).brightness(look.naturalPhotos ? 0 : -0.06)
    }
}
