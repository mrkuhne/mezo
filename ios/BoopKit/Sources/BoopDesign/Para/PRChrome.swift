import SwiftUI

// The shared frame of every main page: the ATLAS header with the day, the week strip, the page scaffold that
// tells the bottom bar which way the page is moving, and the bar itself.

/// What the pages tell the bar. One object for the whole shell; only the bar reads `folded`.
@MainActor @Observable public final class PRChromeState {
    /// The bar is folded into one row (scrolling down).
    public var folded = false
    /// How many pushed pages each place has on its stack (every pushed page reports through `vkPage()`, under the
    /// place it was pushed in — hidden tabs stay mounted, so one shared count would hide the bar on the wrong tab).
    public var pushedIn: [String: Int] = [:]
    public init() {}
    /// The bar hides while the shown place has a page pushed.
    public func pushed(in place: String) -> Int { pushedIn[place] ?? 0 }
    public func unfold() { if folded { folded = false } }
}

/// The ATLAS mark: the dial's arc with its knob — the look's own sign, used for the AI entry.
public struct PRAtlasMark: View {
    var color: Color
    public init(color: Color = .white) { self.color = color }
    public var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                PRArc(to: 1).stroke(color.opacity(0.45), style: StrokeStyle(lineWidth: s * 0.085, lineCap: .round))
                PRArc(to: 0.68).stroke(color, style: StrokeStyle(lineWidth: s * 0.085, lineCap: .round))
                Circle().fill(color).frame(width: s * 0.26, height: s * 0.26).offset(y: s * 0.16)
            }
            .frame(width: s, height: s).position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .accessibilityHidden(true)
    }
}

/// The app's settings, opened from every page's header (the app hands it in; nil hides the button).
private struct PROpenSettingsKey: EnvironmentKey { static let defaultValue: (@MainActor @Sendable () -> Void)? = nil }
public extension EnvironmentValues {
    var prOpenSettings: (@MainActor @Sendable () -> Void)? {
        get { self[PROpenSettingsKey.self] }
        set { self[PROpenSettingsKey.self] = newValue }
    }
}

// ── the header ───────────────────────────────────────────────────────────────────────────────────────────────

/// The header's day: what the big line says, what the folded row says, and whether it is today.
public struct PRHeaderDay: Equatable, Sendable {
    public var long: String
    public var short: String
    public var isToday: Bool
    public init(long: String, short: String, isToday: Bool) { self.long = long; self.short = short; self.isToday = isToday }
}

/// The week's seven days. The chosen day is a white pill; a mark under the number says what that day holds.
public struct PRWeekStrip: View {
    let days: [VKWeekDay]
    /// Days that cannot be picked (the future, on pages that only look back).
    var disabled: Set<String>
    let onPick: (String) -> Void
    /// −1 = the week before, +1 = the week after (a swipe across the strip, or the VoiceOver actions).
    var onWeek: ((Int) -> Void)?
    @Environment(\.prTone) private var tone
    @Environment(\.prDay) private var day0
    @Namespace private var pill
    public init(days: [VKWeekDay], disabled: Set<String> = [], onPick: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil) {
        self.days = days; self.disabled = disabled; self.onPick = onPick; self.onWeek = onWeek
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: {
                    VStack(spacing: 3) {
                        Text(day.letter).font(.prCaption).foregroundStyle(day.isSelected ? PR.ink2 : PR.ink3)
                        Text(day.number).font(.pr(17, day.isSelected ? .medium : .regular, relativeTo: .body)).monospacedDigit()
                            .foregroundStyle(PR.ink)
                        mark(day)
                    }
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background {
                        if day.isSelected {
                            RoundedRectangle(cornerRadius: 20, style: .continuous).fill((day0 ? tone.day : tone.night).opacity(0.5))
                                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.20)))
                                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.5), lineWidth: 1))
                                .matchedGeometryEffect(id: "pill", in: pill)
                        } else if day.isToday {
                            RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle(scale: 0.94))
                .disabled(disabled.contains(day.date))
                .opacity(disabled.contains(day.date) ? 0.4 : 1)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? .isSelected : [])
            }
        }
        .prAnimation(PRMotion.component, value: days.first(where: \.isSelected)?.date)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 28).onEnded { g in
            guard let onWeek, abs(g.translation.width) > abs(g.translation.height) * 1.5, abs(g.translation.width) > 48 else { return }
            onWeek(g.translation.width < 0 ? 1 : -1)
        })
        .accessibilityAction(named: "Előző hét") { onWeek?(-1) }
        .accessibilityAction(named: "Következő hét") { onWeek?(1) }
    }

    @ViewBuilder private func mark(_ day: VKWeekDay) -> some View {
        let ink = tone.accent
        ZStack {
            switch day.mark {
            case .done: Circle().fill(ink).frame(width: 7, height: 7)
            case .planned: Circle().strokeBorder(ink, lineWidth: 1.5).frame(width: 8, height: 8)
            case .missed: Circle().strokeBorder(PR.worse, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 8, height: 8)
            case .ring(let p):
                Circle().stroke(Color.white.opacity(0.25), lineWidth: 2).frame(width: 9, height: 9)
                Circle().trim(from: 0, to: min(max(p, 0), 1)).stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 9, height: 9)
            case .none: Circle().fill(Color.white.opacity(0.22)).frame(width: 4, height: 4)
            }
        }
        .frame(height: 11)
        .overlay(alignment: .trailing) { if let dot = day.dot { Circle().fill(dot).frame(width: 4, height: 4).offset(x: 9) } }
    }
}

