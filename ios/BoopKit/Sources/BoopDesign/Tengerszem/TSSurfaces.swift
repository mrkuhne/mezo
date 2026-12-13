import SwiftUI

// Surfaces and controls. Round 2 (owner 2026-12-13: "glassier, more translucent, softer"): everything that holds
// content is frosted glass over the page's full-bleed photograph, as in the reference.
//  · pane   — a section panel: frosted, a translucent white (light) / slate (dark) veil, a light rim
//  · inner  — glass inside glass: fields, rows, inactive chips (no second blur, a whiter wash)
//  · chrome — the header capsule, the bottom bar, sheets: a stronger frost so type over any photo stays readable
//  · clear  — a thin frost for small floating controls

public enum TSGlassLevel: Sendable { case pane, inner, chrome, clear }

extension View {
    /// Frosted glass in a shape, with the reference's light rim.
    public func tsGlass<S: InsettableShape>(in shape: S, _ level: TSGlassLevel = .pane) -> some View {
        modifier(TSGlassModifier(shape: shape, level: level))
    }

    /// Frosted mist glass (round 1 name): `strong` is the chrome level, otherwise the clear level.
    public func tsMist<S: InsettableShape>(in shape: S, strong: Bool = false) -> some View {
        modifier(TSGlassModifier(shape: shape, level: strong ? .chrome : .clear))
    }

    /// The card surface (round 1 name). Round 2: a glass pane.
    public func tsShore(radius: CGFloat = TS.rCard) -> some View {
        modifier(TSGlassModifier(shape: RoundedRectangle(cornerRadius: radius, style: .continuous), level: .pane))
    }

    /// The reference's panel title: small, semibold, tracked caps.
    public func tsPanelTitle(_ color: Color = TS.ink2) -> some View {
        font(TSType.panel).tracking(0.9).textCase(.uppercase).foregroundStyle(color)
    }
}

private struct TSGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let level: TSGlassLevel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid
    func body(content: Content) -> some View {
        let dark = scheme == .dark
        content
            .background {
                if solid {
                    shape.fill(level == .inner ? TS.well : TS.ground)
                } else {
                    switch level {
                    case .pane:
                        shape.fill(.ultraThinMaterial)
                        // round 3 (owner: "talán kicsit áttetszőbb"): a thinner veil, more of the photograph shows through
                        shape.fill(dark ? Color(red: 0.10, green: 0.15, blue: 0.18).opacity(0.30) : Color.white.opacity(0.24))
                    case .inner:
                        shape.fill(dark ? Color.white.opacity(0.07) : Color.white.opacity(0.38))
                    case .chrome:
                        shape.fill(.regularMaterial)
                        shape.fill(dark ? Color(red: 0.10, green: 0.15, blue: 0.18).opacity(0.30) : Color.white.opacity(0.30))
                    case .clear:
                        shape.fill(.ultraThinMaterial)
                        shape.fill(dark ? Color.black.opacity(0.10) : Color.white.opacity(0.16))
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: dark
                                   ? [.white.opacity(level == .inner ? 0.10 : 0.20), .white.opacity(0.04)]
                                   : [.white.opacity(level == .inner ? 0.70 : 0.85), .white.opacity(0.22)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: level == .inner ? 0.75 : 1)
            }
            .shadow(color: level == .pane && !dark ? Color(red: 0.18, green: 0.24, blue: 0.27).opacity(0.08) : .clear,
                    radius: 18, y: 8)
    }
}

/// A glass card for facts (round 2: a pane).
public struct TSCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content
    public init(padding: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.content = content()
    }
    public var body: some View {
        content.padding(padding).frame(maxWidth: .infinity, alignment: .leading).tsShore()
    }
}

/// A frosted pane (round 2: the same pane as the card).
public struct TSMistPane<Content: View>: View {
    private let padding: CGFloat
    private let radius: CGFloat
    private let content: Content
    public init(padding: CGFloat = 18, radius: CGFloat = TS.rCard, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.radius = radius; self.content = content()
    }
    public var body: some View {
        content.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .tsGlass(in: RoundedRectangle(cornerRadius: radius, style: .continuous), .pane)
    }
}

