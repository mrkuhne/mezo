import SwiftUI

// MARK: - scroll reporting (pages → the shell's bar)

private struct ZMScrollSinkKey: EnvironmentKey {
    static let defaultValue: (@MainActor (CGFloat) -> Void)? = nil
}

public extension EnvironmentValues {
    /// Set by the shell on each tab; every `ZMPage` reports its scroll offset here so the bar can fold.
    var zmScrollSink: (@MainActor (CGFloat) -> Void)? {
        get { self[ZMScrollSinkKey.self] }
        set { self[ZMScrollSinkKey.self] = newValue }
    }
}

// MARK: - the page scaffold

/// Every main page: the shared header on top of a scrolling board, a compact frosted title bar once the header has
/// scrolled away (tap = back to the top), the offset reported to the bar, optional pull-to-refresh.
public struct ZMPage<Header: View, Content: View>: View {
    let compactTitle: String
    let refresh: (@MainActor @Sendable () async -> Void)?
    let header: Header
    let content: Content
    @Environment(\.zmScrollSink) private var sink
    @Environment(\.zmDemoScroll) private var demoScroll
    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset: CGFloat = 0

    public init(compactTitle: String = "", refresh: (@MainActor @Sendable () async -> Void)? = nil,
                @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.compactTitle = compactTitle; self.refresh = refresh; self.header = header(); self.content = content()
    }

    public var body: some View {
        ScrollViewReader { proxy in
            scroll
                .overlay(alignment: .top) {
                    if offset > 150 {
                        ZMCompactBar(title: compactTitle) {
                            withAnimation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce)) { proxy.scrollTo("zm-top", anchor: .top) }
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(ZMMotion.resolve(ZMMotion.navigation, reduce: reduce), value: offset > 150)
        }
        .background { ZMGround() }
    }

    @ViewBuilder private var scroll: some View {
        let base = ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                header.id("zm-top").padding(.bottom, 6)
                content
            }
            .padding(.horizontal, ZM.margin)
            .padding(.bottom, ZM.bottomClearance)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(ZMPageDebug.anchor)
        .scrollPosition($position)
        .onChange(of: demoScroll) { _, y in
            guard let y else { return }
            withAnimation(ZMMotion.resolve(.smooth(duration: 1.3), reduce: reduce)) { position.scrollTo(y: y) }
        }
        .scrollDismissesKeyboard(.interactively)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, new in
            offset = new
            sink?(new)
        }
        if let refresh { base.refreshable { await refresh() } } else { base }
    }
}

/// The header once it has scrolled away: one frosted line with the wordmark and the page.
public struct ZMCompactBar: View {
    let title: String
    let onTap: () -> Void
    public init(title: String, onTap: @escaping () -> Void) { self.title = title; self.onTap = onTap }
    public var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Text("ATLAS").font(.caption.weight(.bold)).tracking(3.5).foregroundStyle(ZM.glacier)
                if !title.isEmpty {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(1)
                }
                Spacer(minLength: 0)
                ZMGlyphView(.chevron, size: 12, weight: 1.8).rotationEffect(.degrees(-90)).foregroundStyle(ZM.ink3)
            }
            .padding(.horizontal, 18)
            .frame(height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(alignment: .bottom) { Rectangle().fill(ZM.hairline).frame(height: 1) }
                .ignoresSafeArea(edges: .top)
        }
        .accessibilityLabel(title.isEmpty ? "Atlas. Vissza az oldal tetejére" : "\(title). Vissza az oldal tetejére")
    }
}

// MARK: - header

/// The one header of all five main pages: one short row — the ATLAS wordmark, „Ma" (back to today) on another day, the
/// calendar and settings coins — and the shared week strip under it. Identical metrics on every page.
public struct ZMHeader<Trailing: View>: View {
    let page: String
    let dateLine: String
    let isToday: Bool
    let offline: Bool
    let week: [ZMWeekDay]
    let onToday: () -> Void
    let onPick: (String) -> Void
    let onWeek: (Int) -> Void
    let trailing: Trailing

    public init(page: String, dateLine: String, isToday: Bool, offline: Bool = false, week: [ZMWeekDay] = [],
                onToday: @escaping () -> Void, onPick: @escaping (String) -> Void = { _ in },
                onWeek: @escaping (Int) -> Void = { _ in }, @ViewBuilder trailing: () -> Trailing) {
        self.page = page; self.dateLine = dateLine; self.isToday = isToday; self.offline = offline; self.week = week
        self.onToday = onToday; self.onPick = onPick; self.onWeek = onWeek; self.trailing = trailing()
    }

