import SwiftUI

// Round 2 (owner 2026-12-13: "build from the reference's elements"): the reference kit's parts, drawn for Atlas.
// One photograph behind the whole page, glass panels with small caps titles, photo cards with a round play
// button, numbered steps, soft bars, painted illustrations, a big check, underline tabs.

/// The full-bleed photograph behind a whole page (light and dark come from one image set). It drifts a little with
/// the scroll and carries a thin fog wash at the top and bottom so the header and the bar always read.
public struct TSBackdrop: View {
    private let weather: TSWeather
    private let offset: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorScheme) private var scheme

    public init(_ weather: TSWeather, offset: CGFloat = 0) {
        self.weather = weather; self.offset = offset
    }

    public var body: some View {
        let drift = still ? 0 : min(max(offset, 0), 900) * 0.05
        Color.clear
            .overlay {
                Image(weather.backdropAsset, bundle: .module)
                    .resizable()
                    .scaledToFill()
                    .offset(y: -drift)
                    .scaleEffect(1.04)
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: TS.ground.opacity(scheme == .dark ? 0.30 : 0.38), location: 0),
                    .init(color: TS.ground.opacity(0), location: 0.22),
                    .init(color: TS.ground.opacity(0), location: 0.70),
                    .init(color: TS.ground.opacity(scheme == .dark ? 0.35 : 0.30), location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Puts the page's photograph behind a view (sub-pages, sheets, detail pages).
    public func tsBackdrop(_ weather: TSWeather) -> some View {
        background { TSBackdrop(weather) }
    }
}

/// The reference's panel: a glass pane with a small caps title, an optional quiet action on the right.
public struct TSPanel<Content: View>: View {
    private let title: String?
    private let actionTitle: String?
    private let action: (() -> Void)?
    private let padding: CGFloat
    private let content: Content

    public init(_ title: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil,
                padding: CGFloat = TS.pad, @ViewBuilder content: () -> Content) {
        self.title = title; self.actionTitle = actionTitle; self.action = action
        self.padding = padding; self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if title != nil || actionTitle != nil {
                HStack(alignment: .center, spacing: 8) {
                    if let title { Text(title).tsPanelTitle().accessibilityAddTraits(.isHeader) }
                    Spacer(minLength: 8)
                    if let actionTitle, let action {
                        Button(action: action) {
                            HStack(spacing: 3) {
                                Text(actionTitle).font(TSType.small.weight(.semibold))
                            }
                            .foregroundStyle(TS.sageText)
                            .frame(minHeight: TS.touch)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TSPressStyle())
                    }
                }
                .frame(minHeight: 22)
                .padding(.bottom, actionTitle == nil ? 0 : -10)
                .padding(.top, actionTitle == nil ? 0 : -10)
            }
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rCard, style: .continuous), .pane)
    }
}

/// The reference's photo card: a picture that fills the card, a white title over a soft shade, and a round
/// frosted button in the corner (play for a session, an arrow for anything that opens).
public struct TSPhotoCard: View {
    private let image: Image?
    private let eyebrow: String?
    private let title: String
    private let subtitle: String?
    private let symbol: String?
    private let height: CGFloat
    private let fallback: TSWeather
    private let action: () -> Void

