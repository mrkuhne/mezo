import SwiftUI

// Living Atlas type (mezo-r36n9.415): Avenir Next for headlines and figures (it ships with iOS), the system face for
// running text. No serif, no rounded digits, no wide tracking.
public enum ATType {
    public enum Weight: Sendable {
        case regular, medium, demi, bold
        var face: String {
            switch self {
            case .regular: "AvenirNext-Regular"
            case .medium: "AvenirNext-Medium"
            case .demi: "AvenirNext-DemiBold"
            case .bold: "AvenirNext-Bold"
            }
        }
    }
    /// Scales with Dynamic Type, relative to `style`.
    public static func display(_ size: CGFloat, _ weight: Weight = .demi, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(weight.face, size: size, relativeTo: style)
    }
    /// A fixed size (figures inside a dial or a chart).
    public static func fixed(_ size: CGFloat, _ weight: Weight = .demi) -> Font {
        .custom(weight.face, fixedSize: size)
    }
}

extension Font {
    // The illustrated pass (final art direction): confident headings in Avenir Next Bold, every figure in Avenir Next
    // Medium — one weight for headlines, one for numbers, whatever the call site asked for in the shipped look.

    /// A headline by look: the shipped serif, or Avenir Next in the Atlas looks. `size` is the point size at the
    /// default text size; it scales with `style`.
    public static func vkDisplay(_ style: Font.TextStyle, size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        VKLook.current.atlas ? ATType.display(size, VKLook.current.rich ? .bold : .demi, relativeTo: style) : .system(style, design: .serif).weight(weight)
    }
    /// A fixed-size headline by look (the shipped look used a serif at this size).
    public static func vkDisplay(fixed size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        // fixed in both looks: these lines sit in tight cards and did not grow with the text size before either
        VKLook.current.atlas ? ATType.fixed(size * 0.94, VKLook.current.rich ? .bold : .demi) : .system(size: size, weight: weight, design: .serif)
    }
    /// A big figure by look: the shipped rounded digits, or Avenir Next.
    public static func vkFigure(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        if VKLook.current.rich { return ATType.fixed(size * 0.98, .medium) }
        return VKLook.current.atlas ? ATType.fixed(size * 0.96, weight == .bold ? .bold : .demi) : .system(size: size, weight: weight, design: .rounded)
    }
    /// A text-style figure by look.
    public static func vkFigure(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        if VKLook.current.rich { return ATType.display(ATType.points(style), .medium, relativeTo: style) }
        return VKLook.current.atlas ? .system(style).weight(weight) : .system(style, design: .rounded).weight(weight)
    }
    /// A card or section heading that the shipped look sets in the system face: Avenir Next Bold in the illustrated pass.
    public static func vkHeading(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        VKLook.current.rich ? ATType.display(ATType.points(style), .bold, relativeTo: style) : .system(style).weight(weight)
    }
}

extension ATType {
    /// The default point size of a text style (the base a custom face scales from).
    static func points(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        default: 11
        }
    }
}
