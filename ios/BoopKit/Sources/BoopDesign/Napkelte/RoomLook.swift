import SwiftUI

// SPIKE (mezo-r36n9.229): a room may wear its own card paint, ground and text strength. The defaults ARE today's look,
// so a room that sets nothing looks exactly as before. Only Étel sets it.

/// An opaque card: a static gradient and a matching edge. No blur, no material.
public struct NKCardPaint: Equatable, Sendable {
    public var fill: [Color], edge: [Color]
    public init(fill: [Color], edge: [Color]) { self.fill = fill; self.edge = edge }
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
    func soft(_ own: Double, _ contrast: ColorSchemeContrast) -> Color {
        guard let soft else { return .white.opacity(own) }
        return .white.opacity(contrast == .increased ? 1 : max(own, soft))
    }
}

public extension EnvironmentValues {
    @Entry var nkRoomLook = NKRoomLook()
}

struct NKGlassModifier: ViewModifier {
    let radius: CGFloat
    @Environment(\.nkRoomLook) private var look
    @Environment(\.colorSchemeContrast) private var contrast
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if let p = look.card {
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