    public init(image: Image?, eyebrow: String? = nil, title: String, subtitle: String? = nil,
                symbol: String? = nil, height: CGFloat = 196, fallback: TSWeather = .ma,
                action: @escaping () -> Void) {
        self.image = image; self.eyebrow = eyebrow; self.title = title; self.subtitle = subtitle
        self.symbol = symbol; self.height = height; self.fallback = fallback; self.action = action
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .overlay {
                        (image ?? Image(fallback.backdropAsset, bundle: .module))
                            .resizable().scaledToFill()
                    }
                    .clipped()
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.08), .black.opacity(0.50)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow {
                        Text(eyebrow).font(TSType.panel).tracking(0.9).textCase(.uppercase)
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background { Capsule().fill(.ultraThinMaterial) }
                            .environment(\.colorScheme, .dark)
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title).font(.title3.weight(.semibold)).foregroundStyle(.white)
                                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                            if let subtitle {
                                Text(subtitle).font(TSType.small).foregroundStyle(.white.opacity(0.88))
                                    .lineLimit(2)
                            }
                        }
                        Spacer(minLength: 0)
                        if let symbol {
                            Image(systemName: symbol).font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background { Circle().fill(.ultraThinMaterial) }
                                .overlay { Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1) }
                                .environment(\.colorScheme, .dark)
                        }
                    }
                }
                .padding(TS.pad)
            }
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.45), lineWidth: 1) }
            .shadow(color: Color(red: 0.18, green: 0.24, blue: 0.27).opacity(0.12), radius: 16, y: 8)
            .contentShape(shape)
        }
        .buttonStyle(TSPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([eyebrow, title, subtitle].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
    }
}

/// One step of `TSSteps`.
public struct TSStep: Identifiable, Sendable, Equatable {
    public enum State: Sendable, Equatable { case done, current, todo, missed }
    public let id: String
    public let label: String
    public let note: String?
    public let state: State
    public init(id: String, label: String, note: String? = nil, state: State) {
        self.id = id; self.label = label; self.note = note; self.state = state
    }
}

