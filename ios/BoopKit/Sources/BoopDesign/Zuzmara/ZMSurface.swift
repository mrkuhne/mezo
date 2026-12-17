import SwiftUI

// MARK: - motion

/// The motion tokens (canon §6). Reduce Motion: `ZMMotion.resolve` turns every spring into a short fade.
public enum ZMMotion {
    public static let tap = Animation.snappy(duration: 0.14)
    public static let component = Animation.spring(response: 0.28, dampingFraction: 0.86)
    public static let navigation = Animation.spring(response: 0.38, dampingFraction: 0.82)
    public static let reveal = Animation.easeOut(duration: 0.32)
    public static let numeric = Animation.smooth(duration: 0.45)
    public static let chart = Animation.easeInOut(duration: 0.6)
    public static let still = Animation.easeInOut(duration: 0.2)

    public static func resolve(_ a: Animation, reduce: Bool) -> Animation { reduce ? still : a }
}

// MARK: - ground

/// The page ground: a quiet vertical gradient with a faint frost bloom at the top.
public struct ZMGround: View {
    public init() {}
    public var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [ZM.ground1, ZM.ground2], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [(ZMLook.classic ? ZM.milkEdge : ZM.groundGlow).opacity(0.55), .clear], center: .init(x: 0.25, y: 0),
                           startRadius: 0, endRadius: 360)
                .frame(height: 420)
                .blendMode(.plusLighter)
                .opacity(0.35)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - tile surface

public enum ZMTileStyle: Equatable, Sendable {
    /// The default milk-white (night: deep slate) frosted tile.
    case milk
    /// The one focus tile of a screen region.
    case slate
    /// A tinted milk tile: the accent at a whisper.
    case tinted
    /// A topic's pastel tile (round 3).
    case topic(ZMTopic)
    /// No surface (a group that sits on the ground).
    case clear

    var topic: ZMTopic? { if case .topic(let t) = self { t } else { nil } }
}

public struct ZMSurface: View {
    let style: ZMTileStyle
    let radius: CGFloat
    public init(_ style: ZMTileStyle = .milk, radius: CGFloat = ZM.radius) { self.style = style; self.radius = radius }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        switch style {
        case .clear:
            Color.clear
        case .milk, .tinted:
            shape.fill(style == .tinted && !ZMLook.classic ? ZM.ice : ZM.milk)
                .overlay { if style == .tinted && ZMLook.classic { shape.fill(ZM.glacierSoft) } }
                .overlay {
                    shape.strokeBorder(LinearGradient(colors: [ZM.milkEdge, ZM.milkEdge.opacity(0)],
                                                      startPoint: .top, endPoint: .center), lineWidth: 1)
                }
                .shadow(color: ZM.milkShade, radius: 6, y: 2)
        case .topic(let t):
            shape.fill(t.wash)
                .overlay {   // a soft light from the upper left, so the pastel reads as lit paper, not as a flat sticker
                    shape.fill(LinearGradient(colors: [ZM.milkEdge.opacity(0.42), .clear], startPoint: .topLeading, endPoint: .center))
                }
                .shadow(color: ZM.milkShade, radius: 6, y: 2)
        case .slate:
            shape.fill(LinearGradient(colors: [ZM.slateA, ZM.slateB], startPoint: .bottomLeading, endPoint: .topTrailing))
                .overlay {
                    // the frost bloom of the reference's dark tiles: a soft light from the upper edge
                    shape.fill(RadialGradient(colors: [.white.opacity(0.16), .clear], center: .init(x: 0.8, y: 0),
                                              startRadius: 0, endRadius: 260))
                }
                .overlay { ZMEtch().clipShape(shape) }
                .overlay { shape.strokeBorder(.white.opacity(0.10), lineWidth: 1) }
                .shadow(color: ZM.milkShade, radius: 10, y: 4)
        }
    }
}

