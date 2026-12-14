import SwiftUI

/// **The pill** — the one primary action of a screen: bottle green, a white label, and a white coin carrying the
/// arrow. At most one primary pill is visible at a time; everything else is `.soft` or `.quiet`.
struct MTPill: View {
    enum Kind { case primary, soft, quiet }
    let title: String
    var kind: Kind = .primary
    /// The SF Symbol in the coin (`arrow.right` by default); nil = no coin.
    var symbol: String? = "arrow.right"
    var wide: Bool = true
    var busy: Bool = false
    let action: () -> Void

    @Environment(\.isEnabled) private var enabled
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            HStack(spacing: MT.s3) {
                // at the accessibility sizes a pill beside an icon button may take two lines instead of „Új bejelentke…"
                Text(title).font(MT.display(17, .semibold, relativeTo: .headline))
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8)
                if wide { Spacer(minLength: 0) }
                if busy {
                    ProgressView().tint(kind == .primary ? MT.onLeaf : MT.leafText)
                } else if let symbol {
                    Image(systemName: symbol).font(.system(size: 14, weight: .bold))
                        .foregroundStyle(kind == .primary ? MT.leaf : MT.onLeaf)
                        .frame(width: 34, height: 34)
                        .background(kind == .primary ? AnyShapeStyle(Color.white) : AnyShapeStyle(MT.leaf), in: .circle)
                }
            }
            .foregroundStyle(kind == .primary ? MT.onLeaf : MT.leafText)
            .padding(.leading, MT.s5).padding(.trailing, symbol == nil ? MT.s5 : MT.s2 + 2)
            .frame(minHeight: 54)
            .frame(maxWidth: wide ? .infinity : nil)
            .background { fill }
            .contentShape(.capsule)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(MTPillStyle())
        .disabled(busy)
    }

    @ViewBuilder private var fill: some View {
        switch kind {
        case .primary:
            Capsule().fill(LinearGradient(colors: [MT.leafHi, MT.leaf], startPoint: .top, endPoint: .bottom))
                .shadow(color: MT.leaf.opacity(0.30), radius: 14, y: 8)
        case .soft:
            Capsule().fill(MT.leafSoft)
        case .quiet:
            Capsule().fill(MT.milkStrong).overlay { Capsule().strokeBorder(MT.hairline, lineWidth: 1) }
        }
    }
}

private struct MTPillStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 0.975 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(MTMotion.press, value: configuration.isPressed)
    }
}

/// **The coin** — the small round „add this / done” button of a card (the reference's green plus). `done` flips
/// the plus into a check with the one bouncy spring of the system.
struct MTCoin: View {
    var symbol: String = "plus"
    var done: Bool = false
    var size: CGFloat = 36
    var label: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        Button { done ? MTHaptic.thud() : MTHaptic.done(); action() } label: {
            ZStack {
                Circle().fill(done ? AnyShapeStyle(MT.leafSoft) : AnyShapeStyle(MT.leaf))
                Image(systemName: done ? "checkmark" : symbol)
                    .font(.system(size: size * 0.40, weight: .bold))
                    .foregroundStyle(done ? MT.leafText : MT.onLeaf)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: size, height: size)
            .scaleEffect(done && !reduce ? 1.0 : 1.0)
            // the tap target is never under 44 pt, whatever the drawn size
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.circle)
        }
        .buttonStyle(MTPressStyle(dip: 0.88))
        .animation(MTMotion.pick(MTMotion.pop, reduce: reduce), value: done)
        .accessibilityLabel(label)
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

/// A round milk button with one symbol (calendar, back, more). 44 pt.
struct MTRoundButton: View {
    let symbol: String
    let label: String
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                .foregroundStyle(filled ? MT.onLeaf : MT.ink)
                .frame(width: 44, height: 44)
                .background {
                    if filled { Circle().fill(MT.leaf) }
                    else { Circle().fill(MT.milkStrong).overlay { Circle().strokeBorder(MT.milkEdge, lineWidth: 1) }
                        .shadow(color: MT.shade(0.06), radius: 8, y: 4) }
                }
                .contentShape(.circle)
        }
        .mtPressable()
        .accessibilityLabel(label)
    }
}

/// A small tag: a delta („+12%”), a state („Kész”), a count. Text colour is the tone's AA text colour.
struct MTChip: View {
    let text: String
    var ink: MTInk = .leaf
    var symbol: String? = nil
    var filled: Bool = false
    /// What a symbol-only or number-only chip means („3 hét sorban”); nil = the visible text.
    var a11y: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .bold)) }
            if !text.isEmpty { Text(text).font(MT.text(12, .bold, relativeTo: .caption)).lineLimit(1) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y ?? text)
        .foregroundStyle(filled ? MT.onLeaf : ink.text)
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(filled ? AnyShapeStyle(ink.fill) : AnyShapeStyle(ink.soft), in: .capsule)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A section's head: the title, an optional quiet line, and the „Mind” door on the right.
struct MTSectionHead: View {
    let title: String
    var line: String? = nil
    var more: String? = nil
    var onMore: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MT.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(MT.head).foregroundStyle(MT.ink)
                    .accessibilityAddTraits(.isHeader)
                if let line { Text(line).font(MT.caption).foregroundStyle(MT.ink3) }
            }
            Spacer(minLength: MT.s2)
            if let more, let onMore {
                Button { MTHaptic.tick(); onMore() } label: {
                    HStack(spacing: 3) {
                        Text(more).font(MT.label)
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(MT.leafText)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .mtPressable()
            }
        }
    }
}