/// The reference's numbered steps joined by a line: done steps carry a check, the current one a sage ring.
public struct TSSteps: View {
    private let steps: [TSStep]
    private let onTap: ((TSStep) -> Void)?
    public init(_ steps: [TSStep], onTap: ((TSStep) -> Void)? = nil) {
        self.steps = steps; self.onTap = onTap
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, s in
                VStack(spacing: 6) {
                    ZStack {
                        HStack(spacing: 0) {
                            Rectangle().fill(i == 0 ? .clear : line(steps[i - 1].state)).frame(height: 2)
                            Rectangle().fill(i == steps.count - 1 ? .clear : line(s.state)).frame(height: 2)
                        }
                        Button { onTap?(s) } label: { dot(s, number: i + 1) }
                            .buttonStyle(TSPressStyle())
                            .disabled(onTap == nil)
                    }
                    Text(s.label).font(TSType.small.weight(s.state == .current ? .semibold : .regular))
                        .foregroundStyle(s.state == .current ? TS.ink : TS.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    if let note = s.note {
                        Text(note).font(.caption2).foregroundStyle(s.state == .missed ? TS.blushText : TS.ink3)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(i + 1). \(s.label)")
                .accessibilityValue([spoken(s.state), s.note].compactMap { $0 }.joined(separator: ", "))
                .accessibilityAddTraits(onTap == nil ? [] : .isButton)
                .accessibilityAction { onTap?(s) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func line(_ state: TSStep.State) -> Color { state == .done ? TS.sage.opacity(0.7) : TS.ink3.opacity(0.22) }

    private func spoken(_ state: TSStep.State) -> String {
        switch state { case .done: "kész"; case .current: "most"; case .todo: "később"; case .missed: "kimaradt" }
    }

    @ViewBuilder private func dot(_ s: TSStep, number: Int) -> some View {
        let size: CGFloat = 40
        switch s.state {
        case .done:
            Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(TS.onSage)
                .frame(width: size, height: size).background { Circle().fill(TS.sage) }
        case .current:
            Text("\(number)").font(.callout.weight(.semibold)).foregroundStyle(TS.sageText)
                .frame(width: size, height: size)
                .tsGlass(in: Circle(), .inner)
                .overlay { Circle().strokeBorder(TS.sage, lineWidth: 2) }
                .shadow(color: TS.sage.opacity(0.35), radius: 8)
        case .todo:
            Text("\(number)").font(.callout).foregroundStyle(TS.ink3)
                .frame(width: size, height: size).tsGlass(in: Circle(), .inner)
        case .missed:
            Text("\(number)").font(.callout).foregroundStyle(TS.blushText)
                .frame(width: size, height: size).tsGlass(in: Circle(), .inner)
                .overlay { Circle().strokeBorder(TS.blush, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])) }
        }
    }
}

/// The reference's round icon button: sage with a white symbol (primary), glass (quiet) or slate (pressed look).
public struct TSRoundButton: View {
    public enum Kind: Sendable { case primary, glass, slate }
    private let symbol: String
    private let label: String
    private let kind: Kind
    private let size: CGFloat
    private let action: () -> Void
    public init(_ symbol: String, label: String, kind: Kind = .primary, size: CGFloat = 48, action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.kind = kind; self.size = size; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(kind == .glass ? TS.ink : TS.onSage)
                .frame(width: size, height: size)
                .background {
                    switch kind {
                    case .primary: Circle().fill(TS.sage).shadow(color: TS.sage.opacity(0.35), radius: 10, y: 5)
                    case .slate: Circle().fill(TS.slate)
                    case .glass: Color.clear.tsGlass(in: Circle(), .clear)
                    }
                }
                .frame(minWidth: TS.touch, minHeight: TS.touch)
                .contentShape(Circle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel(label)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// One of the soft painted illustrations (sun, leaf, moon, cairn, reeds), in a rounded frame.
public struct TSIllustration: View {
    public enum Name: String, Sendable, CaseIterable { case sun, leaf, moon, cairn, reeds, path, trail, pebbles, notebook }
    private let name: Name
    private let radius: CGFloat
    public init(_ name: Name, radius: CGFloat = 16) { self.name = name; self.radius = radius }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Color.clear
            .overlay { Image("ts-il-\(name.rawValue)", bundle: .module).resizable().scaledToFill() }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.6), lineWidth: 1) }
            .accessibilityHidden(true)
    }
}

/// A door (round 3, owner 2026-12-13: "not so much info at first, just that it takes you somewhere"): a light glass
/// card with a painted picture, a small caps eyebrow, a title, one line, and a chevron; the whole card opens the
/// detail page. An optional single quiet action sits under the line (for a quick action the card had before).
public struct TSDoor: View {
    private let picture: TSIllustration.Name
    private let eyebrow: String?
    private let title: String
    private let line: String?
    private let badge: String?
    private let actionTitle: String?
    private let onAction: (() -> Void)?
    private let secondTitle: String?
    private let onSecond: (() -> Void)?
    private let actionSymbol: String?
    private let secondSymbol: String?
    private let trailing: AnyView?
    private let mark: String?
    private let markTint: Color
    private let spoken: String?
    private let below: AnyView?
    private let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ picture: TSIllustration.Name, eyebrow: String? = nil, title: String, line: String? = nil,
                badge: String? = nil, actionTitle: String? = nil, onAction: (() -> Void)? = nil,
                secondTitle: String? = nil, onSecond: (() -> Void)? = nil,
                actionSymbol: String? = nil, secondSymbol: String? = nil,
                trailing: AnyView? = nil, mark: String? = nil, markTint: Color = TS.sageText,
                spoken: String? = nil, below: AnyView? = nil, onOpen: @escaping () -> Void) {
        self.below = below
        self.actionSymbol = actionSymbol; self.secondSymbol = secondSymbol
        self.trailing = trailing; self.mark = mark; self.markTint = markTint; self.spoken = spoken
        self.picture = picture; self.eyebrow = eyebrow; self.title = title; self.line = line; self.badge = badge
        self.actionTitle = actionTitle; self.onAction = onAction
        self.secondTitle = secondTitle; self.onSecond = onSecond; self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: TS.stack) {
          HStack(alignment: .center, spacing: 10) {
            Button(action: onOpen) {
                HStack(alignment: .center, spacing: 14) {
                    if !typeSize.isAccessibilitySize {
                        TSIllustration(picture, radius: 14).frame(width: TS.picture, height: TS.picture)
                            .tsMark(mark, tint: markTint, size: 20)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if let eyebrow { Text(eyebrow).tsPanelTitle() }
                            if let badge { TSBadge(badge) }
                        }
                        Text(title).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        if let line {
                            Text(line).font(TSType.small).foregroundStyle(TS.ink2)
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        if let below { below.padding(.top, 6) }
                    }
                    Spacer(minLength: 4)
                    if let trailing { trailing }
                }
                .frame(minHeight: TS.picture)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken ?? [eyebrow, title, line, badge].compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.isButton)
            // round 6 (R4): the door's own actions are round icons at the trailing end of its one row
            if let actionSymbol, let actionTitle, let onAction {
                TSRoundButton(actionSymbol, label: actionTitle, kind: .primary, size: 44, action: onAction)
            }
            if let secondSymbol, let secondTitle, let onSecond {
                TSRoundButton(secondSymbol, label: secondTitle, kind: .glass, size: 44, action: onSecond)
            }
          }
            if actionSymbol == nil, let actionTitle, let onAction {
                HStack(spacing: 10) {
                    TSButton(actionTitle, kind: .secondary, action: onAction)
                    if let secondTitle, let onSecond { TSButton(secondTitle, kind: .ghost, wide: false, action: onSecond) }
                }
            }
        }
        .padding(TS.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rCard, style: .continuous), .clear)
    }
}

