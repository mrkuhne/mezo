import SwiftUI

/// **The thermal ground.** Mint is the cool end (recovery, calm), peach the warm end (load, energy); `warmth` 0…1 moves
/// the border between them, so the page's light says something the numbers also say. Three gradients, no blur: free to
/// scroll over.
public struct HMGround: View {
    let warmth: Double
    public init(warmth: Double = 0.5) { self.warmth = min(1, max(0, warmth)) }

    public var body: some View {
        let mid = 0.74 - 0.48 * warmth
        ZStack {
            LinearGradient(stops: [.init(color: HM.groundCool, location: 0), .init(color: HM.groundMid, location: mid),
                                   .init(color: HM.groundWarm, location: 1)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [HM.emerald.opacity(0.16), .clear], center: .init(x: 0.05, y: 0.02),
                           startRadius: 0, endRadius: 360)
            RadialGradient(colors: [HM.coral.opacity(0.10 + 0.16 * warmth), .clear], center: .init(x: 1.0, y: 0.92),
                           startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.9), value: warmth)
        .accessibilityHidden(true)
    }
}

/// The milk-glass ground on its own — what the shipped kit's cards wear under this look (`VKGlass`), so every page
/// that keeps its shipped implementation sits on the same surface.
public struct HMPanelGround: View {
    var radius: CGFloat
    public init(radius: CGFloat = HM.rPanel) { self.radius = radius }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(HM.panel)
            .overlay(shape.fill(LinearGradient(colors: [HM.panelSheen, .clear], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
            .compositingGroup()
            .shadow(color: HM.shadow(1), radius: 22, y: 10)
            .accessibilityHidden(true)
    }
}

/// The one surface: milk glass.
private struct HMPanelModifier: ViewModifier {
    var padding: CGFloat
    var radius: CGFloat
    var lift: Double
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .background(shape.fill(LinearGradient(colors: [HM.panelSheen, .clear], startPoint: .top, endPoint: .bottom)))
            .background(shape.fill(HM.panel))
            .overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
            .compositingGroup()
            .shadow(color: HM.shadow(lift), radius: 22, y: 10)
            .contentShape(shape)
    }
}

extension View {
    /// A milk-glass panel. Panels never nest; inside one use `hmTile`.
    public func hmPanel(padding: CGFloat = 18, radius: CGFloat = HM.rPanel, lift: Double = 1) -> some View {
        modifier(HMPanelModifier(padding: padding, radius: radius, lift: lift))
    }

    /// A quiet tile inside a panel (or straight on the ground): a tint, no edge, no shadow.
    public func hmTile(padding: CGFloat = 14, radius: CGFloat = HM.rTile, tone: HMTone = .plain) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self.padding(padding)
            .background(shape.fill(tone.soft))
            .overlay(shape.strokeBorder(tone == .plain ? HM.panelEdge : .clear, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// The blurred milk of the floating chrome (dock, condensed head): the only live blur in the look.
    public func hmChrome<S: InsettableShape>(in shape: S) -> some View {
        self.background(.ultraThinMaterial, in: shape)
            .background(shape.fill(HM.chrome))
            .overlay(shape.strokeBorder(HM.panelEdge, lineWidth: 1))
            .compositingGroup()
            .shadow(color: HM.shadow(1.3), radius: 20, y: 10)
    }
}

/// One piece of a verdict line.
public struct HMWord: Sendable, Equatable {
    public var text: String
    public var tone: HMTone
    public init(_ text: String, _ tone: HMTone = .plain) { self.text = text; self.tone = tone }
}

/// **The verdict line**: the page's one sentence, straight on the ground, the meaning word in its tone.
public struct HMVerdict: View {
    let words: [HMWord]
    let font: Font
    public init(_ words: [HMWord], font: Font = .hmVerdict) { self.words = words; self.font = font }

    public var body: some View {
        Text(line)
            .font(font)
            .lineSpacing(-2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .contentTransition(.opacity)
    }

    private var line: AttributedString {
        var out = AttributedString()
        for w in words {
            var piece = AttributedString(w.text)
            // Quiet type (the reference): one meaning word may carry emerald; every other word is ink.
            piece.foregroundColor = (w.tone == .good || w.tone == .quiet) ? w.tone.text : HM.ink
            out += piece
        }
        return out
    }
}

/// A section's name on the ground, with an optional door on the right.
public struct HMSectionHead: View {
    let title: String
    var note: String?
    var door: String?
    var action: (() -> Void)?
    public init(_ title: String, note: String? = nil, door: String? = nil, action: (() -> Void)? = nil) {
        self.title = title; self.note = note; self.door = door; self.action = action
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.hmTitle).foregroundStyle(HM.ink).accessibilityAddTraits(.isHeader)
            if let note { Text(note).font(.hmLabel).foregroundStyle(HM.ink3) }
            Spacer(minLength: 8)
            if let door, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(door).font(.hmLabel)
                        Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(HM.emeraldText)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(HMPress())
            }
        }
        .padding(.horizontal, HM.margin)
    }
}

/// The press: a small give under the finger, a light tick. Every tappable surface of the look uses it.
public struct HMPress: ButtonStyle {
    var tick: Bool
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.972 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(HMMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: configuration.isPressed) { old, new in
                tick && !old && new
            }
    }
}

/// The filled pill: the page's one primary action (emerald), or the warm one (coral).
public struct HMPillButton: View {
    public enum Kind: Sendable { case go, warm, quiet }
    let title: String
    var symbol: String?
    var kind: Kind
    var wide: Bool
    let action: () -> Void
    public init(_ title: String, symbol: String? = nil, kind: Kind = .go, wide: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.kind = kind; self.wide = wide; self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title).font(.hmHeadline).lineLimit(1).minimumScaleFactor(0.8)
                if let symbol {
                    Image(systemName: symbol).font(.footnote.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(kind == .quiet ? HM.track : Color.white.opacity(0.22)))
                }
            }
            .foregroundStyle(kind == .quiet ? HM.ink : HM.onFill)
            .padding(.leading, 20).padding(.trailing, symbol == nil ? 20 : 10)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 50)
            .background(Capsule().fill(fill))
            .shadow(color: glow, radius: 12, y: 6)
            .contentShape(Capsule())
        }
        .buttonStyle(HMPress())
    }

    private var fill: Color {
        switch kind { case .go: HM.emeraldFill; case .warm: HM.coralFill; case .quiet: HM.tile }
    }
    private var glow: Color {
        switch kind { case .go: HM.emerald.opacity(0.32); case .warm: HM.coral.opacity(0.32); case .quiet: .clear }
    }
}

