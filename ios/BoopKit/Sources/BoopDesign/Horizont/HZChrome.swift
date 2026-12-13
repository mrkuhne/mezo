import SwiftUI

// Horizont chrome: the scroll-aware page, the one ATLAS header (big + compact), the shared week strip and the dock.
//
// The dock keeps the app's existing smart behaviour (spec `00-megbizas.md` §21): five tabs, the Atlas entry and the
// „+”; scrolling down folds the tabs left into the active tab's icon, the Atlas entry stretches into the long
// „Kérdezd Atlastól” field, the mic and the „+” stay; scrolling up, reaching the top, or a tap on the folded icon opens
// it again. Every state change is one spring on one value, so it can be interrupted mid-way and reverses smoothly.

/// The shell's shared chrome state.
@MainActor @Observable
public final class HZChrome {
    public var dockFolded = false
    /// The visible page's scroll offset (for parallax).
    public var scrollY: CGFloat = 0
    /// While a page is pushed over a tab the dock steps aside.
    public var dockHidden = false
    /// Pages pushed over each tab (by tab id), counted by `vkPage()` — the dock steps aside while one is up.
    public var pushDepth: [String: Int] = [:]
    @ObservationIgnored private var anchor: CGFloat = 0

    public init() {}

    /// Called by the visible page as it scrolls. Direction needs 24 pt of travel to count, so a jitter never flips it.
    public func scrolled(to y: CGFloat) {
        scrollY = y
        if y <= 24 {
            if dockFolded { dockFolded = false }
            anchor = y
        } else if y - anchor > 24 {
            if !dockFolded { dockFolded = true }
            anchor = y
        } else if anchor - y > 24 {
            if dockFolded { dockFolded = false }
            anchor = y
        }
    }

    public func unfold() { dockFolded = false; anchor = scrollY }
    public func reset() { dockFolded = false; scrollY = 0; anchor = 0 }
}

extension EnvironmentValues {
    @Entry public var hzChrome: HZChrome? = nil
    /// The tab a view lives on (set per tab stack by the shell).
    @Entry public var hzTabID: String? = nil
}

/// Counts a pushed page on its tab while it is in the stack (`vkPage()` puts it on every pushed page).
public struct HZPushMarker: View {
    @Environment(\.hzChrome) private var chrome
    @Environment(\.hzTabID) private var tab
    public init() {}
    public var body: some View {
        Color.clear
            .onAppear { if let chrome, let tab { chrome.pushDepth[tab, default: 0] += 1 } }
            .onDisappear { if let chrome, let tab { chrome.pushDepth[tab] = max(0, (chrome.pushDepth[tab] ?? 1) - 1) } }
    }
}

// MARK: - page

/// A main page's scroll: reports its offset to the chrome, pins the compact header once the big one has gone, gives
/// the dock room at the bottom, offers pull-to-refresh when the page can reload.
public struct HZPageScroll<Content: View>: View {
    let title: String
    let dateLine: String
    let onCalendar: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    let content: Content
    @Environment(\.hzChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var compact = false
    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.hzTabID) private var tabID

