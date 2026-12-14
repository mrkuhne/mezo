import SwiftUI

// ATLAS · Fényasztal: the surfaces — the page ground, the instrument panel and its head, the photo tile, chips.
// No blur and no material anywhere: a panel is a fill, a hairline and two corner brackets, so a wall of them scrolls
// for free.

/// The page ground: the deep field, a lighter band at the top where the stage stands, and a faint drafting grid.
public struct FAGround: View {
    @Environment(\.colorScheme) private var scheme
    public init() {}
    public var body: some View {
        ZStack {
            FA.ground
            LinearGradient(colors: [FA.ground2, FA.ground2.opacity(0)], startPoint: .top, endPoint: .init(x: 0.5, y: 0.55))
            // the holographic air: three soft lights the glass boxes show through
            RadialGradient(colors: [FA.aura1, .clear], center: .init(x: 0.5, y: 0.2), startRadius: 0, endRadius: 330)
            RadialGradient(colors: [FA.aura2, .clear], center: .init(x: 1.0, y: 0.58), startRadius: 0, endRadius: 320)
            RadialGradient(colors: [FA.aura3, .clear], center: .init(x: 0.0, y: 0.9), startRadius: 0, endRadius: 320)
            FAGrid().stroke(FA.lineSoft.opacity(scheme == .dark ? 0.55 : 0.8), lineWidth: 0.5)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A 28-point drafting grid.
public struct FAGrid: Shape {
    var step: CGFloat = 28
    public init(step: CGFloat = 28) { self.step = step }
    public func path(in r: CGRect) -> Path {
        var p = Path()
        var x = r.minX
        while x <= r.maxX { p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x, y: r.maxY)); x += step }
        var y = r.minY
        while y <= r.maxY { p.move(to: CGPoint(x: r.minX, y: y)); p.addLine(to: CGPoint(x: r.maxX, y: y)); y += step }
        return p
    }
}

public enum FAPanelStyle: Sendable { case standard, active, quiet }

/// The two bright corner brackets of a panel (top-left, bottom-right).
struct FABrackets: Shape {
    var radius: CGFloat
    var arm: CGFloat = 12
    func path(in r: CGRect) -> Path {
        var p = Path()
        let i: CGFloat = 0.5
        p.move(to: CGPoint(x: r.minX + i, y: r.minY + radius + arm))
        p.addLine(to: CGPoint(x: r.minX + i, y: r.minY + radius))
        p.addArc(center: CGPoint(x: r.minX + radius, y: r.minY + radius), radius: radius - i,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX + radius + arm, y: r.minY + i))
        p.move(to: CGPoint(x: r.maxX - i, y: r.maxY - radius - arm))
        p.addLine(to: CGPoint(x: r.maxX - i, y: r.maxY - radius))
        p.addArc(center: CGPoint(x: r.maxX - radius, y: r.maxY - radius), radius: radius - i,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX - radius - arm, y: r.maxY - i))
        return p
    }
}

/// The hologram's scan lines: a hairline every few points.
struct FAScanLines: Shape {
    var step: CGFloat = 3
    func path(in r: CGRect) -> Path {
        var p = Path()
        var y = r.minY + 1
        while y < r.maxY { p.move(to: CGPoint(x: r.minX, y: y)); p.addLine(to: CGPoint(x: r.maxX, y: y)); y += step }
        return p
    }
}

/// The rim of a glass pane: bright where the light hits, a holographic film drifting round the edge.
public struct FAGlassRim<S: InsettableShape>: View {
    let shape: S
    var lit: Bool
    @Environment(\.colorScheme) private var scheme
    public init(_ shape: S, lit: Bool = false) { self.shape = shape; self.lit = lit }
    public var body: some View {
        ZStack {
            shape.strokeBorder(LinearGradient(colors: [lit ? FA.lightHi : FA.rimHi, lit ? FA.light.opacity(0.55) : FA.rimLo],
                                              startPoint: .top, endPoint: .bottom), lineWidth: lit ? 1.2 : 1)
            shape.strokeBorder(AngularGradient(colors: FA.film, center: .center, angle: .degrees(-40)), lineWidth: 1)
                .opacity(scheme == .dark ? 0.5 : 0.55)
        }
    }
}

