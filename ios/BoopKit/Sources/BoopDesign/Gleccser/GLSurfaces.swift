import SwiftUI

// Gleccser surfaces. Three depths: the atmosphere (the page's air — the Glance layer is drawn straight on it),
// frost (the Explore layer's panes, no backdrop blur so a long page scrolls freely), and real system glass
// only for what floats above the content (buttons, the folded header, the tab bar).

/// The page's air: three stops of sky, one cold bloom of the page's tint behind the porcelain object, a pale
/// light from the left, and a few faint strata lines — the glacier's layers. Static: drawn once, never animated.
public struct GLAtmosphere: View {
    let tint: GLTint
    @Environment(\.colorScheme) private var scheme
    public init(tint: GLTint = .ma) { self.tint = tint }
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                LinearGradient(stops: [.init(color: GL.skyTop, location: 0), .init(color: GL.skyMid, location: 0.34),
                                       .init(color: GL.skyLow, location: 0.78)],
                               startPoint: .top, endPoint: .bottom)
                // the tint's bloom, top right — where the object sits
                RadialGradient(colors: [tint.soft.opacity(scheme == .dark ? 0.50 : 0.62), tint.soft.opacity(0)],
                               center: .init(x: 0.92, y: 0.10), startRadius: 0, endRadius: w * 0.95)
                // daylight (light) / light through the ice (dark), top left
                RadialGradient(colors: [(scheme == .dark ? GL.cyan.opacity(0.13) : Color.white.opacity(0.85)), .clear],
                               center: .init(x: 0.05, y: 0.02), startRadius: 0, endRadius: w * 0.80)
                GLStrata().stroke(scheme == .dark ? Color.white.opacity(0.045) : Color.white.opacity(0.55), lineWidth: 1)
                    .frame(height: 420).frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Four long layer lines sweeping across the top of the page.
struct GLStrata: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for i in 0..<4 {
            let y = r.minY + r.height * (0.22 + 0.19 * CGFloat(i))
            let lift = r.height * (0.10 - 0.015 * CGFloat(i))
            p.move(to: CGPoint(x: r.minX - 20, y: y + lift))
            p.addCurve(to: CGPoint(x: r.maxX + 20, y: y - lift),
                       control1: CGPoint(x: r.width * 0.30, y: y - lift * 1.2),
                       control2: CGPoint(x: r.width * 0.66, y: y + lift * 1.5))
        }
        return p
    }
}

/// Frost: the Explore layer's surface. A translucent fill, a bright rim that fades downward, a cold soft shadow.
public struct GLFrost: View {
    public enum Level: Sendable { case low, regular, high }
    var radius: CGFloat
    var level: Level
    var shadow: Bool
    public init(radius: CGFloat = GL.rPane, level: Level = .regular, shadow: Bool = true) {
        self.radius = radius; self.level = level; self.shadow = shadow
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let fill: Color = switch level { case .low: GL.frostLow; case .regular: GL.frost; case .high: GL.frostHigh }
        shape.fill(fill)
            .overlay(shape.strokeBorder(LinearGradient(colors: [GL.rimTop, GL.rimLow], startPoint: .top, endPoint: .bottom),
                                        lineWidth: 1))
            .shadow(color: shadow ? GL.shadow : .clear, radius: 18, x: 0, y: 9)
            .accessibilityHidden(true)
    }
}

/// A frosted pane: the container of one Explore-layer block.
public struct GLPane<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    var level: GLFrost.Level
    @ViewBuilder var content: Content
    public init(padding: CGFloat = 18, radius: CGFloat = GL.rPane, level: GLFrost.Level = .regular,
                @ViewBuilder content: () -> Content) {
        self.padding = padding; self.radius = radius; self.level = level; self.content = content()
    }
    public var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background { GLFrost(radius: radius, level: level) }
    }
}

public extension View {
    /// Puts the view on frost without the pane's padding and width rules.
    func glFrost(radius: CGFloat = GL.rPane, level: GLFrost.Level = .regular, shadow: Bool = true) -> some View {
        background { GLFrost(radius: radius, level: level, shadow: shadow) }
    }
}

/// The small rounded tile an icon sits in (a row's lead, a quick action).
public struct GLBead: View {
    let symbol: String
    var tint: Color
    var size: CGFloat
    var filled: Bool
    public init(_ symbol: String, tint: Color = GL.azure, size: CGFloat = 40, filled: Bool = false) {
        self.symbol = symbol; self.tint = tint; self.size = size; self.filled = filled
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .medium))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(filled ? GL.onFill : tint)
            .frame(width: size, height: size)
            .background {
                if filled {
                    shape.fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    shape.fill(GL.frostHigh)
                        .overlay(shape.strokeBorder(LinearGradient(colors: [GL.rimTop, GL.rimLow], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                }
            }
            .accessibilityHidden(true)
    }
}

/// A bare section head on the atmosphere: a small label, an optional title, an optional link on the right.
public struct GLSection: View {
    let label: String
    var title: String?
    var link: String?
    var action: (() -> Void)?
    public init(_ label: String, title: String? = nil, link: String? = nil, action: (() -> Void)? = nil) {
        self.label = label; self.title = title; self.link = link; self.action = action
    }
    public var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).glLabel()
                if let title { Text(title).font(GLType.title).foregroundStyle(GL.ink) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let link, let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(link).font(GLType.caption)
                        Image(systemName: "arrow.right").font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(GL.azure)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(GLPressStyle())
            }
        }
        .padding(.horizontal, 4)
    }
}

/// One line of a list on frost or on the atmosphere: bead · title + note · value · arrow.
public struct GLRow<Trailing: View>: View {
    let symbol: String
    let title: String
    var note: String?
    var tint: Color
    var arrow: Bool
    @ViewBuilder var trailing: Trailing
    public init(_ symbol: String, title: String, note: String? = nil, tint: Color = GL.azure, arrow: Bool = false,
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.symbol = symbol; self.title = title; self.note = note; self.tint = tint; self.arrow = arrow
        self.trailing = trailing()
    }
    public var body: some View {
        HStack(spacing: 12) {
            GLBead(symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(GLType.strong).foregroundStyle(GL.ink)
                if let note { Text(note).font(GLType.caption).foregroundStyle(GL.ink3).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            trailing
            if arrow {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(GL.ink3)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 52)
        .contentShape(.rect)
    }
}

/// A hairline between two rows.
public struct GLDivider: View {
    var inset: CGFloat
    public init(inset: CGFloat = 52) { self.inset = inset }
    public var body: some View {
        Rectangle().fill(GL.hairline).frame(height: 1).padding(.leading, inset).accessibilityHidden(true)
    }
}