/// A main page: backdrop, the one-row ATLAS header pinned at the top, the week strip right under it, and the
/// content as a column of tiles. `title` is never drawn: VoiceOver and the bar say it.
public struct PRPage<Controls: View, Content: View>: View {
    let tone: PRTone
    let title: String
    let day: PRHeaderDay
    var week: [VKWeekDay]
    var disabledDays: Set<String> = []
    var onWeek: ((Int) -> Void)?
    var onPickDay: (String) -> Void
    var onCalendar: () -> Void
    var onToday: (() -> Void)?
    var refresh: (@Sendable () async -> Void)?
    var bottomInset: CGFloat
    var scrollTo: Binding<String?>?
    @ViewBuilder var controls: Controls
    @ViewBuilder var content: Content

    @Environment(PRChromeState.self) private var chrome: PRChromeState?
    @Environment(\.prDay) private var dayLook
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.prOpenSettings) private var settings
    @State private var pinned: Double = 0
    @State private var travel: CGFloat = 0

    public init(tone: PRTone, title: String, day: PRHeaderDay, week: [VKWeekDay] = [], disabledDays: Set<String> = [],
                onPickDay: @escaping (String) -> Void = { _ in }, onWeek: ((Int) -> Void)? = nil,
                onCalendar: @escaping () -> Void, onToday: (() -> Void)? = nil, refresh: (@Sendable () async -> Void)? = nil,
                bottomInset: CGFloat = 96, scrollTo: Binding<String?>? = nil,
                @ViewBuilder controls: () -> Controls, @ViewBuilder content: () -> Content) {
        self.tone = tone; self.title = title; self.day = day; self.week = week; self.onPickDay = onPickDay
        self.disabledDays = disabledDays; self.onWeek = onWeek
        self.onCalendar = onCalendar; self.onToday = onToday; self.refresh = refresh; self.bottomInset = bottomInset
        self.scrollTo = scrollTo; self.controls = controls(); self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .top) {
            PRBackdrop(tone)
            ScrollViewReader { reader in
                scroll
                    .onChange(of: scrollTo?.wrappedValue) { _, id in
                        guard let id else { return }
                        withAnimation(reduce ? nil : PRMotion.navigation) { reader.scrollTo(id, anchor: .top) }
                        scrollTo?.wrappedValue = nil
                    }
            }
            pinnedRow
        }
        .environment(\.prTone, tone)
    }

    @ViewBuilder private var scroll: some View {
        let view = ScrollView {
            VStack(spacing: PR.gap) {
                largeHeader
                content
            }
            .padding(.horizontal, PR.margin)
            .padding(.top, 52)
            .padding(.bottom, bottomInset)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { geo in geo.contentOffset.y + geo.contentInsets.top } action: { old, new in
            track(old: old, new: new)
        }
        if let refresh { view.refreshable { await refresh() } } else { view }
    }

    /// The row's glass grows over the first 40 points of travel; the bar folds after 28 points down and opens after
    /// 18 points up (or near the top) — state changes on direction, never per frame.
    private func track(old: CGFloat, new: CGFloat) {
        let p = Double(min(max((new - 4) / 36, 0), 1))
        let stepped = (p * 12).rounded() / 12
        if stepped != pinned { pinned = stepped }
        guard let chrome else { return }
        if new < 24 { travel = 0; if chrome.folded { withAnimation(reduce ? PRMotion.still : PRMotion.component) { chrome.folded = false } }; return }
        let delta = new - old
        if (delta > 0) != (travel > 0) { travel = 0 }
        travel += delta
        if travel > 28, !chrome.folded { withAnimation(reduce ? PRMotion.still : PRMotion.component) { chrome.folded = true } }
        if travel < -18, chrome.folded { withAnimation(reduce ? PRMotion.still : PRMotion.component) { chrome.folded = false } }
    }

    /// Under the row: the week, then the content. No page name and no date line (owner, 2026-12-13: „A headed legyen
    /// nagyon rövid egy sor … és egybol jöjjön alatta a tartalom vagy nap választó"). The name is still spoken.
    private var largeHeader: some View {
        Group {
            if !week.isEmpty {
                PRWeekStrip(days: week, disabled: disabledDays, onPick: onPickDay, onWeek: onWeek)
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title), \(day.long)")
    }

    /// The header: one short row, always on screen — ATLAS, the page's own controls, „Ma" when another day is shown,
    /// the calendar and the settings. A strip of glass grows behind it once the content scrolls under it.
    private var pinnedRow: some View {
        HStack(spacing: 8) {
            Text("ATLAS").font(.pr(14, .semibold, relativeTo: .caption)).tracking(3.4).foregroundStyle(PR.ink)
                .accessibilityLabel("ATLAS, \(title)").accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            controls
            if !day.isToday, let onToday {
                Button(action: onToday) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward").font(.system(size: 11, weight: .semibold))
                        Text("Ma").font(.pr(14, .medium, relativeTo: .subheadline))
                    }
                    .foregroundStyle(PR.ink)
                    .padding(.horizontal, 12).frame(height: 34)
                    .background(Capsule().fill((dayLook ? tone.day : tone.night).opacity(0.5)).overlay(Capsule().fill(.white.opacity(0.20))).overlay(Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1)))
                    .frame(minHeight: PR.touch).contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle())
                .accessibilityLabel("Vissza a mára")
                .accessibilityHint("Most \(day.long) látszik")
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            PRRoundButton("calendar", label: "Naptár, \(day.long)", size: 38, action: onCalendar)
            if let settings { PRRoundButton("gearshape", label: "Beállítások", size: 38, action: settings) }
        }
        .padding(.leading, 16).padding(.trailing, 6)
        .frame(height: 50)
        .background {
            Capsule().fill(.clear).glassEffect(.regular, in: .capsule).opacity(pinned)
        }
        .padding(.horizontal, PR.margin - 2)
        .shadow(color: .black.opacity(0.25 * (1 - pinned)), radius: 6, y: 1)
        .prAnimation(PRMotion.component, value: day.isToday)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

public extension PRPage where Controls == EmptyView {
    init(tone: PRTone, title: String, day: PRHeaderDay, week: [VKWeekDay] = [], disabledDays: Set<String> = [],
         onPickDay: @escaping (String) -> Void = { _ in }, onWeek: ((Int) -> Void)? = nil,
         onCalendar: @escaping () -> Void, onToday: (() -> Void)? = nil, refresh: (@Sendable () async -> Void)? = nil,
         bottomInset: CGFloat = 96, scrollTo: Binding<String?>? = nil, @ViewBuilder content: () -> Content) {
        self.init(tone: tone, title: title, day: day, week: week, disabledDays: disabledDays, onPickDay: onPickDay, onWeek: onWeek,
                  onCalendar: onCalendar, onToday: onToday,
                  refresh: refresh, bottomInset: bottomInset, scrollTo: scrollTo, controls: { EmptyView() }, content: content)
    }
}

// ── a pushed page: the compact header ────────────────────────────────────────────────────────────────────────

/// A page one step in: the same backdrop and glass, and the header's compact form — back, ATLAS, the page's own
/// controls. What the page is about is said by its first tile, not by a title line.
public struct PRSubPage<Controls: View, Content: View>: View {
    let tone: PRTone
    let title: String
    var line: String?
    let onBack: () -> Void
    @ViewBuilder var controls: Controls
    @ViewBuilder var content: Content
    @State private var pinned: Double = 0

    public init(tone: PRTone, title: String, line: String? = nil, onBack: @escaping () -> Void,
                @ViewBuilder controls: () -> Controls, @ViewBuilder content: () -> Content) {
        self.tone = tone; self.title = title; self.line = line; self.onBack = onBack
        self.controls = controls(); self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .top) {
            PRBackdrop(tone)
            ScrollView {
                VStack(spacing: PR.gap) { content }
                    .padding(.horizontal, PR.margin)
                    .padding(.top, 56)
                    .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { geo in geo.contentOffset.y + geo.contentInsets.top } action: { _, new in
                let p = Double(min(max((new - 4) / 36, 0), 1))
                let stepped = (p * 10).rounded() / 10
                if stepped != pinned { pinned = stepped }
            }
            HStack(spacing: 8) {
                PRRoundButton("chevron.left", label: "Vissza", size: 38, action: onBack)
                Text("ATLAS").font(.pr(14, .semibold, relativeTo: .caption)).tracking(3.4).foregroundStyle(PR.ink)
                    .accessibilityLabel("ATLAS, \(title)\(line.map { ", \($0)" } ?? "")").accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                controls
            }
            .padding(.horizontal, 6)
            .frame(height: 50)
            .background { Capsule().fill(.clear).glassEffect(.regular, in: .capsule).opacity(pinned) }
            .padding(.horizontal, PR.margin - 2)
            .shadow(color: .black.opacity(0.25 * (1 - pinned)), radius: 6, y: 1)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .environment(\.prTone, tone)
        .toolbar(.hidden, for: .navigationBar)
    }
}

public extension PRSubPage where Controls == EmptyView {
    init(tone: PRTone, title: String, line: String? = nil, onBack: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(tone: tone, title: title, line: line, onBack: onBack, controls: { EmptyView() }, content: content)
    }
}

// ── the bottom bar ───────────────────────────────────────────────────────────────────────────────────────────

public struct PRBarItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let symbol: String
    public let tone: PRTone
    public init(id: String, title: String, symbol: String, tone: PRTone) { self.id = id; self.title = title; self.symbol = symbol; self.tone = tone }
}

/// Five places, the ATLAS entry and the „+" in one row. Scrolling down folds the places into the active one's
/// icon and stretches the ATLAS entry into a field; scrolling up, or a tap on the icon, opens it again.
public struct PRBar: View {
    let items: [PRBarItem]
    let selected: String
    let folded: Bool
    let onSelect: (String) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Namespace private var glass
    @Namespace private var disc
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(items: [PRBarItem], selected: String, folded: Bool, onSelect: @escaping (String) -> Void, onUnfold: @escaping () -> Void,
                onAsk: @escaping () -> Void, onMic: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.items = items; self.selected = selected; self.folded = folded; self.onSelect = onSelect; self.onUnfold = onUnfold
        self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private static let height: CGFloat = 60

    public var body: some View {
        GlassEffectContainer(spacing: 14) {
            HStack(spacing: 8) {
                if folded { foldedTab } else { tabs }
                ask
                plus
            }
        }
        .frame(height: Self.height)
        .padding(.horizontal, PR.margin + 2)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private var active: PRBarItem { items.first { $0.id == selected } ?? items[0] }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let on = item.id == selected
                Button { onSelect(item.id) } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.symbol).font(.system(size: 18, weight: on ? .semibold : .regular))
                            .symbolVariant(on ? .fill : .none)
                        Text(item.title).font(.pr(10, on ? .semibold : .medium, relativeTo: .caption2)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? PR.onPorcelain : PR.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if on {
                            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white).padding(4)
                                .matchedGeometryEffect(id: "disc", in: disc)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle(scale: 0.92))
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                // the bar's type is capped: a long press shows the place large (like the system tab bar)
                .accessibilityShowsLargeContentViewer { Label(item.title, systemImage: item.symbol) }
            }
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular.interactive(), in: .capsule)
        .glassEffectID("tabs", in: glass)
        .animation(reduce ? PRMotion.still : PRMotion.component, value: selected)
    }

    private var foldedTab: some View {
        Button(action: onUnfold) {
            Image(systemName: active.symbol).font(.system(size: 19, weight: .semibold)).symbolVariant(.fill)
                .foregroundStyle(PR.onPorcelain)
                .frame(width: Self.height - 8, height: Self.height - 8)
                .background { Circle().fill(.white).matchedGeometryEffect(id: "disc", in: disc) }
                .frame(width: Self.height, height: Self.height)
                .contentShape(Circle())
        }
        .buttonStyle(PRPressStyle(scale: 0.92))
        .glassEffect(.regular.interactive(), in: .circle)
        .glassEffectID("tabs", in: glass)
        .accessibilityLabel("\(active.title). Menü megnyitása")
        .accessibilityShowsLargeContentViewer { Label(active.title, systemImage: active.symbol) }
    }

    private var ask: some View {
        HStack(spacing: 0) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    PRAtlasMark().frame(width: 24, height: 24)
                    if folded {
                        Text("Kérdezd Atlastól").font(.pr(16, .regular, relativeTo: .body)).foregroundStyle(PR.ink2).lineLimit(1).minimumScaleFactor(0.8)
                            .transition(.opacity)
                        Spacer(minLength: 0)
                    }
                }
                .padding(.leading, folded ? 16 : 0)
                .frame(maxWidth: folded ? .infinity : nil, maxHeight: .infinity, alignment: folded ? .leading : .center)
                .frame(width: folded ? nil : Self.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(PRPressStyle(scale: 0.97))
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést")
            .accessibilityShowsLargeContentViewer { Label("Kérdezd Atlastól", systemImage: "sparkle") }
            if folded {
                Button(action: onMic) {
                    Image(systemName: "mic").font(.system(size: 17, weight: .medium)).foregroundStyle(PR.ink)
                        .frame(width: 48, height: Self.height).contentShape(Rectangle())
                }
                .buttonStyle(PRPressStyle(scale: 0.9))
                .accessibilityLabel("Kérdezd Atlastól, hanggal is")
                .accessibilityShowsLargeContentViewer { Label("Hanggal", systemImage: "mic") }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: folded ? .infinity : nil, maxHeight: .infinity)
        .glassEffect(.regular.interactive(), in: .capsule)
        .glassEffectID("ask", in: glass)
    }

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 22, weight: .regular)).foregroundStyle(.white)
                .frame(width: Self.height, height: Self.height)
                .background { Circle().fill(PR.teal).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)).shadow(color: .black.opacity(0.25), radius: 10, y: 5) }
                .contentShape(Circle())
        }
        .buttonStyle(PRPressStyle(scale: 0.9))
        .accessibilityLabel("Rögzítés")
        .accessibilityShowsLargeContentViewer { Label("Rögzítés", systemImage: "plus") }
    }
}

/// A pushed page says so, and the bar steps aside while it is up.
struct PRPushedMarker: ViewModifier {
    @Environment(PRChromeState.self) private var chrome: PRChromeState?
    @Environment(\.prPlace) private var place
    func body(content: Content) -> some View {
        content
            .onAppear { chrome?.pushedIn[place, default: 0] += 1 }
            .onDisappear { if let chrome { chrome.pushedIn[place] = max(0, (chrome.pushedIn[place] ?? 0) - 1) } }
    }
}

/// Which main place (tab) a view lives in; the shell sets it on each place's stack.
private struct PRPlaceKey: EnvironmentKey { static let defaultValue = "" }
/// Whether the place a view lives in is the one on screen (a visited place stays mounted, hidden, behind it).
private struct PRActiveKey: EnvironmentKey { static let defaultValue = true }
public extension EnvironmentValues {
    var prPlace: String {
        get { self[PRPlaceKey.self] }
        set { self[PRPlaceKey.self] = newValue }
    }
    var prActive: Bool {
        get { self[PRActiveKey.self] }
        set { self[PRActiveKey.self] = newValue }
    }
}
