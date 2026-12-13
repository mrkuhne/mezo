import SwiftUI

// MARK: - panels

/// The kit's three surface levels. Level 0 is the open sky (no modifier at all); most content should live there.
public enum CKLevel: Sendable {
    /// A grouped instrument: tinted fill, one hairline.
    case panel
    /// The one thing that matters in this region: the light gradient on its edge and a single soft glow.
    case lit
}

private struct CKPanelModifier: ViewModifier {
    let level: CKLevel
    let radius: CGFloat
    let glow: Color
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(CK.panel)
                    if scheme == .dark {
                        shape.fill(LinearGradient(colors: [Color.white.opacity(0.055), .clear], startPoint: .top, endPoint: .center))
                    }
                }
            }
            .overlay {
                if level == .lit {
                    shape.strokeBorder(CK.light.opacity(scheme == .dark ? 0.9 : 0.75), lineWidth: 1)
                } else {
                    shape.strokeBorder(CK.hairline, lineWidth: 1)
                }
            }
            .shadow(color: shadow, radius: level == .lit ? 18 : 12, y: level == .lit ? 0 : 5)
    }

    private var shadow: Color {
        switch (level, scheme) {
        case (.lit, .dark): glow.opacity(0.26)
        case (.lit, _): glow.opacity(0.22)
        case (.panel, .dark): .clear
        case (.panel, _): Color(ck: 0x2B3470).opacity(0.09)
        }
    }
}

public extension View {
    /// A level-1 or level-2 surface. No blur: panels scroll, and the sky under them is quiet enough.
    func ckPanel(_ level: CKLevel = .panel, radius: CGFloat = CK.panelRadius, glow: Color = CK.cyan) -> some View {
        modifier(CKPanelModifier(level: level, radius: radius, glow: glow))
    }

    /// Chrome over scrolling content (the bar, the compact header, floating buttons): real glass.
    func ckChrome<S: Shape>(in shape: S) -> some View {
        self
            .background { shape.fill(CK.chrome) }
            .glassEffect(.regular, in: shape)
            .overlay { shape.stroke(CK.hairline, lineWidth: 1).allowsHitTesting(false) }
    }
}

// MARK: - buttons

/// The one filled button of a region: the light gradient, night ink.
public struct CKPrimaryButtonStyle: ButtonStyle {
    let compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(CK.onLight)
            .padding(.horizontal, compact ? 16 : 22)
            .frame(minHeight: compact ? 44 : 48)
            .frame(maxWidth: compact ? nil : .infinity)
            .background { Capsule().fill(CK.lightFill) }
            .shadow(color: CK.cyan.opacity(configuration.isPressed ? 0.12 : 0.30), radius: 14, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CK.micro, value: configuration.isPressed)
            .contentShape(.capsule)
    }
}

/// A quiet action next to the primary one: a hairline capsule.
public struct CKSecondaryButtonStyle: ButtonStyle {
    let compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(CK.ink)
            .padding(.horizontal, compact ? 14 : 20)
            .frame(minHeight: compact ? 44 : 48)
            .frame(maxWidth: compact ? nil : .infinity)
            .background { Capsule().fill(configuration.isPressed ? CK.panelHi : CK.panel) }
            .overlay { Capsule().strokeBorder(CK.hairline, lineWidth: 1) }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CK.micro, value: configuration.isPressed)
            .contentShape(.capsule)
    }
}

/// A tappable surface (a panel, a row, a lens): it dips a little and answers at once.
public struct CKPressStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(CK.micro, value: configuration.isPressed)
    }
}

/// A round 44 pt control drawn on the sky (calendar, account, back).
public struct CKIconButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    public init(_ symbol: String, label: String, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(CK.ink)
                .frame(width: CK.hit, height: CK.hit)
                .background { Circle().fill(CK.panel) }
                .overlay { Circle().strokeBorder(CK.hairline, lineWidth: 1) }
                .contentShape(.circle)
        }
        .buttonStyle(CKPressStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - small pieces

/// A section's head on the open sky: the label, and optionally where its detail lives.
public struct CKSectionHead: View {
    let title: String
    let detail: String?
    let action: (() -> Void)?
    public init(_ title: String, detail: String? = nil, action: (() -> Void)? = nil) {
        self.title = title; self.detail = detail; self.action = action
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).ckLabel(CK.ink2).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        if let detail { Text(detail).font(.footnote.weight(.medium)) }
                        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(CK.cyan)
                    .frame(minHeight: CK.hit, alignment: .center)
                    .contentShape(.rect)
                }
                .buttonStyle(CKPressStyle())
            } else if let detail {
                Text(detail).font(.footnote).foregroundStyle(CK.ink3)
            }
        }
        .frame(minHeight: 28)
    }
}