/// The contour lines etched into a slate tile (the reference's map lines): a still drawing, barely there, rising from the
/// lower middle to the right edge.
struct ZMEtch: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            guard h > 80 else { return }
            for i in 0..<13 {
                let k = CGFloat(i)
                var p = Path()
                p.move(to: CGPoint(x: w * 0.40 + k * 13, y: h + 4))
                p.addCurve(to: CGPoint(x: w * 0.74 + k * 6, y: h * 0.50 + k * 5),
                           control1: CGPoint(x: w * 0.52 + k * 12, y: h * 0.80 + k * 2), control2: CGPoint(x: w * 0.66 + k * 5, y: h * 0.80))
                p.addCurve(to: CGPoint(x: w + 4, y: h * 0.06 + k * 11),
                           control1: CGPoint(x: w * 0.82 + k * 5, y: h * 0.22 + k * 6), control2: CGPoint(x: w * 0.88, y: h * 0.26 + k * 8))
                ctx.stroke(p, with: .color(ZM.onSlate.opacity(0.09)), lineWidth: 0.8)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A tile: content on a kit surface. Slate tiles switch the kit's inks to their on-slate pair.
public struct ZMTile<Content: View>: View {
    let style: ZMTileStyle
    let padding: CGFloat
    let radius: CGFloat
    let content: Content
    public init(_ style: ZMTileStyle = .milk, padding: CGFloat = 16, radius: CGFloat = ZM.radius,
                @ViewBuilder content: () -> Content) {
        self.style = style; self.padding = padding; self.radius = radius; self.content = content()
    }
    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { ZMSurface(style, radius: radius) }
            .environment(\.zmOnSlate, style == .slate)
            .environment(\.zmTopic, style.topic)
    }
}

/// A tile that is one button: press scale, a light haptic, and an optional zoom source for its page.
public struct ZMTapTile<Content: View>: View {
    let style: ZMTileStyle
    let padding: CGFloat
    let radius: CGFloat
    let label: String?
    let hint: String?
    let action: () -> Void
    let content: Content
    public init(_ style: ZMTileStyle = .milk, padding: CGFloat = 16, radius: CGFloat = ZM.radius,
                label: String? = nil, hint: String? = nil, action: @escaping () -> Void,
                @ViewBuilder content: () -> Content) {
        self.style = style; self.padding = padding; self.radius = radius; self.label = label; self.hint = hint
        self.action = action; self.content = content()
    }
    public var body: some View {
        Button(action: action) {
            ZMTile(style, padding: padding, radius: radius) { content }
                .contentShape(.rect(cornerRadius: radius))
        }
        .buttonStyle(ZMPressStyle())
        .modifier(ZMOptionalA11y(label: label, hint: hint))
    }
}

struct ZMOptionalA11y: ViewModifier {
    let label: String?
    let hint: String?
    func body(content: Content) -> some View {
        if let label {
            content.accessibilityElement(children: .ignore).accessibilityLabel(label)
                .accessibilityHint(hint ?? "").accessibilityAddTraits(.isButton)
        } else {
            content.accessibilityHint(hint ?? "")
        }
    }
}

/// Press feedback of every kit button: a small scale-down, immediate, with a light tick.
public struct ZMPressStyle: ButtonStyle {
    var tick: Bool
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        ZMPressBody(configuration: configuration, tick: tick)
    }
}

private struct ZMPressBody: View {
    let configuration: ButtonStyleConfiguration
    let tick: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(ZMMotion.tap, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in tick && pressed }
    }
}

// MARK: - staggered reveal

private struct ZMRevealModifier: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 14)
            .onAppear {
                guard !shown else { return }
                if reduce { shown = true; return }
                withAnimation(ZMMotion.reveal.delay(Double(min(index, 6)) * 0.04)) { shown = true }
            }
    }
}

public extension View {
    /// First appearance of a board: tiles rise in, 40 ms apart, at most six steps (canon §6).
    func zmReveal(_ index: Int) -> some View { modifier(ZMRevealModifier(index: index)) }
}
