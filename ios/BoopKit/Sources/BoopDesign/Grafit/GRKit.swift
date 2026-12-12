import SwiftUI

// Atlas — Graphite & Living Forms: the shared parts of the four main pages (mezo-r36n9.419). Sections sit open on
// the canvas and are divided by hairlines; a card is used only where a group of data needs one; choices live on soft
// tinted tiles. Nothing here animates while the page scrolls.

// MARK: - Lines and heads

/// A hairline across the section.
public struct GRRule: View {
    public init() {}
    public var body: some View {
        Rectangle().fill(GR.rule).frame(height: 1).accessibilityHidden(true)
    }
}

/// „A T L A S" — the brand line over a page title, optionally with the page's name after a rule („ATLAS | EDZÉS").
public struct GRBrandLine: View {
    private let section: String?
    public init(section: String? = nil) { self.section = section }
    public var body: some View {
        HStack(spacing: 12) {
            Text("ATLAS").font(.grEyebrow).tracking(5).foregroundStyle(GR.ink)
            if let section {
                Rectangle().fill(GR.rule).frame(width: 1, height: 18)
                Text(section.uppercased()).font(.grEyebrow).tracking(2.4).foregroundStyle(GR.forest)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(section.map { "Atlas, \($0)" } ?? "Atlas")
        .accessibilityAddTraits(.isHeader)
    }
}

/// A section's head: a bold title, optionally a hairline running to the edge and a detail at the right.
public struct GRSectionHead<Trailing: View>: View {
    private let title: String
    private let rule: Bool
    private let size: CGFloat
    private let trailing: Trailing
    public init(_ title: String, rule: Bool = false, size: CGFloat = 23, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.rule = rule; self.size = size; self.trailing = trailing()
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // the title keeps its words whole at the largest sizes: it wins the width over the hairline, and a
            // word wider than the page shrinks instead of breaking
            Text(title).font(.grTitle(size)).foregroundStyle(GR.ink)
                .lineLimit(3).minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            if rule {
                Rectangle().fill(GR.rule).frame(height: 1).frame(maxWidth: .infinity)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 7 }
                    .accessibilityHidden(true)
            } else { Spacer(minLength: 8) }
            trailing
        }
    }
}

extension GRSectionHead where Trailing == EmptyView {
    public init(_ title: String, rule: Bool = false, size: CGFloat = 23) {
        self.init(title, rule: rule, size: size) { EmptyView() }
    }
}

extension GRSectionHead where Trailing == Text {
    /// A head with a quiet detail at the right („7/12. hét").
    public init(_ title: String, detail: String, rule: Bool = false, size: CGFloat = 23) {
        self.init(title, rule: rule, size: size) {
            Text(detail).font(.subheadline).foregroundStyle(GR.ink2)
        }
    }
}

// MARK: - Buttons

public enum GRButtonKind: Sendable { case action, go, outline, quiet }
public enum GRButtonSize: Sendable { case small, regular, large }