/// A word in a capsule: a state, a count, a filter.
public struct CKChip: View {
    let text: String
    let hue: Color
    let filled: Bool
    public init(_ text: String, hue: Color = CK.ink2, filled: Bool = false) {
        self.text = text; self.hue = hue; self.filled = filled
    }
    public var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(filled ? CK.onLight : hue)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background { Capsule().fill(filled ? AnyShapeStyle(hue) : AnyShapeStyle(hue.opacity(0.14))) }
            .lineLimit(1)
    }
}

/// A point of light with its word: how a value stands (jó / figyelj / eltér / tanulom).
public struct CKStatus: View {
    public enum Tone: Sendable { case good, watch, off, learning, plain }
    let text: String
    let tone: Tone
    public init(_ text: String, tone: Tone = .plain) { self.text = text; self.tone = tone }
    public var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(.footnote).foregroundStyle(tone == .plain || tone == .learning ? CK.ink2 : color)
        }
        .accessibilityElement(children: .combine)
    }
    private var color: Color {
        switch tone { case .good: CK.mint; case .watch: CK.amber; case .off: CK.rose; case .learning: CK.ink3; case .plain: CK.ink3 }
    }
}

/// A number with its unit, in the display face: the unit hangs small on the baseline.
public struct CKNumber: View {
    let value: String
    let unit: String?
    let size: CGFloat
    let color: Color
    public init(_ value: String, unit: String? = nil, size: CGFloat = 34, color: Color = CK.ink) {
        self.value = value; self.unit = unit; self.size = size; self.color = color
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value).font(.ckDisplay(size, .light)).monospacedDigit().foregroundStyle(color)
                .contentTransition(.numericText())
            if let unit { Text(unit).font(.ckDisplay(size * 0.42, .regular)).foregroundStyle(CK.ink2) }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

/// The Atlas star: the brand's and the assistant's one mark (a four-point star, concave sides).
public struct CKStar: Shape {
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), r = min(rect.width, rect.height) / 2, k = r * 0.16
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
        p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
        p.closeSubpath()
        return p
    }
}

/// The Atlas mark at a size, in the light gradient.
public struct CKAtlasMark: View {
    let size: CGFloat
    public init(size: CGFloat = 16) { self.size = size }
    public var body: some View {
        CKStar().fill(CK.light).frame(width: size, height: size)
            .shadow(color: CK.cyan.opacity(0.5), radius: size * 0.3)
            .accessibilityHidden(true)
    }
}

// MARK: - states

/// A bone: where content will be. Breathes unless Reduce Motion is on.
public struct CKBone: View {
    let width: CGFloat?
    let height: CGFloat
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(width: CGFloat? = nil, height: CGFloat = 14) { self.width = width; self.height = height }
    public var body: some View {
        Capsule().fill(CK.track)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .opacity(on ? 0.45 : 1)
            .onAppear { if !reduce { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { on = true } } }
            .accessibilityHidden(true)
    }
}

/// Nothing here yet / something went wrong: one sentence, one way forward, on the open sky.
public struct CKNotice: View {
    public enum Kind: Sendable { case empty, problem }
    let kind: Kind
    let title: String
    let text: String?
    let action: String?
    let onAction: (() -> Void)?
    public init(_ kind: Kind = .empty, title: String, text: String? = nil, action: String? = nil, onAction: (() -> Void)? = nil) {
        self.kind = kind; self.title = title; self.text = text; self.action = action; self.onAction = onAction
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().strokeBorder(kind == .problem ? CK.rose.opacity(0.6) : CK.hairline, style: .init(lineWidth: 1, dash: [3, 4]))
                Circle().fill(kind == .problem ? CK.rose : CK.ink3).frame(width: 5, height: 5)
            }
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(CK.ink)
                if let text { Text(text).ckBody() }
                if let action, let onAction {
                    Button(action, action: onAction).buttonStyle(CKSecondaryButtonStyle(compact: true)).padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .ckPanel()
    }
}