/// The reference modal's big check: a sage ring around a check on soft sage.
public struct TSSuccessMark: View {
    private let size: CGFloat
    private let symbol: String
    public init(size: CGFloat = 60, symbol: String = "checkmark") { self.size = size; self.symbol = symbol }
    public var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.38, weight: .semibold)).foregroundStyle(TS.sageText)
            .frame(width: size, height: size)
            .background { Circle().fill(TS.sageSoft) }
            .overlay { Circle().strokeBorder(TS.sage.opacity(0.55), lineWidth: 1.5) }
            .accessibilityHidden(true)
    }
}

/// The reference's text tabs with a sage underline under the chosen one.
public struct TSSegment<Value: Hashable>: View {
    private let items: [(Value, String)]
    private let selected: Value
    private let onSelect: (Value) -> Void
    @Namespace private var ns
    public init(_ items: [(Value, String)], selected: Value, onSelect: @escaping (Value) -> Void) {
        self.items = items; self.selected = selected; self.onSelect = onSelect
    }
    public var body: some View {
        HStack(spacing: 18) {
            ForEach(items, id: \.0) { value, title in
                let on = value == selected
                Button { onSelect(value) } label: {
                    VStack(spacing: 6) {
                        Text(title).font(TSType.label.weight(on ? .semibold : .regular))
                            .foregroundStyle(on ? TS.ink : TS.ink2)
                        ZStack {
                            Capsule().fill(.clear).frame(height: 2)
                            if on { Capsule().fill(TS.sage).frame(height: 2).matchedGeometryEffect(id: "line", in: ns) }
                        }
                    }
                    .frame(minHeight: TS.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle(tick: false))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(TSMotion.component, value: selected)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// The reference's progress card bars: soft rounded columns on glass; the chosen (or last) one is solid.
public struct TSSoftBars: View {
    private let values: [Double]
    private let highlight: Int?
    private let tint: Color
    private let height: CGFloat
    public init(_ values: [Double], highlight: Int? = nil, tint: Color = TS.sage, height: CGFloat = 64) {
        self.values = values; self.highlight = highlight; self.tint = tint; self.height = height
    }
    public var body: some View {
        let top = max(values.max() ?? 1, 0.0001)
        let hi = highlight ?? (values.count - 1)
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                Capsule()
                    .fill(i == hi ? tint : tint.opacity(0.32))
                    .frame(maxWidth: 10)
                    .frame(height: max(height * CGFloat(v / top), 6))
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }
}