    public init(title: String, dateLine: String, onCalendar: (() -> Void)? = nil,
                onRefresh: (@Sendable () async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.dateLine = dateLine; self.onCalendar = onCalendar; self.onRefresh = onRefresh
        self.content = content()
    }

    public var body: some View {
        scroll
            .background(HZGround())
            .overlay(alignment: .top) {
                if compact {
                    HZCompactBar(title: title, dateLine: dateLine, onCalendar: onCalendar)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(HZMotion.or(HZMotion.component, reduce: reduceMotion), value: compact)
    }

    @ViewBuilder private var scroll: some View {
        let base = ScrollView {
            VStack(alignment: .leading, spacing: HZSpace.gap) { content }
                .padding(.horizontal, HZSpace.page)
                .padding(.bottom, HZSpace.dockClearance)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .hzTourScroll)) { note in
            guard (note.object as? String) == tabID, let y = note.userInfo?["y"] as? CGFloat else { return }
            withAnimation(.smooth(duration: 1.1)) { position.scrollTo(y: y) }
        }
        // `-hzScroll 900`: the page opens scrolled, so a long page can be photographed from the command line
        .task {
            let y = UserDefaults.standard.double(forKey: "hzScroll")
            guard y > 0 else { return }
            try? await Task.sleep(for: .seconds(2.5))
            position.scrollTo(y: y)
        }
        #endif
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { _, y in
            chrome?.scrolled(to: y)
            let c = y > 150
            if c != compact { compact = c }
        }
        if let onRefresh { base.refreshable { await onRefresh() } } else { base }
    }
}

/// The page ground: the lavender mist / deep space, with a faint horizon glow at the top.
public struct HZGround: View {
    public init() {}
    public var body: some View {
        ZStack(alignment: .top) {
            HZ.ground
            LinearGradient(colors: [HZ.violet.opacity(0.10), .clear], startPoint: .top, endPoint: .center)
                .frame(height: 420)
        }
        .ignoresSafeArea()
    }
}

// MARK: - header

/// The one ATLAS header of every main page: wordmark + the page's controls + calendar + account, the page name in
/// condensed caps with the date beside it, and — where the page has days — the shared week strip under it.
public struct HZHeader<Controls: View>: View {
    let title: String
    let dateLine: String
    let isToday: Bool
    let week: [VKWeekDay]?
    let hue: Color
    let onPick: (String) -> Void
    let onShift: ((Int) -> Void)?
    let onToday: (() -> Void)?
    let onCalendar: () -> Void
    let onAccount: () -> Void
    let controls: Controls

    public init(title: String, dateLine: String, isToday: Bool = true, week: [VKWeekDay]? = nil, hue: Color = HZ.violet,
                onPick: @escaping (String) -> Void = { _ in }, onShift: ((Int) -> Void)? = nil,
                onToday: (() -> Void)? = nil, onCalendar: @escaping () -> Void, onAccount: @escaping () -> Void,
                @ViewBuilder controls: () -> Controls) {
        self.title = title; self.dateLine = dateLine; self.isToday = isToday; self.week = week; self.hue = hue
        self.onPick = onPick; self.onShift = onShift; self.onToday = onToday; self.onCalendar = onCalendar
        self.onAccount = onAccount; self.controls = controls()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: HZSpace.m) {
            HStack(spacing: 8) {
                HZWordmark()
                Spacer(minLength: 8)
                controls
                HZIconButton("Naptár", action: onCalendar) { HZGlyph.calendar.view(size: 20) }
                HZIconButton("Fiók és beállítások", action: onAccount) { HZGlyph.account.view(size: 20) }
            }
            HStack(alignment: .lastTextBaseline, spacing: HZSpace.m) {
                Text(title.uppercased(with: Locale(identifier: "hu_HU")))
                    .font(HZFont.pageTitle).foregroundStyle(HZ.ink)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 2) {
                    HZLabel(dateLine, color: isToday ? HZ.ink3 : HZ.amberText)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 4)
                if !isToday, let onToday {
                    Button(action: onToday) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold))
                            Text("Ma").font(HZFont.subhead.weight(.semibold))
                        }
                        .foregroundStyle(HZ.ink)
                        .padding(.horizontal, 12).frame(minHeight: 36)
                        .background(Capsule().fill(HZ.panel)).overlay(Capsule().strokeBorder(HZ.hairline))
                        .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(HZPressStyle())
                    .accessibilityLabel("Vissza a mai napra")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            if let week {
                HZWeekStrip(days: week, hue: hue, onPick: onPick, onShift: onShift)
            }
        }
        .padding(.top, HZSpace.s)
        .animation(HZMotion.component, value: isToday)
    }
}