    public var body: some View {
        // Owner 2026-12-13: one short row — the app's name, the calendar and settings — and the day picker right under
        // it. No page title and no date line (the selected day lives in the week strip; VoiceOver hears both).
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text("ATLAS").font(.system(.title3, weight: .bold)).tracking(5).foregroundStyle(ZM.glacier)
                    .lineLimit(1).fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // a wordmark, not reading text: the date needs the room
                    .accessibilityLabel("Atlas, \(page). \(dateLine)")
                    .accessibilityAddTraits(.isHeader)
                if offline { ZMChip("nincs net", dot: ZM.watch).accessibilityLabel("Nincs internet") }
                Spacer(minLength: 4)
                if !isToday {
                    Button(action: onToday) {
                        // „Ma" beside the date chip is enough; VoiceOver hears „Vissza ma"
                        Text("Ma").font(.caption.weight(.semibold)).foregroundStyle(ZM.onSlate)
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 12).frame(minHeight: 30)
                            .background(Capsule().fill(ZM.glacier))
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(ZMPressStyle())
                    .accessibilityLabel("Vissza ma")
                    .accessibilityHint("Visszaugrik a mai napra")
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                HStack(spacing: 8) { trailing }
            }
            .animation(ZMMotion.component, value: isToday)
            if !week.isEmpty { ZMWeekStrip(days: week, onPick: onPick, onWeek: onWeek) }
        }
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// A round chrome button of the header (calendar, account, the page's own control): 44 pt, frosted.
public struct ZMCoinButton: View {
    let glyph: ZMGlyph
    let label: String
    let hint: String?
    let action: () -> Void
    public init(_ glyph: ZMGlyph, label: String, hint: String? = nil, action: @escaping () -> Void) {
        self.glyph = glyph; self.label = label; self.hint = hint; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            ZMGlyphView(glyph, size: 20, weight: 1.6).foregroundStyle(ZM.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(ZM.milk))
                .overlay(Circle().strokeBorder(ZM.milkEdge, lineWidth: 1))
                .shadow(color: ZM.milkShade, radius: 4, y: 1)
                .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A round icon action (44 pt) for a text button whose meaning the glyph says: save = check, write = pen, start = play,
/// add = plus, other day = calendar. `prominent` is the filled glacier one, `onSlate` the milk one on a slate tile.
public struct ZMRoundButton: View {
    public enum Kind: Sendable { case prominent, quiet, onSlate }
    let glyph: ZMGlyph
    let label: String
    let hint: String?
    let kind: Kind
    let busy: Bool
    let action: () -> Void
    public init(_ glyph: ZMGlyph, label: String, hint: String? = nil, kind: Kind = .quiet, busy: Bool = false,
                action: @escaping () -> Void) {
        self.glyph = glyph; self.label = label; self.hint = hint; self.kind = kind; self.busy = busy; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Group {
                if busy { ProgressView().controlSize(.small).tint(fg) }
                else { ZMGlyphView(glyph, size: 20, weight: 1.9) }
            }
            .foregroundStyle(fg)
            .frame(width: 44, height: 44)
            .background { bg }
            .contentShape(Circle())
        }
        .buttonStyle(ZMPressStyle())
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private var fg: Color {
        switch kind { case .prominent: ZM.onSlate; case .quiet: ZM.ink; case .onSlate: ZM.slateA }
    }
    @ViewBuilder private var bg: some View {
        switch kind {
        case .prominent: Circle().fill(ZM.glacier)
        case .quiet: Circle().fill(ZM.milk.opacity(0.6)).overlay(Circle().strokeBorder(ZM.frost, lineWidth: 1))
        case .onSlate: Circle().fill(ZM.onSlate)
        }
    }
}

// MARK: - week strip

/// What a day carries on the strip; each page gives its own meaning.
public enum ZMDayMark: Equatable, Sendable {
    case none
    case ring(Double)      // a 0…1 score ring (Ma, Étel)
    case tick              // something was recorded (Napló, Test)
    case dot               // planned / happened, quiet (Edzés)
    case done              // done (Edzés: gym session done)
    case missed            // planned and missed
}

public struct ZMWeekDay: Identifiable, Equatable, Sendable {
    public var id: String { date }
    public let date: String
    public let letter: String
    public let number: String
    public let isToday: Bool
    public let isSelected: Bool
    public let isLocked: Bool
    public let mark: ZMDayMark
    public let accessibility: String
    public init(date: String, letter: String, number: String, isToday: Bool, isSelected: Bool, isLocked: Bool = false,
                mark: ZMDayMark = .none, accessibility: String) {
        self.date = date; self.letter = letter; self.number = number; self.isToday = isToday
        self.isSelected = isSelected; self.isLocked = isLocked; self.mark = mark; self.accessibility = accessibility
    }
}

/// The shared week strip: Monday–Sunday of the selected day; the selected day is a glacier coin that slides,
/// today is ringed, each day's mark sits under it. Horizontal swipe = previous / next week.
public struct ZMWeekStrip: View {
    let days: [ZMWeekDay]
    let onPick: (String) -> Void
    let onWeek: (Int) -> Void
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(days: [ZMWeekDay], onPick: @escaping (String) -> Void, onWeek: @escaping (Int) -> Void) {
        self.days = days; self.onPick = onPick; self.onWeek = onWeek
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { d in
                Button { if !d.isLocked { onPick(d.date) } } label: { cell(d) }
                    .buttonStyle(.plain)
                    .disabled(d.isLocked)
                    .accessibilityLabel(d.accessibility)
                    .accessibilityAddTraits(d.isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.vertical, 6)
        .background { RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).fill(ZM.milk.opacity(0.7)) }
        .overlay { RoundedRectangle(cornerRadius: ZM.radiusSmall, style: .continuous).strokeBorder(ZM.milkEdge, lineWidth: 1) }
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard abs(v.translation.width) > 50, abs(v.translation.width) > abs(v.translation.height) else { return }
            onWeek(v.translation.width < 0 ? 1 : -1)
        })
        .animation(ZMMotion.resolve(ZMMotion.component, reduce: reduce), value: days.first(where: \.isSelected)?.date)
        .sensoryFeedback(.selection, trigger: days.first(where: \.isSelected)?.date)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A hét napjai")
        .accessibilityAction(named: "Előző hét") { onWeek(-1) }
        .accessibilityAction(named: "Következő hét") { onWeek(1) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func cell(_ d: ZMWeekDay) -> some View {
        VStack(spacing: 5) {
            Text(d.letter).font(.caption2.weight(.semibold)).foregroundStyle(d.isSelected ? ZM.glacier : ZM.ink3)
            ZStack {
                if d.isSelected {
                    Circle().fill(ZM.glacier).matchedGeometryEffect(id: "sel", in: ns)
                } else if d.isToday {
                    Circle().strokeBorder(ZM.glacier, lineWidth: 1.4)
                }
                Text(d.number).font(.callout.weight(d.isSelected ? .semibold : .regular).monospacedDigit())
                    .foregroundStyle(d.isSelected ? ZM.onSlate : (d.isLocked ? ZM.ink3.opacity(0.6) : ZM.ink))
            }
            .frame(width: 34, height: 34)
            mark(d.mark).frame(height: 8)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .contentShape(.rect)
        .opacity(d.isLocked ? 0.55 : 1)
    }

    @ViewBuilder private func mark(_ m: ZMDayMark) -> some View {
        switch m {
        case .none: Circle().fill(ZM.frost).frame(width: 3, height: 3)
        case .ring(let f):
            ZStack {
                Circle().stroke(ZM.frost, lineWidth: 1.6)
                Circle().trim(from: 0, to: min(max(f, 0), 1)).stroke(ZM.glacier, style: .init(lineWidth: 1.6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }.frame(width: 8, height: 8)
        case .tick: ZMGlyphView(.check, size: 9, weight: 2).foregroundStyle(ZM.glacier)
        case .dot: Circle().strokeBorder(ZM.glacier, lineWidth: 1.2).frame(width: 7, height: 7)
        case .done: Circle().fill(ZM.glacier).frame(width: 7, height: 7)
        case .missed: Circle().strokeBorder(ZM.watch, style: .init(lineWidth: 1.2, dash: [2, 1.5])).frame(width: 7, height: 7)
        }
    }
}

/// Simulator review: `-zmScroll 0.5` opens every Zúzmara page scrolled to that point (0 top, 1 bottom). Nil in use.
enum ZMPageDebug {
    static var anchor: UnitPoint? {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "zmScroll")
        return v > 0 ? UnitPoint(x: 0.5, y: v) : nil
        #else
        return nil
        #endif
    }
}

public extension EnvironmentValues {
    /// Review only: a scripted demo sets an offset and the page scrolls there smoothly (nil in use).
    @Entry var zmDemoScroll: CGFloat? = nil
}