/// Press feedback for everything tappable: a small sink and a light tick.
public struct TSPressStyle: ButtonStyle {
    private let tick: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !still ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(TSMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: configuration.isPressed) { _, now in tick && now }
    }
}

/// The buttons of the look.
public struct TSButton: View {
    public enum Kind: Sendable { case primary, secondary, ghost, blush }
    private let title: String
    private let kind: Kind
    private let icon: String?
    private let busy: Bool
    private let wide: Bool
    private let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    public init(_ title: String, kind: Kind = .primary, icon: String? = nil, busy: Bool = false, wide: Bool = true,
                action: @escaping () -> Void) {
        self.title = title; self.kind = kind; self.icon = icon; self.busy = busy; self.wide = wide; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(fg) }
                else if let icon { Image(systemName: icon).font(.body.weight(.medium)) }
                Text(title).font(TSType.button).lineLimit(2).multilineTextAlignment(.center)
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 20)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 48)
            .background { if kind == .secondary { shape.fill(.clear).tsGlass(in: shape, .inner) } else { shape.fill(bg) } }
            .opacity(enabled ? 1 : 0.45)
            .contentShape(shape)
        }
        .buttonStyle(TSPressStyle())
        .disabled(busy)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }
    private var fg: Color {
        switch kind {
        case .primary: TS.onSage
        case .secondary, .ghost: TS.sageText
        case .blush: TS.ink
        }
    }
    private var bg: Color {
        switch kind {
        case .primary: TS.sage
        case .secondary, .ghost: .clear
        case .blush: TS.blush
        }
    }
}

/// A 44-pt round control: a pebble with a line icon.
public struct TSIconButton: View {
    private let symbol: String
    private let label: String
    private let onPlate: Bool
    private let action: () -> Void
    public init(_ symbol: String, label: String, onPlate: Bool = true, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.onPlate = onPlate; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.regular))
                .foregroundStyle(TS.ink)
                .frame(width: TS.touch, height: TS.touch)
                .modifier(PebbleGround(onPlate: onPlate))
                .contentShape(Circle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(label)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private struct PebbleGround: ViewModifier {
        let onPlate: Bool
        func body(content: Content) -> some View {
            if onPlate { content.tsGlass(in: Circle(), .clear) }
            else { content.tsGlass(in: Circle(), .inner) }
        }
    }
}

/// A choice chip.
public struct TSChip: View {
    private let title: String
    private let on: Bool
    private let icon: String?
    private let action: () -> Void
    public init(_ title: String, on: Bool, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title; self.on = on; self.icon = icon; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.footnote.weight(.medium)) }
                Text(title).font(TSType.labelStrong).lineLimit(1)
            }
            .foregroundStyle(on ? TS.onSage : TS.ink2)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background { if on { Capsule().fill(TS.sage) } else { Color.clear.tsGlass(in: Capsule(), .inner) } }
            .frame(minHeight: TS.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
        .animation(TSMotion.micro, value: on)
    }
}

/// A section on the open ground: a serif name, an optional quiet action on the right.
public struct TSSectionHead: View {
    private let title: String
    private let note: String?
    private let actionTitle: String?
    private let action: (() -> Void)?
    public init(_ title: String, note: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title; self.note = note; self.actionTitle = actionTitle; self.action = action
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(TSType.section).foregroundStyle(TS.ink)
                    .accessibilityAddTraits(.isHeader)
                if let note { Text(note).font(TSType.small).foregroundStyle(TS.ink3) }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(actionTitle).font(TSType.labelStrong)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(TS.sageText)
                    .frame(minHeight: TS.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle())
            }
        }
    }
}

