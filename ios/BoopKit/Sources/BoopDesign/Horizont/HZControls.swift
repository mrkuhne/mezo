import SwiftUI

// Horizont controls. Every control is ≥ 44 pt to the finger, answers the press at once (sink + dim + light tick),
// and reads its role to VoiceOver.

/// The one press feel: sinks 3 %, dims a touch, ticks. Reduce Motion: only dims.
public struct HZPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tick: Bool
    public init(tick: Bool = true) { self.tick = tick }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(HZMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now && tick }
    }
}

/// The primary action: an arc-gradient capsule with white type and an optional trailing arrow.
public struct HZPrimaryButton: View {
    let title: String
    let arrow: Bool
    let action: () -> Void
    public init(_ title: String, arrow: Bool = true, action: @escaping () -> Void) {
        self.title = title; self.arrow = arrow; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title).font(HZFont.body.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading)
                if arrow { Image(systemName: "arrow.right").font(.body.weight(.bold)) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(minHeight: 52)
            .frame(maxWidth: .infinity)
            .background(HZ.arc, in: Capsule())
            .shadow(color: HZ.rose.opacity(0.35), radius: 12, y: 6)
            .contentShape(Capsule())
        }
        .buttonStyle(HZPressStyle())
    }
}

/// A quiet action: a hairline capsule in the panel's ink.
public struct HZGhostButton: View {
    let title: String
    let action: () -> Void
    public init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    public var body: some View {
        Button(action: action) {
            Text(title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                .lineLimit(2).multilineTextAlignment(.center)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(Capsule().fill(HZ.well))
                .overlay(Capsule().strokeBorder(HZ.hairline, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(HZPressStyle())
    }
}

/// A round 44 pt button with a glyph (calendar, account, back).
public struct HZIconButton<Glyph: View>: View {
    let label: String
    let filled: Bool
    let action: () -> Void
    let glyph: Glyph
    public init(_ label: String, filled: Bool = false, action: @escaping () -> Void, @ViewBuilder glyph: () -> Glyph) {
        self.label = label; self.filled = filled; self.action = action; self.glyph = glyph()
    }
    public var body: some View {
        Button(action: action) {
            glyph.foregroundStyle(filled ? Color.white : HZ.ink)
                .frame(width: 44, height: 44)
                .background {
                    if filled { Circle().fill(HZ.arc(.topLeading, .bottomTrailing)) }
                    else { Circle().fill(HZ.panel).overlay(Circle().strokeBorder(HZ.hairline, lineWidth: 1)) }
                }
                .shadow(color: HZ.shadow, radius: 8, y: 3)
                .contentShape(Circle())
        }
        .buttonStyle(HZPressStyle())
        .accessibilityLabel(label)
    }
}

/// The prompt pill ("WHAT'S YOUR PRIORITY TODAY?" →): a glass capsule over a painting that opens Atlas.
public struct HZPromptPill: View {
    let text: String
    let action: () -> Void
    public init(_ text: String, action: @escaping () -> Void) { self.text = text; self.action = action }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                HZSpark().frame(width: 16, height: 16).foregroundStyle(HZ.amber)
                Text(text.uppercased(with: Locale(identifier: "hu_HU")))
                    .font(HZFont.labelL).tracking(1.2).foregroundStyle(.white.opacity(0.92)).lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 6)
                Image(systemName: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(HZ.arc(.topLeading, .bottomTrailing)))
            }
            .padding(.leading, 16).padding(.trailing, 6)
            .frame(minHeight: 48)
            .background(Capsule().fill(HZ.nightDeep.opacity(0.55)))
            .background(.ultraThinMaterial.opacity(0.5), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(HZPressStyle())
        .accessibilityLabel(text)
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }
}

/// The big round play/start button in the arc ("FOCUS SESSION ▶").
public struct HZPlayButton: View {
    let label: String
    let symbol: String
    let size: CGFloat
    let action: () -> Void
    public init(_ label: String, symbol: String = "play.fill", size: CGFloat = 60, action: @escaping () -> Void) {
        self.label = label; self.symbol = symbol; self.size = size; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.34, weight: .bold)).foregroundStyle(.white)
                .offset(x: symbol == "play.fill" ? 2 : 0)
                .frame(width: size, height: size)
                .background(Circle().fill(HZ.arc(.topLeading, .bottomTrailing)))
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .shadow(color: HZ.rose.opacity(0.55), radius: 14, y: 4)
                .contentShape(Circle())
        }
        .buttonStyle(HZPressStyle())
        .accessibilityLabel(label)
    }
}

/// A row of filter chips ("ALL · SUCCESS · DISCIPLINE"): the chosen one in the arc, sliding between choices.
public struct HZChips<ID: Hashable>: View {
    let items: [(id: ID, title: String)]
    @Binding var selection: ID
    /// A long set scrolls sideways; a short switch (two or three options) sits at its own width.
    let scrolls: Bool
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ items: [(id: ID, title: String)], selection: Binding<ID>, scrolls: Bool = true) {
        self.items = items; self._selection = selection; self.scrolls = scrolls
    }

    public var body: some View {
        if scrolls {
            ScrollView(.horizontal, showsIndicators: false) { row }.scrollClipDisabled()
        } else {
            row
        }
    }

    private var row: some View {
            HStack(spacing: 6) {
                ForEach(items, id: \.id) { item in
                    let on = item.id == selection
                    Button {
                        withAnimation(HZMotion.or(HZMotion.component, reduce: reduceMotion)) { selection = item.id }
                    } label: {
                        Text(item.title.uppercased(with: Locale(identifier: "hu_HU")))
                            .font(HZFont.label).tracking(1.2)
                            .foregroundStyle(on ? Color.white : HZ.ink2)
                            .padding(.horizontal, 14).frame(minHeight: 36)
                            .background {
                                if on { Capsule().fill(HZ.arc).matchedGeometryEffect(id: "chip", in: ns) }
                                else { Capsule().fill(HZ.well) }
                            }
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(HZPressStyle(tick: false))
                    .sensoryFeedback(.selection, trigger: on)
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                }
            }
    }
}

