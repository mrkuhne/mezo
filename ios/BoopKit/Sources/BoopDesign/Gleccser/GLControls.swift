import SwiftUI

// Gleccser controls. Everything tappable is a pill, a chip or a round glass button; the filled azure pill is the
// one primary action of a view. Every press answers at once (a small squeeze and a light tick).

/// The press: a small squeeze and a tick; no movement with Reduce Motion.
public struct GLPressStyle: ButtonStyle {
    var tick: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(GLMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: configuration.isPressed) { _, pressed in
                tick && pressed
            }
    }
}

/// The pill button. `primary`: the filled azure pill (one per view); `frost`: a frosted pill with azure text;
/// `quiet`: text only.
public struct GLButton: View {
    public enum Style: Sendable { case primary, frost, quiet }
    let title: String
    var symbol: String?
    var style: Style
    var arrow: Bool
    var wide: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    public init(_ title: String, symbol: String? = nil, style: Style = .primary, arrow: Bool = false, wide: Bool = false,
                action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.style = style; self.arrow = arrow; self.wide = wide
        self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.callout.weight(.semibold)) }
                Text(title).font(GLType.button).lineLimit(1).minimumScaleFactor(0.8)
                if wide && arrow { Spacer(minLength: 4) }
                if arrow {
                    Image(systemName: "arrow.right").font(.footnote.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(style == .primary ? Color.white.opacity(0.22) : GL.azure.opacity(0.12)))
                }
            }
            .foregroundStyle(style == .primary ? GL.onFill : GL.azure)
            .padding(.leading, style == .quiet ? 4 : 20)
            .padding(.trailing, style == .quiet ? 4 : (arrow ? 10 : 20))
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 48)
            .background { ground }
            .contentShape(.capsule)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(GLPressStyle())
    }

    @ViewBuilder private var ground: some View {
        switch style {
        case .primary:
            Capsule().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .leading, endPoint: .trailing))
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                                               startPoint: .top, endPoint: .bottom), lineWidth: 1))
                .shadow(color: GL.fillA.opacity(0.30), radius: 12, x: 0, y: 6)
        case .frost:
            Capsule().fill(GL.frostHigh)
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [GL.rimTop, GL.rimLow], startPoint: .top, endPoint: .bottom),
                                                lineWidth: 1))
        case .quiet:
            Color.clear
        }
    }
}

/// A round button on real system glass — for what floats over the page (calendar, account, back, close).
public struct GLIconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    public init(_ symbol: String, label: String, size: CGFloat = 44, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.size = size; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(GL.ink)
                .frame(width: size, height: size)
                .contentShape(.circle)
                .glassEffect(.regular.interactive(), in: .circle)
                .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A choice chip: filled azure when chosen, frost otherwise.
public struct GLChip: View {
    let title: String
    var symbol: String?
    let selected: Bool
    let action: () -> Void
    public init(_ title: String, symbol: String? = nil, selected: Bool, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.selected = selected; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.footnote.weight(.semibold)) }
                Text(title).font(GLType.caption).lineLimit(1)
            }
            .foregroundStyle(selected ? GL.onFill : GL.ink2)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background {
                if selected {
                    Capsule().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .leading, endPoint: .trailing))
                } else {
                    Capsule().fill(GL.frostHigh)
                        .overlay(Capsule().strokeBorder(GL.hairline, lineWidth: 1))
                }
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(GLPressStyle())
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A small status pill („Rendben”, „Figyelj rá”): a dot and a word in a signal colour, on a tint of it.
public struct GLStatus: View {
    public enum Kind: Sendable { case good, watch, bad, neutral }
    let text: String
    var kind: Kind
    public init(_ text: String, kind: Kind = .neutral) { self.text = text; self.kind = kind }
    public var body: some View {
        let (dot, ink): (Color, Color) = switch kind {
        case .good: (GL.done, GL.doneText)
        case .watch: (GL.amber, GL.amberText)
        case .bad: (GL.worse, GL.worseText)
        case .neutral: (GL.ink3, GL.ink2)
        }
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 7, height: 7).accessibilityHidden(true)
            Text(text).font(GLType.caption).foregroundStyle(ink).lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(dot.opacity(0.14)))
    }
}

/// A two-to-four way switch on frost; the chosen part slides under the finger's choice.
public struct GLSegments<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ options: [(value: Value, title: String)], selection: Binding<Value>) {
        self.options = options; self._selection = selection
    }
    public var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, o in
                let on = o.value == selection
                Button {
                    withAnimation(GLMotion.pick(GLMotion.component, reduce: reduce)) { selection = o.value }
                } label: {
                    Text(o.title).font(GLType.caption).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(on ? GL.onFill : GL.ink2)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if on {
                                Capsule().fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .leading, endPoint: .trailing))
                                    .matchedGeometryEffect(id: "seg", in: ns)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(GL.frostHigh).overlay(Capsule().strokeBorder(GL.hairline, lineWidth: 1)))
        .sensoryFeedback(.selection, trigger: selection)
    }
}