/// The frame of every instrument (third round): a very light holographic glass box — a thin pane the field shows
/// through, a sheen where the light enters, faint scan lines, a lit rim with a drifting holographic film, and the two
/// corner brackets. Still no blur and no material, so a wall of them scrolls for free. `active` is lit and glows;
/// Reduce Transparency brings back the solid pane.
public struct FAPanelBackground: View {
    var radius: CGFloat
    var style: FAPanelStyle
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid
    public init(radius: CGFloat = FA.rPanel, style: FAPanelStyle = .standard) {
        self.radius = radius; self.style = style
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let lit = style == .active
        ZStack {
            shape.fill(solid ? FA.panel : FA.glass.opacity(style == .quiet ? 0.75 : 1))
            shape.fill(LinearGradient(stops: [.init(color: FA.sheen, location: 0),
                                              .init(color: FA.sheen.opacity(0), location: 0.4),
                                              .init(color: FA.light.opacity(lit ? 0.10 : 0.035), location: 1)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            // the glint: one thin reflection across the pane, as on real glass
            shape.fill(LinearGradient(stops: [.init(color: .clear, location: 0.16),
                                              .init(color: FA.sheen.opacity(0.9), location: 0.2),
                                              .init(color: .clear, location: 0.25)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            if !solid {
                FAScanLines().stroke(FA.light.opacity(scheme == .dark ? 0.05 : 0.045), lineWidth: 0.5).clipShape(shape)
            }
            FAGlassRim(shape, lit: lit)
            FABrackets(radius: radius)
                .stroke(FA.lineStrong.opacity(style == .quiet ? 0.4 : 0.75), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        }
        .compositingGroup()
        .shadow(color: lit ? FA.glow(0.5) : FA.halo, radius: lit ? 10 : 12, y: scheme == .dark ? 0 : 4)
    }
}

/// A panel's head: a thin glyph, the title, an optional micro note, and the arrow when the panel opens something.
public struct FAPanelHead: View {
    let title: String
    var icon: String?
    var trailing: String?
    var arrow: Bool
    public init(_ title: String, icon: String? = nil, trailing: String? = nil, arrow: Bool = false) {
        self.title = title; self.icon = icon; self.trailing = trailing; self.arrow = arrow
    }
    public var body: some View {
        HStack(spacing: 7) {
            if let icon {
                Image(systemName: icon).font(.system(size: 15, weight: .light)).foregroundStyle(FA.light)
                    .frame(width: 20).accessibilityHidden(true)
            }
            Text(title).font(FAFont.title).foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if let trailing { Text(trailing).faMicro(FA.ink2).lineLimit(1) }
            if arrow {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(FA.light)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The instrument panel.
public struct FAPanel<Content: View>: View {
    var title: String?
    var icon: String?
    var trailing: String?
    var arrow: Bool
    var style: FAPanelStyle
    var padding: CGFloat
    @ViewBuilder var content: Content
    public init(_ title: String? = nil, icon: String? = nil, trailing: String? = nil, arrow: Bool = false,
                style: FAPanelStyle = .standard, padding: CGFloat = 13, @ViewBuilder content: () -> Content) {
        self.title = title; self.icon = icon; self.trailing = trailing; self.arrow = arrow
        self.style = style; self.padding = padding; self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let title { FAPanelHead(title, icon: icon, trailing: trailing, arrow: arrow) }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(padding)
        .background { FAPanelBackground(style: style) }
    }
}

/// Two panels side by side; one under the other at accessibility type sizes.
public struct FAPair<Left: View, Right: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    @ViewBuilder var left: Left
    @ViewBuilder var right: Right
    public init(@ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right) {
        self.left = left(); self.right = right()
    }
    public var body: some View {
        if type.isAccessibilitySize {
            VStack(spacing: FA.gap) { left; right }
        } else {
            HStack(alignment: .top, spacing: FA.gap) {
                left.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                right.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A photo door: the picture of a room with its glyph and name bottom-left and one live value on top.
public struct FATile: View {
    let title: String
    let icon: String
    var value: String?
    var note: String?
    var image: Image?
    var lit: Bool
    var height: CGFloat
    public init(_ title: String, icon: String, value: String? = nil, note: String? = nil, image: Image? = nil,
                lit: Bool = false, height: CGFloat = 104) {
        self.title = title; self.icon = icon; self.value = value; self.note = note; self.image = image
        self.lit = lit; self.height = height
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: FA.rCell, style: .continuous)
        ZStack(alignment: .bottomLeading) {
            Color(hex: 0x06111B)
            if let image {
                image.resizable().scaledToFill().frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .clipped().accessibilityHidden(true)
            } else {
                // no picture: the glyph itself, large and faint, on the deep panel
                Image(systemName: icon).font(.system(size: 54, weight: .ultraLight))
                    .foregroundStyle(Color(hex: 0x3FE0FF).opacity(0.22))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(8)
                    .accessibilityHidden(true)
            }
            LinearGradient(colors: [FA.veil(0), FA.veil(0.55), FA.veil(0.9)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 3) {
                if let value {
                    Text(value).font(FAFont.num(20, .regular, relativeTo: .title3)).foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                }
                if let note {
                    Text(note).font(FAFont.caption).foregroundStyle(.white.opacity(0.72)).lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack(spacing: 5) {
                    Image(systemName: icon).font(.system(size: 12, weight: .regular))
                        .foregroundStyle(Color(hex: 0x3FE0FF)).accessibilityHidden(true)
                    Text(title).font(FAFont.title).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(9)
        }
        .frame(height: height)
        .clipShape(shape)
        .overlay { shape.strokeBorder(lit ? FA.lineStrong : FA.line, lineWidth: 1) }
        .shadow(color: lit ? FA.glow(0.45) : .clear, radius: 8)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, value, note].compactMap { $0 }.joined(separator: ", "))
    }
}

/// A small framed label.
public struct FAChip: View {
    let text: String
    var icon: String?
    var tone: FATone
    var filled: Bool
    public init(_ text: String, icon: String? = nil, tone: FATone = .normal, filled: Bool = false) {
        self.text = text; self.icon = icon; self.tone = tone; self.filled = filled
    }
    public var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)).accessibilityHidden(true) }
            Text(text).font(FAFont.micro).tracking(0.6).textCase(.uppercase).lineLimit(1)
        }
        .foregroundStyle(filled ? FA.onLight : tone.color)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background {
            let shape = RoundedRectangle(cornerRadius: FA.rChip, style: .continuous)
            if filled { shape.fill(tone.color) } else {
                shape.fill(tone.color.opacity(0.10)).overlay { shape.strokeBorder(tone.color.opacity(0.45), lineWidth: 1) }
            }
        }
    }
}

/// A thin line across the wall with a section name: the wall's only divider.
public struct FASectionLabel: View {
    let text: String
    var trailing: String?
    public init(_ text: String, trailing: String? = nil) { self.text = text; self.trailing = trailing }
    public var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(FA.lineStrong).frame(width: 14, height: 1.4)
            Text(text).faMicro(FA.ink2).accessibilityAddTraits(.isHeader)
            Rectangle().fill(FA.line).frame(height: 1)
            if let trailing { Text(trailing).faMicro(FA.ink3) }
        }
        .padding(.top, 6)
    }
}