public extension HZHeader where Controls == EmptyView {
    init(title: String, dateLine: String, isToday: Bool = true, week: [VKWeekDay]? = nil, hue: Color = HZ.violet,
         onPick: @escaping (String) -> Void = { _ in }, onShift: ((Int) -> Void)? = nil, onToday: (() -> Void)? = nil,
         onCalendar: @escaping () -> Void, onAccount: @escaping () -> Void) {
        self.init(title: title, dateLine: dateLine, isToday: isToday, week: week, hue: hue, onPick: onPick,
                  onShift: onShift, onToday: onToday, onCalendar: onCalendar, onAccount: onAccount) { EmptyView() }
    }
}

/// The header once the page has scrolled: one slim bar, pinned — the mark, the page name, the date, the calendar.
public struct HZCompactBar: View {
    let title: String
    let dateLine: String
    let onCalendar: (() -> Void)?
    public init(title: String, dateLine: String, onCalendar: (() -> Void)?) {
        self.title = title; self.dateLine = dateLine; self.onCalendar = onCalendar
    }
    public var body: some View {
        HStack(spacing: 10) {
            HZOrbitMark(size: 18)
            Text(title.uppercased(with: Locale(identifier: "hu_HU"))).font(HZFont.title3.weight(.heavy).width(.condensed))
                .foregroundStyle(HZ.ink)
            HZLabel(dateLine)
            Spacer()
            if let onCalendar {
                Button(action: onCalendar) {
                    HZGlyph.calendar.view(size: 18).foregroundStyle(HZ.ink).frame(width: 44, height: 40).contentShape(.rect)
                }
                .buttonStyle(HZPressStyle())
                .accessibilityLabel("Naptár")
            }
        }
        .padding(.horizontal, HZSpace.page)
        .padding(.bottom, 6)
        .background {
            Rectangle().fill(.bar).overlay(alignment: .bottom) { Rectangle().fill(HZ.hairline).frame(height: 0.5) }
                .ignoresSafeArea(edges: .top)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - week strip

/// The shared week strip: seven days, the chosen one lit in the arc, today marked with an amber dot, each day's mark
/// from its page (done · planned · missed · progress ring). Swipe sideways to move a week when the page allows it.
public struct HZWeekStrip: View {
    let days: [VKWeekDay]
    let hue: Color
    let onPick: (String) -> Void
    let onShift: ((Int) -> Void)?
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(days: [VKWeekDay], hue: Color = HZ.violet, onPick: @escaping (String) -> Void, onShift: ((Int) -> Void)? = nil) {
        self.days = days; self.hue = hue; self.onPick = onPick; self.onShift = onShift
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button {
                    withAnimation(HZMotion.or(HZMotion.component, reduce: reduceMotion)) { onPick(day.date) }
                } label: {
                    VStack(spacing: 6) {
                        Text(day.letter.uppercased(with: Locale(identifier: "hu_HU"))).font(HZFont.label).tracking(0.8)
                            .foregroundStyle(day.isSelected ? Color.white.opacity(0.85) : HZ.ink3)
                        Text(day.number).font(HZFont.numberS)
                            .foregroundStyle(day.isSelected ? Color.white : HZ.ink)
                        HZDayMark(mark: day.mark, selected: day.isSelected, hue: hue, dot: day.dot)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if day.isSelected {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(HZ.arc(.top, .bottom))
                                .shadow(color: HZ.rose.opacity(0.35), radius: 8, y: 4)
                                .matchedGeometryEffect(id: "sel", in: ns)
                        }
                    }
                    .overlay(alignment: .top) {
                        if day.isToday && !day.isSelected {
                            Circle().fill(HZ.amber).frame(width: 5, height: 5).offset(y: 2)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(HZPressStyle(tick: false))
                .sensoryFeedback(.selection, trigger: day.isSelected) { _, n in n }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(HZ.panel))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(HZ.hairline, lineWidth: 1))
        .shadow(color: HZ.shadow, radius: 10, y: 4)
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard let onShift, abs(v.translation.width) > 60, abs(v.translation.width) > abs(v.translation.height) else { return }
            withAnimation(HZMotion.or(HZMotion.navigation, reduce: reduceMotion)) { onShift(v.translation.width < 0 ? 1 : -1) }
        })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Hét")
        .accessibilityAction(named: "Előző hét") { onShift?(-1) }
        .accessibilityAction(named: "Következő hét") { onShift?(1) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A day's small mark under its number.
public struct HZDayMark: View {
    let mark: VKWeekDay.Mark
    let selected: Bool
    let hue: Color
    let dot: Color?
    public init(mark: VKWeekDay.Mark, selected: Bool, hue: Color, dot: Color? = nil) {
        self.mark = mark; self.selected = selected; self.hue = hue; self.dot = dot
    }
    public var body: some View {
        HStack(spacing: 3) {
            ZStack {
                switch mark {
                case .done:
                    Circle().fill(selected ? Color.white : hue)
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy))
                        .foregroundStyle(selected ? hue : Color.white)
                case .planned:
                    Circle().strokeBorder(selected ? Color.white : hue, lineWidth: 1.5)
                case .missed:
                    Circle().strokeBorder(selected ? Color.white.opacity(0.8) : HZ.coral, style: StrokeStyle(lineWidth: 1.3, dash: [2, 2]))
                case .none:
                    Circle().fill(selected ? Color.white.opacity(0.5) : HZ.track).frame(width: 5, height: 5)
                case .ring(let f):
                    Circle().stroke(selected ? Color.white.opacity(0.3) : HZ.track, lineWidth: 2)
                    Circle().trim(from: 0, to: max(0, min(1, f))).stroke(selected ? Color.white : hue,
                        style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 12, height: 12)
            if let dot { Circle().fill(selected ? Color.white : dot).frame(width: 5, height: 5) }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }
}

// MARK: - dock

/// One tab of the dock.
public struct HZDockTab: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let glyph: HZGlyph
    public init(id: String, title: String, glyph: HZGlyph) { self.id = id; self.title = title; self.glyph = glyph }
}

/// The dock: [ five tabs ] [ Atlas ] [ + ] — folding into [ active ] [ Kérdezd Atlastól · mic ] [ + ].
public struct HZDock: View {
    let tabs: [HZDockTab]
    let selected: String
    let folded: Bool
    let onSelect: (String) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    public init(tabs: [HZDockTab], selected: String, folded: Bool, onSelect: @escaping (String) -> Void,
                onUnfold: @escaping () -> Void, onAsk: @escaping () -> Void, onMic: @escaping () -> Void,
                onPlus: @escaping () -> Void) {
        self.tabs = tabs; self.selected = selected; self.folded = folded; self.onSelect = onSelect
        self.onUnfold = onUnfold; self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private let height: CGFloat = 62

    public var body: some View {
        HStack(spacing: 8) {
            if folded { foldedTab; askField } else { tabRow; askOrb }
            plus
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
        .animation(reduceMotion ? .easeInOut(duration: 0.18) : HZMotion.navigation, value: folded)
        .animation(reduceMotion ? nil : HZMotion.component, value: selected)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // the surfaces
    private var shellFill: some View {
        Capsule().fill(HZ.panel.opacity(scheme == .dark ? 0.9 : 0.94))
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(HZ.hairline, lineWidth: 1))
            .shadow(color: Color(hex: 0x2A1C66).opacity(scheme == .dark ? 0.5 : 0.16), radius: 18, y: 8)
    }

    private var tabRow: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let on = tab.id == selected
                Button { onSelect(tab.id) } label: {
                    VStack(spacing: 3) {
                        glyph(tab, on: on)
                        Text(tab.title).font(.system(size: 10, weight: on ? .bold : .medium)).lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(on ? HZ.violetText : HZ.ink3)
                    }
                    .frame(maxWidth: .infinity, minHeight: height)
                    .contentShape(.rect)
                }
                .buttonStyle(HZPressStyle(tick: false))
                .sensoryFeedback(.selection, trigger: on) { _, n in n }
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, 4)
        .background(shellFill.matchedGeometryEffect(id: "tabsBG", in: ns))
        .accessibilityElement(children: .contain)
    }

    private func glyph(_ tab: HZDockTab, on: Bool) -> some View {
        ZStack {
            if on {
                Circle().fill(HZ.violet.opacity(scheme == .dark ? 0.28 : 0.14)).frame(width: 36, height: 36)
                    .matchedGeometryEffect(id: "activeDisk", in: ns)
            }
            tab.glyph.view(size: 22, weight: on ? 2 : 1.6)
                .foregroundStyle(on ? AnyShapeStyle(HZ.arc(.topLeading, .bottomTrailing)) : AnyShapeStyle(HZ.ink2))
        }
        .frame(width: 36, height: 30)
        .matchedGeometryEffect(id: "tab-\(tab.id)", in: ns)
    }

    /// Folded: every tab's glyph gathers here, only the active one stays lit — a tap opens the row again.
    private var foldedTab: some View {
        Button(action: onUnfold) {
            ZStack {
                ForEach(tabs) { tab in
                    glyph(tab, on: tab.id == selected).opacity(tab.id == selected ? 1 : 0)
                }
            }
            .frame(width: height, height: height)
            .contentShape(Capsule())
        }
        .buttonStyle(HZPressStyle())
        .background(shellFill.matchedGeometryEffect(id: "tabsBG", in: ns))
        .accessibilityLabel((tabs.first { $0.id == selected }?.title ?? "") + ", menü kinyitása")
    }

    private var orbFill: some View {
        Capsule().fill(LinearGradient(colors: [HZ.night, Color(hex: 0x241E52)], startPoint: .top, endPoint: .bottom))
            .overlay(Capsule().strokeBorder(HZ.arc(.topLeading, .bottomTrailing), lineWidth: 1.5))
            .shadow(color: HZ.violet.opacity(0.35), radius: 12, y: 4)
    }

    private var spark: some View {
        HZSpark().foregroundStyle(HZ.arc(.topLeading, .bottomTrailing)).frame(width: 22, height: 22)
            .matchedGeometryEffect(id: "spark", in: ns)
    }

    private var askOrb: some View {
        Button(action: onAsk) {
            spark.frame(width: height, height: height).contentShape(Capsule())
        }
        .buttonStyle(HZPressStyle())
        .background(orbFill.matchedGeometryEffect(id: "askBG", in: ns))
        .accessibilityLabel("Atlas")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    private var askField: some View {
        HStack(spacing: 0) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    spark
                    Text("Kérdezd Atlastól").font(HZFont.body).foregroundStyle(.white.opacity(0.88)).lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                    Spacer(minLength: 0)
                }
                .padding(.leading, 18)
                .frame(height: height)
                .contentShape(.rect)
            }
            .buttonStyle(HZPressStyle())
            .accessibilityLabel("Kérdezd Atlastól")
            Button(action: onMic) {
                Image(systemName: "mic").font(.body.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                    .frame(width: 48, height: height).contentShape(.rect)
            }
            .buttonStyle(HZPressStyle())
            .accessibilityLabel("Kérdezés hanggal")
            .transition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .background(orbFill.matchedGeometryEffect(id: "askBG", in: ns))
    }

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(HZ.ink)
                .frame(width: height, height: height)
                .background(shellFill)
                .contentShape(Circle())
        }
        .buttonStyle(HZPressStyle())
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Étel, ital, súly, alvás, napló és a többi gyorsrögzítés")
    }
}

/// Under the dock, over the page: the page fades into the ground so busy content never reads through.
public struct HZDockFloor: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [HZ.ground.opacity(0), HZ.ground.opacity(0.88), HZ.ground], startPoint: .top,
                       endPoint: .init(x: 0.5, y: 0.75))
            .frame(height: 130)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if DEBUG
public extension Notification.Name {
    /// The recording tour's scroll request; `object` is the tab id, `userInfo["y"]` the offset.
    static let hzTourScroll = Notification.Name("hzTourScroll")
}
#endif
