import SwiftUI

// ATLAS · Fényasztal: the controls — buttons, the round icon button, the segmented mode row, the stepper.
// Every control is at least 44 × 44 points and answers a press at once.

public enum FAButtonKind: Sendable { case primary, secondary, ghost }

/// The table's button: primary is a lit plate, secondary a framed one, ghost only its word.
public struct FAButtonStyle: ButtonStyle {
    var kind: FAButtonKind
    var tone: FATone
    var wide: Bool
    @Environment(\.isEnabled) private var enabled
    public init(_ kind: FAButtonKind = .primary, tone: FATone = .normal, wide: Bool = false) {
        self.kind = kind; self.tone = tone; self.wide = wide
    }
    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: FA.rCell, style: .continuous)
        configuration.label
            .font(FAFont.button)
            .lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(kind == .primary ? FA.onLight : tone.color)
            .padding(.horizontal, kind == .ghost ? 6 : 16)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
            .background {
                switch kind {
                case .primary:
                    shape.fill(LinearGradient(colors: [tone == .normal ? FA.lightHi : tone.color, tone.color],
                                              startPoint: .top, endPoint: .bottom))
                        .shadow(color: tone == .normal ? FA.glow(0.55) : tone.color.opacity(0.4), radius: 8)
                case .secondary:
                    shape.fill(tone.color.opacity(0.09)).overlay { shape.strokeBorder(tone.color.opacity(0.7), lineWidth: 1) }
                case .ghost:
                    Color.clear
                }
            }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .animation(FAMotion.micro, value: configuration.isPressed)
    }
}

public extension ButtonStyle where Self == FAButtonStyle {
    static var faPrimary: FAButtonStyle { FAButtonStyle(.primary) }
    static var faSecondary: FAButtonStyle { FAButtonStyle(.secondary) }
    static var faGhost: FAButtonStyle { FAButtonStyle(.ghost) }
    static func fa(_ kind: FAButtonKind, tone: FATone = .normal, wide: Bool = false) -> FAButtonStyle {
        FAButtonStyle(kind, tone: tone, wide: wide)
    }
}

/// A round framed icon button (the reference's transport controls); `lit` is the main one.
public struct FAIconButton: View {
    let icon: String
    let label: String
    var lit: Bool
    var size: CGFloat
    let action: () -> Void
    public init(_ icon: String, label: String, lit: Bool = false, size: CGFloat = 44, action: @escaping () -> Void) {
        self.icon = icon; self.label = label; self.lit = lit; self.size = size; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.4, weight: .light))
                .foregroundStyle(lit ? FA.lightHi : FA.light)
                .frame(width: size, height: size)
                .background {
                    Circle().fill(lit ? FA.cellLit : FA.glass)
                    Circle().fill(LinearGradient(colors: [FA.sheen, FA.sheen.opacity(0)], startPoint: .topLeading, endPoint: .center))
                    FAGlassRim(Circle(), lit: lit)
                }
                .shadow(color: lit ? FA.glow(0.5) : .clear, radius: 7)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(FAPressStyle())
        .accessibilityLabel(label)
    }
}

/// The mode row (the reference's ❄ A ✿ ♨): one option lit.
public struct FASegmented<Value: Hashable>: View {
    public struct Option: Identifiable {
        public let value: Value
        public let title: String
        public var icon: String?
        public var id: String { title }
        public init(_ value: Value, _ title: String, icon: String? = nil) {
            self.value = value; self.title = title; self.icon = icon
        }
    }
    let options: [Option]
    @Binding var selection: Value
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ options: [Option], selection: Binding<Value>) {
        self.options = options; self._selection = selection
    }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { o in
                let on = o.value == selection
                Button {
                    FAHaptics.select()
                    withAnimation(reduceMotion ? nil : FAMotion.component) { selection = o.value }
                } label: {
                    HStack(spacing: 5) {
                        if let icon = o.icon { Image(systemName: icon).font(.system(size: 13, weight: .light)) }
                        Text(o.title).font(FAFont.micro).tracking(0.6).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(on ? FA.lightHi : FA.ink2)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(FA.cellLit)
                                .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(FA.lineStrong, lineWidth: 1) }
                                .shadow(color: FA.glow(0.4), radius: 5)
                                .matchedGeometryEffect(id: "seg", in: ns)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(o.title)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.horizontal, 3)
        .background { RoundedRectangle(cornerRadius: FA.rCell, style: .continuous).strokeBorder(FA.line, lineWidth: 1).padding(.vertical, 2) }
    }
}

/// − value + : the two ends are 44-point targets.
public struct FAStepper: View {
    let value: String
    var canDecrease: Bool
    var canIncrease: Bool
    let decreaseLabel: String
    let increaseLabel: String
    let onDecrease: () -> Void
    let onIncrease: () -> Void
    public init(value: String, canDecrease: Bool = true, canIncrease: Bool = true, decreaseLabel: String,
                increaseLabel: String, onDecrease: @escaping () -> Void, onIncrease: @escaping () -> Void) {
        self.value = value; self.canDecrease = canDecrease; self.canIncrease = canIncrease
        self.decreaseLabel = decreaseLabel; self.increaseLabel = increaseLabel
        self.onDecrease = onDecrease; self.onIncrease = onIncrease
    }
    public var body: some View {
        HStack(spacing: 2) {
            FAIconButton("minus", label: decreaseLabel, size: 32) { FAHaptics.tap(); onDecrease() }.disabled(!canDecrease)
                .opacity(canDecrease ? 1 : 0.35)
            Text(value).font(FAFont.num(18, .regular, relativeTo: .body)).monospacedDigit().foregroundStyle(FA.ink)
                .frame(minWidth: 30).contentTransition(.numericText())
            FAIconButton("plus", label: increaseLabel, size: 32) { FAHaptics.tap(); onIncrease() }.disabled(!canIncrease)
                .opacity(canIncrease ? 1 : 0.35)
        }
    }
}