/// A stepper in the reference's shape: − value +, in one milk capsule. The number rolls when it changes.
struct MTStepper: View {
    let text: String
    let label: String
    var canDown: Bool = true
    var canUp: Bool = true
    let onDown: () -> Void
    let onUp: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            side("minus", enabled: canDown, name: "\(label) csökkentése", action: onDown)
            Text(text).font(MT.num).foregroundStyle(MT.ink)
                .monospacedDigit()
                .contentTransition(.numericText())
                .frame(minWidth: 56)
                .animation(MTMotion.micro, value: text)
            side("plus", enabled: canUp, name: "\(label) növelése", action: onUp)
        }
        .padding(3)
        .background(MT.milkStrong, in: .capsule)
        .overlay { Capsule().strokeBorder(MT.hairline, lineWidth: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityValue(text)
    }

    private func side(_ symbol: String, enabled: Bool, name: String, action: @escaping () -> Void) -> some View {
        Button { MTHaptic.select(); action() } label: {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? MT.ink : MT.ink3.opacity(0.5))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(MTPressStyle(dip: 0.85))
        .disabled(!enabled)
        .accessibilityLabel(name)
    }
}

/// A segmented choice with a sliding milk thumb (2–4 options).
struct MTSegment<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let on = option.value == selection
                Button {
                    guard !on else { return }
                    MTHaptic.select()
                    withAnimation(MTMotion.pick(MTMotion.component, reduce: reduce)) { selection = option.value }
                } label: {
                    Text(option.title).font(MT.label)
                        .foregroundStyle(on ? MT.onLeaf : MT.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on { Capsule().fill(MT.leaf).matchedGeometryEffect(id: "thumb", in: ns) }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(MT.milkStrong, in: .capsule)
        .overlay { Capsule().strokeBorder(MT.hairline, lineWidth: 1) }
    }
}

/// A list row: an object (or symbol) tile, two lines, and whatever sits on the right. Tappable when `action` is set.
struct MTRow<Trailing: View>: View {
    var object: String? = nil
    var symbol: String? = nil
    var ink: MTInk = .leaf
    let title: String
    var line: String? = nil
    var action: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        let row = HStack(spacing: MT.s3) {
            thumb
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2)
                if let line { Text(line).font(MT.caption).foregroundStyle(MT.ink3).lineLimit(2) }
            }
            Spacer(minLength: MT.s2)
            trailing()
        }
        .frame(minHeight: 56)
        .contentShape(.rect)

        if let action {
            Button { MTHaptic.tick(); action() } label: { row }.mtPressable()
        } else {
            row
        }
    }

    @ViewBuilder private var thumb: some View {
        if let object {
            MTObject(name: object, size: 38, grounded: false)
                .frame(width: 52, height: 52)
                .background(MT.milkStrong, in: .rect(cornerRadius: 16, style: .continuous))
        } else if let symbol {
            Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ink.text)
                .frame(width: 52, height: 52)
                .background(ink.soft, in: .rect(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

extension MTRow where Trailing == MTChevron {
    init(object: String? = nil, symbol: String? = nil, ink: MTInk = .leaf, title: String, line: String? = nil,
         action: (() -> Void)? = nil) {
        self.init(object: object, symbol: symbol, ink: ink, title: title, line: line, action: action) { MTChevron() }
    }
}

struct MTChevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(MT.ink3)
            .accessibilityHidden(true)
    }
}

/// A hairline between rows of one slab.
struct MTRule: View {
    var body: some View { Rectangle().fill(MT.hairline).frame(height: 1).accessibilityHidden(true) }
}

/// **The Atlas mark** — a small globe of two meridians in the mint-to-peach wash: Atlas's face wherever the AI
/// speaks or can be asked. Drawn, not generated: it must stay crisp at 18 pt and at 64 pt.
struct MTAtlasMark: View {
    var size: CGFloat = 28
    var thinking: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var turn = false

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [MT.leafHi, MT.leaf], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(RadialGradient(colors: [MT.peach.opacity(0.95), MT.peach.opacity(0)],
                                         center: .init(x: 0.78, y: 0.80), startRadius: 0, endRadius: size * 0.62))
            // meridian + parallel: a globe said with two lines
            Ellipse().strokeBorder(Color.white.opacity(0.92), lineWidth: max(1.2, size * 0.055))
                .frame(width: size * 0.34, height: size * 0.72)
                .rotationEffect(.degrees(thinking && !reduce && turn ? 28 : 18))
            Capsule().fill(Color.white.opacity(0.92))
                .frame(width: size * 0.72, height: max(1.2, size * 0.055))
                .rotationEffect(.degrees(-12))
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .onAppear {
            guard thinking, !reduce else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { turn = true }
        }
        .accessibilityHidden(true)
    }
}

/// The `ATLAS` wordmark: the mark and the tracked name. Always on every main page (the shared header draws it).
struct MTWordmark: View {
    var compact: Bool = false
    var body: some View {
        HStack(spacing: 7) {
            MTAtlasMark(size: compact ? 20 : 24)
            Text("ATLAS").font(MT.display(compact ? 13 : 15, .bold, relativeTo: .footnote))
                .tracking(compact ? 2.2 : 2.8)
                .foregroundStyle(MT.ink)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}
