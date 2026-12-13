import SwiftUI

/// **The pill** — Rosé's button. Primary is struck copper (one per view: the thing to do now), secondary is pearl
/// glass, quiet is text on the ground. 48 pt high by default, never under 44.
public struct RZPillButton: View {
    public enum Style: Sendable { case primary, secondary, quiet }
    let title: String
    var symbol: String?
    var style: Style
    var busy: Bool
    var fill: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    public init(_ title: String, symbol: String? = nil, style: Style = .primary, busy: Bool = false, fill: Bool = true,
                action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.style = style; self.busy = busy; self.fill = fill; self.action = action
    }
    public var body: some View {
        Button { if !busy { action() } } label: {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(ink) } else {
                    if let symbol { Image(systemName: symbol).font(.subheadline.weight(.semibold)).accessibilityHidden(true) }
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 20)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: 48)
            .background { ground }
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(RZPress())
        .accessibilityLabel(title)
    }
    private var ink: Color {
        switch style { case .primary: RZ.onMetal; case .secondary: RZ.ink; case .quiet: RZ.copperText }
    }
    @ViewBuilder private var ground: some View {
        switch style {
        case .primary:
            Capsule().fill(LinearGradient(colors: [Color(hex: 0xB5704A), Color(hex: 0x8F4F2D)], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 1))
                .shadow(color: Color(hex: 0x8A4B2A).opacity(0.30), radius: 10, x: 0, y: 6)
        case .secondary:
            Capsule().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(RZ.glassEdge, lineWidth: 0.8))
                .shadow(color: RZ.glassShadow.opacity(0.7), radius: 8, x: 0, y: 4)
        case .quiet:
            Capsule().fill(.clear)
        }
    }
}

/// A round control: the header's calendar, a row's „open", a stepper's − / +. 44 pt.
public struct RZCircleButton: View {
    let symbol: String
    let label: String
    var size: CGFloat
    var metal: Bool
    let action: () -> Void
    public init(_ symbol: String, label: String, size: CGFloat = 44, metal: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.size = size; self.metal = metal; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(metal ? RZ.onMetal : RZ.ink)
                .frame(width: size, height: size)
                .background {
                    if metal { Circle().fill(RZ.metal).shadow(color: RZ.glassShadow, radius: 8, x: 0, y: 4) }
                    else {
                        Circle().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().strokeBorder(RZ.glassEdge, lineWidth: 0.8))
                            .shadow(color: RZ.glassShadow.opacity(0.6), radius: 6, x: 0, y: 3)
                    }
                }
                .frame(minWidth: 44, minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(RZPress())
        .accessibilityLabel(label)
    }
}

/// A choice chip: pearl when off, copper-rimmed and tinted when on.
public struct RZChip: View {
    let title: String
    var symbol: String?
    let on: Bool
    let action: () -> Void
    public init(_ title: String, symbol: String? = nil, on: Bool, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.on = on; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.caption.weight(.semibold)).accessibilityHidden(true) }
                Text(title).font(.footnote.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(on ? RZ.copperText : RZ.ink2)
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background(on ? RZ.copper.opacity(0.14) : RZ.well, in: Capsule())
            .overlay(Capsule().strokeBorder(on ? RZ.copper.opacity(0.55) : .clear, lineWidth: 1))
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(RZPress(tick: false))
        .sensoryFeedback(.selection, trigger: on)
        .rzAnimation(RZMotion.micro, value: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// **The pearl row** — the reference's capsule row: a medallion, a name with one line under it, a value or a control
/// on the right. The list pattern of Rosé (instead of cards inside cards). Tappable when `action` is given: the
/// chevron coin on the right says so; read-only rows carry no chevron.
public struct RZPillRow<Trailing: View>: View {
    let symbol: String
    var medal: RZMedal.Style
    let title: String
    var detail: String?
    var action: (() -> Void)?
    let trailing: Trailing
    public init(symbol: String, medal: RZMedal.Style = .pearl, title: String, detail: String? = nil,
                action: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol; self.medal = medal; self.title = title; self.detail = detail; self.action = action; self.trailing = trailing()
    }
    public var body: some View {
        if let action {
            Button(action: action) { row(chevron: true) }.buttonStyle(RZPress(scale: 0.985))
        } else { row(chevron: false) }
    }
    private func row(chevron: Bool) -> some View {
        HStack(spacing: 12) {
            RZMedal(symbol, size: 40, style: medal)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2)
                if let detail { Text(detail).font(.footnote).foregroundStyle(RZ.ink2).lineLimit(2) }
            }
            Spacer(minLength: 6)
            trailing
            if chevron {
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                    .frame(width: 30, height: 30).background(RZ.well, in: Circle()).accessibilityHidden(true)
            }
        }
        .padding(.leading, 10).padding(.trailing, 12).padding(.vertical, 9)
        .frame(minHeight: 60)
        .background {
            Capsule().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(RZ.glassEdge, lineWidth: 0.7))
                .shadow(color: RZ.glassShadow.opacity(0.7), radius: 9, x: 0, y: 5)
        }
        .contentShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

public extension RZPillRow where Trailing == EmptyView {
    init(symbol: String, medal: RZMedal.Style = .pearl, title: String, detail: String? = nil, action: (() -> Void)? = nil) {
        self.init(symbol: symbol, medal: medal, title: title, detail: detail, action: action) { EmptyView() }
    }
}

/// A value on the right of a row: the number in the display face, its unit small beside it.
public struct RZValue: View {
    let text: String
    var unit: String?
    var color: Color
    public init(_ text: String, unit: String? = nil, color: Color = RZ.ink) { self.text = text; self.unit = unit; self.color = color }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(text).font(RZType.number(19, relativeTo: .headline)).foregroundStyle(color).contentTransition(.numericText())
            if let unit { Text(unit).font(.caption.weight(.medium)).foregroundStyle(RZ.ink3) }
        }
        .lineLimit(1)
    }
}

/// A small state word on a tinted capsule („Normál", „Figyelj rá", „Új").
public struct RZTag: View {
    let text: String
    var color: Color
    public init(_ text: String, color: Color = RZ.copperText) { self.text = text; self.color = color }
    public var body: some View {
        Text(text).font(.caption2.weight(.bold)).foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(color.opacity(0.13), in: Capsule())
            .lineLimit(1)
    }
}

/// **A section that opens** — progressive disclosure: the head is always visible with its one-line summary; a tap
/// opens the detail under it. The chevron turns, the content fades and grows in.
public struct RZDisclosure<Content: View>: View {
    let title: String
    var summary: String?
    var symbol: String
    @Binding var open: Bool
    @ViewBuilder var content: Content
    public init(_ title: String, summary: String? = nil, symbol: String = "square.stack.3d.up", open: Binding<Bool>,
                @ViewBuilder content: () -> Content) {
        self.title = title; self.summary = summary; self.symbol = symbol; self._open = open; self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(RZMotion.component) { open.toggle() } } label: {
                HStack(spacing: 12) {
                    RZMedal(symbol, size: 36, style: .pearl)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(RZType.rowTitle).foregroundStyle(RZ.ink)
                        if let summary, !open { Text(summary).font(.footnote).foregroundStyle(RZ.ink2).lineLimit(1) }
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .frame(width: 30, height: 30).background(RZ.well, in: Circle()).accessibilityHidden(true)
                }
                .frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(RZPress(scale: 0.99))
            .accessibilityValue(open ? "nyitva" : "csukva")
            if open {
                content.padding(.top, 14).transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .rzPane(padding: 14)
    }
}