/// One fact: a tracked label, the value, its unit, and what it is measured against.
public struct TSStat: View {
    private let label: String
    private let value: String
    private let unit: String?
    private let note: String?
    private let tint: Color
    public init(_ label: String, value: String, unit: String? = nil, note: String? = nil, tint: Color = TS.ink) {
        self.label = label; self.value = value; self.unit = unit; self.note = note; self.tint = tint
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).tsEyebrow()
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(TSType.number).foregroundStyle(tint).contentTransition(.numericText())
                if let unit { Text(unit).font(TSType.small).foregroundStyle(TS.ink3) }
            }
            if let note { Text(note).font(TSType.small).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Atlas speaking: the mark, a serif sentence, and (when there is a reason to show) a quiet "Miért?" link.
/// Interpretation is always serif; the evidence it rests on stays sans — the split is the look's value layer.
public struct TSAtlasNote: View {
    private let text: String
    private let large: Bool
    private let whyTitle: String?
    private let onWhy: (() -> Void)?
    public init(_ text: String, large: Bool = false, whyTitle: String? = nil, onWhy: (() -> Void)? = nil) {
        self.text = text; self.large = large; self.whyTitle = whyTitle; self.onWhy = onWhy
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 10) {
            TSAtlasMark(size: large ? 24 : 20).padding(.top, large ? 4 : 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(text).font(large ? TSType.voiceL : TSType.voice).foregroundStyle(TS.ink)
                    .lineSpacing(large ? 3 : 2).fixedSize(horizontal: false, vertical: true)
                if let whyTitle, let onWhy {
                    Button(action: onWhy) {
                        HStack(spacing: 4) {
                            Text(whyTitle).font(TSType.labelStrong)
                            Image(systemName: "arrow.up.right").font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(TS.sageText).frame(minHeight: TS.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TSPressStyle())
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A row that opens something: icon in a pebble, two lines, a value or chevron on the right. 44 pt at least.
public struct TSRow<Trailing: View>: View {
    private let icon: String?
    private let tint: Color
    private let title: String
    private let sub: String?
    private let trailing: Trailing
    private let action: (() -> Void)?
    public init(icon: String? = nil, tint: Color = TS.sageText, title: String, sub: String? = nil,
                action: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon; self.tint = tint; self.title = title; self.sub = sub; self.action = action
        self.trailing = trailing()
    }
    public var body: some View {
        if let action {
            Button(action: action) { row.contentShape(Rectangle()) }.buttonStyle(TSPressStyle())
        } else { row }
    }
    private var row: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon).font(.body.weight(.regular)).foregroundStyle(tint)
                    .frame(width: 38, height: 38)
                    .background { TSPebble(seed: title.count).fill(tint.opacity(0.14)) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(TSType.bodyStrong).foregroundStyle(TS.ink).multilineTextAlignment(.leading)
                if let sub { Text(sub).font(TSType.small).foregroundStyle(TS.ink2).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 8)
            trailing
            if action != nil {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
            }
        }
        .frame(minHeight: 52)
    }
}

extension TSRow where Trailing == EmptyView {
    public init(icon: String? = nil, tint: Color = TS.sageText, title: String, sub: String? = nil, action: (() -> Void)? = nil) {
        self.init(icon: icon, tint: tint, title: title, sub: sub, action: action) { EmptyView() }
    }
}

/// A small status pill: "Kész", "Ma", "3 nap".
public struct TSBadge: View {
    private let text: String
    private let tint: Color
    private let filled: Bool
    public init(_ text: String, tint: Color = TS.sageText, filled: Bool = false) {
        self.text = text; self.tint = tint; self.filled = filled
    }
    public var body: some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(filled ? TS.onSage : tint)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background { Capsule().fill(filled ? TS.sage : tint.opacity(0.14)) }
    }
}

extension View {
    /// Staggered entrance: content rises 10 pt out of the fog, one sibling after the other. Still under Reduce Motion.
    public func tsRise(_ index: Int, shown: Bool) -> some View { modifier(TSRise(index: index, shown: shown)) }
}

private struct TSRise: ViewModifier {
    let index: Int
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || still ? 0 : 10)
            .animation(TSMotion.fog.delay(still ? 0 : Double(index) * TSMotion.stagger), value: shown)
    }
}