/// The label of a capsule button. Use inside `Button { } label: { }` with `.buttonStyle(GRPress())`.
public struct GRCapsuleLabel: View {
    private let text: String
    private let kind: GRButtonKind
    private let size: GRButtonSize
    private let icon: String?
    private let arrow: String?
    private let wide: Bool
    private let tone: Color
    /// `arrow`: a trailing SF Symbol („arrow.right", „chevron.right", „checkmark"); `icon`: a leading one.
    public init(_ text: String, kind: GRButtonKind = .action, size: GRButtonSize = .regular, icon: String? = nil,
                arrow: String? = nil, wide: Bool = false, tone: Color = GR.forest) {
        self.text = text; self.kind = kind; self.size = size; self.icon = icon; self.arrow = arrow
        self.wide = wide; self.tone = tone
    }
    private var ink: Color {
        switch kind { case .action: GR.onAction; case .go: GR.onGo; case .outline, .quiet: tone }
    }
    private var font: Font {
        switch size {
        case .small: ATType.display(14, .demi, relativeTo: .footnote)
        case .regular: ATType.display(16, .demi, relativeTo: .subheadline)
        case .large: ATType.display(18.5, .bold, relativeTo: .body)
        }
    }
    private var pad: (h: CGFloat, v: CGFloat) {
        switch size { case .small: (15, 7); case .regular: (22, 11); case .large: (26, 14) }
    }
    public var body: some View {
        HStack(spacing: size == .small ? 6 : 10) {
            if let icon { Image(systemName: icon).font(font).imageScale(.small) }
            Text(text).font(font).lineLimit(1).minimumScaleFactor(0.75)
            if let arrow { Image(systemName: arrow).font(font.weight(.semibold)).imageScale(.small) }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, pad.h).padding(.vertical, pad.v)
        .frame(maxWidth: wide ? .infinity : nil)
        .frame(minHeight: size == .small ? 32 : 44)
        .background {
            switch kind {
            case .action: Capsule().fill(GR.action)
            case .go: Capsule().fill(GR.go)
            case .outline: Capsule().fill(GR.porcelain.opacity(0.55)).overlay { Capsule().strokeBorder(tone.opacity(0.85), lineWidth: 1.2) }
            case .quiet: Capsule().fill(GR.porcelain.opacity(0.7)).overlay { Capsule().strokeBorder(GR.rule, lineWidth: 1) }
            }
        }
        // a small pill still answers on 44 pt
        .atTouch(vertical: size == .small ? 6 : 0)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// A pressed button dims and settles a little.
public struct GRPress: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A round chevron button's face (the „open" mark of a tile).
public struct GRRoundChevron: View {
    private let symbol: String
    public init(_ symbol: String = "chevron.right") { self.symbol = symbol }
    public var body: some View {
        Image(systemName: symbol).font(.footnote.weight(.semibold)).foregroundStyle(GR.ink)
            .frame(width: 32, height: 32)
            .background { Circle().fill(GR.porcelain.opacity(0.9)) }
            .overlay { Circle().strokeBorder(GR.rule, lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

/// The dots under a carousel.
public struct GRDots: View {
    private let count: Int
    private let index: Int
    public init(count: Int, index: Int) { self.count = count; self.index = index }
    public var body: some View {
        if count > 1 {
            HStack(spacing: 9) {
                ForEach(0..<count, id: \.self) { i in
                    Circle().fill(i == index ? GR.forest : GR.track).frame(width: 7, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(index + 1). lap, összesen \(count)")
        }
    }
}

// MARK: - Surfaces

/// Fine contour lines, drawn once: the paper's own relief behind a section. Decorative.
public struct GRContours: View {
    private let lines: Int
    private let seed: Double
    private let amplitude: CGFloat
    private let color: Color
    public init(lines: Int = 7, seed: Double = 0, amplitude: CGFloat = 12, color: Color = GR.etch) {
        self.lines = lines; self.seed = seed; self.amplitude = amplitude; self.color = color
    }
    public var body: some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            for i in 0..<lines {
                let t = lines == 1 ? 0.5 : Double(i) / Double(lines - 1)
                let base = size.height * (0.12 + 0.76 * t)
                var p = Path()
                let steps = 48
                for s in 0...steps {
                    let x = Double(s) / Double(steps)
                    let y = base + amplitude * (sin(x * 5.2 + seed + t * 2.1) * 0.62 + sin(x * 11.7 + seed * 1.6 - t * 3.3) * 0.38)
                        + amplitude * 0.9 * CGFloat(sin(x * 2.3 + seed * 0.7)) * CGFloat(t - 0.5)
                    let pt = CGPoint(x: size.width * x, y: y)
                    if s == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                ctx.stroke(p, with: .color(color), lineWidth: 0.8)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The soft outline of a tinted tile: a rounded rectangle whose corners are not all alike.
public struct GRTileShape: InsettableShape {
    var inset: CGFloat = 0
    var lean: Bool
    public init(lean: Bool = false) { self.lean = lean }
    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let radii = lean
            ? RectangleCornerRadii(topLeading: 20, bottomLeading: 30, bottomTrailing: 22, topTrailing: 28)
            : RectangleCornerRadii(topLeading: 28, bottomLeading: 22, bottomTrailing: 30, topTrailing: 20)
        return UnevenRoundedRectangle(cornerRadii: radii, style: .continuous).path(in: r)
    }
    public func inset(by amount: CGFloat) -> GRTileShape { var s = self; s.inset += amount; return s }
}

extension View {
    /// A soft tinted tile for a choice or a small group: the tone's wash, faint contours, no border.
    public func grTile(_ tone: GRTone, lean: Bool = false, contours: Bool = true, seed: Double = 0) -> some View {
        self.background {
            GRTileShape(lean: lean).fill(tone.wash)
                .overlay { if contours { GRContours(lines: 5, seed: seed, amplitude: 9).padding(.top, 34).clipShape(GRTileShape(lean: lean)) } }
        }
        .contentShape(GRTileShape(lean: lean))
    }
    /// A functional card: porcelain with a hairline, for a group of data that needs its own surface.
    public func grCard(radius: CGFloat = 24) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(GR.porcelain)
                .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(GR.rule, lineWidth: 1) }
        }
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
    /// The page's ground under a main page of the Graphite look.
    public func grCanvas() -> some View {
        self.background { GR.canvas.ignoresSafeArea() }
    }
}

/// A row that opens something: leading art or icon, two lines, a chevron. The whole row answers.
public struct GRRowChevron: View {
    public init() {}
    public var body: some View {
        Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(GR.ink2)
            .accessibilityHidden(true)
    }
}

/// A small state mark with its word: a filled check ring for done, an empty ring otherwise — never colour alone.
public struct GRStateMark: View {
    public enum State: Sendable { case done, open, later, missed }
    private let state: State
    private let size: CGFloat
    public init(_ state: State, size: CGFloat = 20) { self.state = state; self.size = size }
    public var body: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(GR.forest)
                Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(GR.onGo)
            case .open:
                Circle().strokeBorder(GR.ink2, lineWidth: 1.3)
            case .later:
                Circle().strokeBorder(GR.ink3.opacity(0.7), lineWidth: 1.1)
            case .missed:
                Circle().strokeBorder(GR.alert, lineWidth: 1.3)
                Image(systemName: "minus").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(GR.alert)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