/// A tick circle that fills with the arc and draws its check when done — the schedule's checkbox. The haptic
/// answers the change, not the press.
public struct HZCheck: View {
    let done: Bool
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(done: Bool, size: CGFloat = 24) { self.done = done; self.size = size }
    public var body: some View {
        ZStack {
            Circle().strokeBorder(done ? Color.clear : HZ.ink3.opacity(0.6), lineWidth: 1.5)
            Circle().fill(HZ.arc(.topLeading, .bottomTrailing)).scaleEffect(done ? 1 : 0.2).opacity(done ? 1 : 0)
            HZCheckPath().trim(from: 0, to: done ? 1 : 0)
                .stroke(.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .padding(size * 0.28)
        }
        .frame(width: size, height: size)
        .animation(HZMotion.or(.spring(response: 0.28, dampingFraction: 0.62), reduce: reduceMotion), value: done)
        .sensoryFeedback(.success, trigger: done) { old, new in !old && new }
        .accessibilityHidden(true)
    }
}

struct HZCheckPath: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.38, y: r.maxY - r.height * 0.08))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.1))
        return p
    }
}

/// A schedule row: time · title (+ line) · tick or chevron ("06:30 Morning Routine ✓").
public struct HZScheduleRow: View {
    let time: String?
    let title: String
    let line: String?
    let state: State
    let tint: Color

    public enum State: Equatable, Sendable { case done, open, now, missed, link }

    public init(time: String?, title: String, line: String? = nil, state: State, tint: Color = HZ.violet) {
        self.time = time; self.title = title; self.line = line; self.state = state; self.tint = tint
    }

    public var body: some View {
        HStack(spacing: HZSpace.m) {
            Text(time ?? "—").font(HZFont.numberS).foregroundStyle(state == .now ? tint : HZ.ink3)
                .frame(minWidth: 46, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(state == .done ? HZ.ink2 : HZ.ink)
                    .strikethrough(false).lineLimit(2)
                if let line { Text(line).font(.caption).foregroundStyle(HZ.ink3).lineLimit(2) }
            }
            Spacer(minLength: 6)
            switch state {
            case .done: HZCheck(done: true)
            case .open: HZCheck(done: false)
            case .now:
                Circle().fill(tint).frame(width: 10, height: 10).shadow(color: tint.opacity(0.8), radius: 5)
                    .frame(width: 24, height: 24)
            case .missed:
                Circle().strokeBorder(HZ.coral.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    .frame(width: 24, height: 24)
            case .link:
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(HZ.ink3)
            }
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Self.stateText(state))
    }

    static func stateText(_ s: State) -> String {
        switch s { case .done: "kész"; case .open: "hátravan"; case .now: "most"; case .missed: "kimaradt"; case .link: "" }
    }
}

/// A tappable row that opens a deeper page: leading glyph tile · title + line · value · chevron.
public struct HZLinkRow<Lead: View>: View {
    let title: String
    let line: String?
    let value: String?
    let action: () -> Void
    let lead: Lead
    public init(_ title: String, line: String? = nil, value: String? = nil, action: @escaping () -> Void,
                @ViewBuilder lead: () -> Lead) {
        self.title = title; self.line = line; self.value = value; self.action = action; self.lead = lead()
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: HZSpace.m) {
                lead.frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(HZ.well))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink).lineLimit(2)
                    if let line { Text(line).font(.caption).foregroundStyle(HZ.ink3).lineLimit(2) }
                }
                Spacer(minLength: 6)
                if let value { Text(value).font(HZFont.numberS).foregroundStyle(HZ.ink2) }
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(HZ.ink3)
            }
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(HZPressStyle())
    }
}

public extension HZLinkRow where Lead == EmptyView {
    init(_ title: String, line: String? = nil, value: String? = nil, action: @escaping () -> Void) {
        self.init(title, line: line, value: value, action: action) { EmptyView() }
    }
}

/// An expandable section: a caps head with a turning chevron, the content unfolding under it (progressive disclosure).
public struct HZDisclosure<Content: View>: View {
    let title: String
    let summary: String?
    @Binding var open: Bool
    let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ title: String, summary: String? = nil, open: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title; self.summary = summary; self._open = open; self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(HZMotion.or(HZMotion.component, reduce: reduceMotion)) { open.toggle() }
            } label: {
                HStack {
                    HZLabel(title)
                    if let summary, !open { Text(summary).font(.caption).foregroundStyle(HZ.ink3).lineLimit(1) }
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(HZ.ink3)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(HZPressStyle(tick: false))
            .accessibilityValue(open ? "kinyitva" : "becsukva")
            if open {
                content.transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipped()
    }
}