/// A 44-pt round milk button (calendar, settings, back).
public struct HMRoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    public init(_ symbol: String, label: String, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.callout.weight(.semibold)).foregroundStyle(HM.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(HM.panel))
                .overlay(Circle().strokeBorder(HM.panelEdge, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(HMPress())
        .accessibilityLabel(label)
    }
}

/// A filter or state chip.
public struct HMChip: View {
    let text: String
    var symbol: String?
    var selected: Bool
    var tone: HMTone
    public init(_ text: String, symbol: String? = nil, selected: Bool = false, tone: HMTone = .good) {
        self.text = text; self.symbol = symbol; self.selected = selected; self.tone = tone
    }
    public var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.bold)) }
            Text(text).font(.hmCaption).lineLimit(1)
        }
        .foregroundStyle(selected ? HM.onFill : tone.text)
        .padding(.horizontal, 11).frame(minHeight: 28)
        .background(Capsule().fill(selected ? AnyShapeStyle(tone == .warm ? HM.coralFill : HM.emeraldFill) : AnyShapeStyle(tone.soft)))
    }
}

/// An icon in its soft wash: the look's icon holder (SF Symbols, rounded, one weight).
public struct HMIcon: View {
    let symbol: String
    var tone: HMTone
    var size: CGFloat
    public init(_ symbol: String, tone: HMTone = .good, size: CGFloat = 40) {
        self.symbol = symbol; self.tone = tone; self.size = size
    }
    public var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
            .foregroundStyle(tone == .plain ? HM.ink2 : tone.text)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.34, style: .continuous).fill(tone.soft))
            .accessibilityHidden(true)
    }
}

/// A row of a panel: icon, two lines, a value or a chevron. The whole row is the target.
public struct HMRow<Trailing: View>: View {
    let symbol: String
    var tone: HMTone
    let title: String
    var line: String?
    @ViewBuilder var trailing: Trailing
    public init(_ symbol: String, tone: HMTone = .good, title: String, line: String? = nil,
                @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol; self.tone = tone; self.title = title; self.line = line; self.trailing = trailing()
    }
    public var body: some View {
        HStack(spacing: 12) {
            HMIcon(symbol, tone: tone)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
                if let line { Text(line).font(.footnote).foregroundStyle(HM.ink3).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
    }
}

/// A hairline between rows of one panel.
public struct HMDivider: View {
    var inset: CGFloat
    public init(inset: CGFloat = 52) { self.inset = inset }
    public var body: some View { Rectangle().fill(HM.hairline).frame(height: 1).padding(.leading, inset) }
}

/// Staggered arrival: each block of a page rises a little and fades in, in order. Once per appearance; a fade only
/// under Reduce Motion.
private struct HMAppear: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduce ? 0 : 16)
            .onAppear {
                guard !shown else { return }
                withAnimation(HMMotion.navigation.delay(Double(min(index, 8)) * HMMotion.stagger)) { shown = true }
            }
    }
}

extension View {
    public func hmAppear(_ index: Int) -> some View { modifier(HMAppear(index: index)) }
}
