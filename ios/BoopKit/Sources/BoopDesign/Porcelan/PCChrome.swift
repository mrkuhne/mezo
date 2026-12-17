import SwiftUI

// ATLAS · Porcelán — the frame every main page shares: the header, the week strip, the page scaffold that folds
// the bottom bar on scroll, and the bottom navigation itself (01-kreativ-irany.md §4).

/// The five main pages, in order.
public enum PCTab: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .ma: "Ma"
        case .etel: "Étel"
        case .naplo: "Napló"
        case .edzes: "Edzés"
        case .test: "Test"
        }
    }
    public var symbol: String {
        switch self {
        case .ma: "sun.max.fill"
        case .etel: "fork.knife"
        case .naplo: "book.closed.fill"
        case .edzes: "dumbbell.fill"
        case .test: "figure.arms.open"
        }
    }
    /// Which way the page's ground leans (Ma overrides it with the day's own lean).
    public var lean: PCLean {
        switch self {
        case .ma, .etel, .naplo, .edzes, .test: .balanced
        }
    }
    /// The page's own hue and ground.
    public var skin: PCSkin {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
    public var index: Int { PCTab.allCases.firstIndex(of: self) ?? 0 }
}

/// What the pages tell the frame: whether the bar is folded, and the one day the whole app looks at.
@MainActor @Observable
public final class PCChromeState {
    /// The bottom bar is folded into the active tab's icon and the „Kérdezz Atlastól" field.
    public var folded = false
    /// The selected day, shared by all five pages; nil = today (so midnight never strands a page on yesterday).
    public var day: Date?
    public init() {}

    /// The day every page shows.
    public func shownDay(now: Date = Date()) -> Date { day ?? now }
    public var isToday: Bool { day == nil }
    /// Picks a day; today (or a later day) is stored as nil.
    public func pick(_ date: Date?, calendar: Calendar = .current, now: Date = Date()) {
        guard let date else { day = nil; return }
        let d = calendar.startOfDay(for: date)
        day = d >= calendar.startOfDay(for: now) ? nil : d
    }
}

// MARK: - Header

/// The one header of ATLAS — a single short row, the same on all five pages: the wordmark, the calendar and the
/// settings (owner, 2026-12-17: the Kavics header's layout in Porcelán's own type). On another day than today the calendar button carries that
/// day's short date and a small „Ma" button returns to today; a page may add one control of its own.
public struct PCHeader<Control: View>: View {
    let isToday: Bool
    /// The shown day; its short date is written in the calendar button when it is not today.
    let day: Date?
    let onCalendar: () -> Void
    let onSettings: () -> Void
    let onToday: () -> Void
    @ViewBuilder var control: Control
    @Environment(\.pcSkin) private var skin

    public init(isToday: Bool, day: Date? = nil, onCalendar: @escaping () -> Void, onSettings: @escaping () -> Void,
                onToday: @escaping () -> Void, @ViewBuilder control: () -> Control) {
        self.isToday = isToday; self.day = day
        self.onCalendar = onCalendar; self.onSettings = onSettings; self.onToday = onToday; self.control = control()
    }

    public var body: some View {
        // a narrow phone, large text or a page's own control: the date leaves the button first, VoiceOver keeps it
        ViewThatFits(in: .horizontal) {
            row(dated: true)
            row(dated: false)
        }
        .frame(height: 50)
        .animation(PCMotion.component, value: isToday)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func row(dated: Bool) -> some View {
        HStack(spacing: 8) {
            PCWordmark()
            Spacer(minLength: 6)
            if !isToday {
                Button(action: onToday) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward").font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
                        Text("Ma").font(.system(.subheadline, design: .rounded).weight(.semibold)).fixedSize()
                    }
                    .foregroundStyle(skin.hue.text).padding(.horizontal, 12).frame(height: 36)
                    .background { PCRaised(radius: 18) }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Vissza a mai napra")
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
            calendarButton(dated: dated)
            control
            PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular, action: onSettings)
        }
    }

    /// Today: a round button. Another day: the button carries that day's short date.
    private func calendarButton(dated: Bool) -> some View {
        let text = isToday || !dated ? nil : day.map(Self.short)
        return Button(action: onCalendar) {
            HStack(spacing: 7) {
                Image(systemName: "calendar").font(.system(size: 16, weight: .regular))
                    .foregroundStyle(isToday ? PC.ink : skin.hue.text)
                if let text {
                    Text(text).font(.system(.subheadline, design: .rounded).weight(.medium)).foregroundStyle(PC.ink)
                        .lineLimit(1).fixedSize().contentTransition(.opacity)
                }
            }
            .padding(.horizontal, text == nil ? 0 : 13)
            .frame(minWidth: 40, minHeight: 40)
            .background { PCRaised(radius: 20) }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(isToday ? "Naptár" : "Naptár, " + (day.map(Self.long) ?? ""))
    }

    /// „dec. 16."
    private static func short(_ d: Date) -> String {
        d.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "hu_HU")))
    }
    private static func long(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(Locale(identifier: "hu_HU")))
    }
}

public extension PCHeader where Control == EmptyView {
    init(isToday: Bool, day: Date? = nil, onCalendar: @escaping () -> Void, onSettings: @escaping () -> Void,
         onToday: @escaping () -> Void) {
        self.init(isToday: isToday, day: day, onCalendar: onCalendar, onSettings: onSettings, onToday: onToday) { EmptyView() }
    }
}

/// „ATLAS" — the wordmark in the look's own type with the Atlas mark, always on screen.
public struct PCWordmark: View {
    var compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public var body: some View {
        HStack(spacing: 8) {
            PCAtlasMark(size: compact ? 16 : 20)
            Text("ATLAS").font(PCFont.display(compact ? 12 : 14, .semibold, relativeTo: .footnote)).tracking(compact ? 3 : 4)
                .foregroundStyle(PC.ink)
        }
        .lineLimit(1).fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

// MARK: - Week strip

/// The shared week strip, right on the page's ground (owner, 2026-12-17): only the chosen day is pressed in, in the page's
/// hue, like the chosen page in the bottom menu; today a thin ring, days to come dimmed, the page's own marks as small
/// dots underneath. It reads the kit's `VKWeekDay`, so every page keeps the marks it already computes.
public struct PCWeekStrip: View {
    let days: [VKWeekDay]
    /// nil = the page's own hue.
    let ownHue: PCHue?
    /// Edzés plans ahead: its coming days open too.
    var futureOpen: Bool
    @Environment(\.pcSkin) private var skin
    private var hue: PCHue { ownHue ?? skin.hue }
    let onPick: (String) -> Void
    /// A horizontal drag past the threshold asks for the week before (-1) or after (+1).
    var onShift: ((Int) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @State private var lastWeek = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(days: [VKWeekDay], hue: PCHue? = nil, futureOpen: Bool = false, onPick: @escaping (String) -> Void,
                onShift: ((Int) -> Void)? = nil) {
        self.days = days; self.ownHue = hue; self.futureOpen = futureOpen; self.onPick = onPick; self.onShift = onShift
    }

    private var week: String { days.first?.date ?? "" }
    /// The dip's glaze. In light the ground already wears the hue (the menu's tray is white), so it is mixed deeper.
    private var seatHue: PCHue {
        guard scheme == .light else { return hue }
        return PCHue(strong: hue.strong, soft: hue.soft, text: hue.text, tint: hue.tint.mix(with: hue.strong, by: 0.15))
    }
    private var hasMark: Bool {
        days.contains { switch $0.mark { case .none, .ring: false; default: true } }
    }
    private var hasLane: Bool { days.contains { $0.dot != nil } }
    private static func todayYmd() -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public var body: some View {
        // the page says which day is today; a week without it is compared with the clock
        let today = days.first(where: \.isToday)?.date ?? Self.todayYmd()
        let forward = week >= lastWeek
        ZStack {
            HStack(spacing: 0) {
                ForEach(days) { day in cell(day, closed: !futureOpen && day.date > today) }
            }
            // the chosen day sinks into the ground in the page's hue, exactly as the chosen page does in the bottom menu:
            // one dip that only changes place (two matched ones would fade into each other on the way)
            .background(alignment: .leading) {
                if let i = days.firstIndex(where: \.isSelected) {
                    GeometryReader { g in
                        let w = g.size.width / CGFloat(max(days.count, 1))
                        PCPressed(radius: 23, tint: seatHue).frame(width: w).offset(x: w * CGFloat(i))
                    }
                }
            }
            .id(week)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: week)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: days.first(where: \.isSelected)?.date)
        .sensoryFeedback(.selection, trigger: days.first(where: \.isSelected)?.date)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onShift, abs(g.translation.width) > 60, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
            onShift(g.translation.width < 0 ? 1 : -1)
        })
        .onChange(of: week, initial: true) { _, w in lastWeek = w }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Előző hét") { onShift?(-1) }
        .accessibilityAction(named: "Következő hét") { onShift?(1) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func cell(_ day: VKWeekDay, closed: Bool) -> some View {
        Button { onPick(day.date) } label: {
            VStack(spacing: 5) {
                Text(day.letter).font(.system(.caption2, design: .rounded).weight(.semibold))
                    .foregroundStyle(day.isSelected ? hue.text : PC.ink3)
                ZStack {
                    if case .ring(let f) = day.mark {
                        Circle().inset(by: 1.25).stroke(PC.ink3.opacity(0.18), lineWidth: 2.5)
                        Circle().inset(by: 1.25).trim(from: 0, to: max(0.001, min(1, f)))
                            .stroke(hue.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    } else if day.isToday && !day.isSelected {
                        Circle().strokeBorder(hue.strong, lineWidth: 1.5)
                    }
                    Text(day.number).font(PCFont.number(17, .semibold, relativeTo: .body))
                        .foregroundStyle(day.isSelected ? hue.text : closed ? PC.ink3.opacity(0.6) : PC.ink)
                }
                .frame(width: 38, height: 38)
                if hasMark { PCWeekMark(mark: day.mark, hue: hue).frame(width: 7, height: 7) }
                if hasLane { Circle().fill(day.dot ?? .clear).frame(width: 5, height: 5) }
            }
            .padding(.top, 9).padding(.bottom, hasMark || hasLane ? 9 : 5)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(closed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.accessibility)
        .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// A day's small mark under its number.
struct PCWeekMark: View {
    let mark: VKWeekDay.Mark
    let hue: PCHue
    var body: some View {
        switch mark {
        case .none, .ring: Color.clear
        case .done: Circle().fill(hue.strong)
        case .planned: Circle().strokeBorder(hue.strong, lineWidth: 1.5)
        case .missed: Circle().strokeBorder(PC.worse, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
        }
    }
}

// MARK: - Page scaffold

/// A main page: the ground, the one-row header pinned on top (it gains a porcelain shelf once the content runs
/// under it), the scrolling content, and the scroll watcher that folds the bottom navigation. The header never
/// grows a page title, not even on scroll.
public struct PCPage<Header: View, Content: View>: View {
    let tab: PCTab
    var lean: PCLean?
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var under = false

    public init(tab: PCTab, lean: PCLean? = nil, @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.tab = tab; self.lean = lean
        self.header = header(); self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                content
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 6)
            .padding(.bottom, 184)   // room for the floating bar and the Atlas row above it
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // review stills: `-pcScrollY 0.5` opens the page scrolled to that fraction of its content
        .defaultScrollAnchor(UserDefaults.standard.object(forKey: "pcScrollY") == nil ? nil
                             : UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "pcScrollY")))
        #endif
        .safeAreaInset(edge: .top, spacing: 0) {
            header
                .padding(.horizontal, PC.margin - 4)
                .padding(.bottom, 4)
                .background(alignment: .bottom) {
                    PCHeaderShelf(lean: lean ?? tab.lean).opacity(under ? 1 : 0).ignoresSafeArea(edges: .top)
                }
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
            let isUnder = new > 6
            if isUnder != under { withAnimation(reduceMotion ? PCMotion.fade : PCMotion.micro) { under = isUnder } }
            // direction folds or opens the bottom bar; near the top it is always open
            guard let chrome else { return }
            if new <= 24 { if chrome.folded { chrome.folded = false } }
            else if new - old > 6 { if !chrome.folded { chrome.folded = true } }
            else if old - new > 10 { if chrome.folded { chrome.folded = false } }
        }
        .background { PCGround(lean: lean ?? tab.lean) }
        .environment(\.pcSkin, tab.skin)
    }
}

/// The shelf behind the pinned header once content runs under it: the page's own ground, opaque at the top and
/// fading out at the bottom edge, with a faint teal-grey shadow line — no blur, no glass.
struct PCHeaderShelf: View {
    let lean: PCLean
    @Environment(\.pcSkin) private var skin
    var body: some View {
        ZStack {
            skin.ground
            PCOwnWash(skin: skin, weight: lean.weights.cool)
        }
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.78),
                                     .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

// MARK: - Bottom navigation

/// The bottom navigation: the „Kérdezz Atlastól" row above, under it one porcelain tray with the five pages and the „+"
/// (owner, 2026-12-17: one row of seven things was crowded). Folded (the page scrolled down) the tray shrinks into the
/// active page's icon and the Atlas row glides down between it and the „+"; a tap on the icon — or scrolling up — opens
/// it again. One number drives the whole move (`PCNavBarBody.p`), so every piece stays in step and it can turn back
/// mid-way. Reduce Motion: the two states cross-fade.
public struct PCNavBar: View {
    let selected: PCTab
    let folded: Bool
    let onSelect: (PCTab) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selected: PCTab, folded: Bool, onSelect: @escaping (PCTab) -> Void, onUnfold: @escaping () -> Void,
                onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.selected = selected; self.folded = folded; self.onSelect = onSelect; self.onUnfold = onUnfold
        self.onAsk = onAsk; self.onPlus = onPlus
    }

    public var body: some View {
        ZStack {
            if reduceMotion {
                bar.id(folded).transition(.opacity)
            } else {
                bar
            }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.fold, value: folded)
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var bar: some View {
        PCNavBarBody(p: folded ? 1 : 0, folded: folded, selected: selected, reduceMotion: reduceMotion,
                     onSelect: onSelect, onUnfold: onUnfold, onAsk: onAsk, onPlus: onPlus)
    }
}

/// The bar at any point between open (`p` = 0) and folded (`p` = 1). The pieces take their turn on the way: the other
/// pages' icons fade first, the tray closes round the active one while the Atlas row narrows, then the row sinks into
/// the freed place; opening runs the same road back. So nothing ever slides over an icon.
private struct PCNavBarBody: View, Animatable {
    var p: Double
    let folded: Bool
    let selected: PCTab
    let reduceMotion: Bool
    let onSelect: (PCTab) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void

    nonisolated var animatableData: Double {
        get { p }
        set { p = newValue }
    }

    private let height: CGFloat = 60
    private let gap: CGFloat = 8
    private let askHeight: CGFloat = 48
    private let inset: CGFloat = 4

    /// The part of the move between `a` and `b`, eased at both ends.
    private func leg(_ a: Double, _ b: Double) -> CGFloat {
        let t = min(1, max(0, (p - a) / (b - a)))
        return CGFloat(t * t * (3 - 2 * t))
    }
    private func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let close = leg(0, 0.72)      // the tray closes
            let narrow = leg(0.04, 0.8)   // the Atlas row narrows to the gap
            let sink = leg(0.18, 1)       // …and sinks into it
            ZStack(alignment: .bottomLeading) {
                tray(open: w - height - gap, close: close)
                plus.offset(x: w - height)
                ask(height: mix(askHeight, height, sink))
                    .frame(width: mix(w, w - 2 * (height + gap), narrow))
                    .offset(x: mix(0, height + gap, narrow), y: mix(-(height + gap), 0, sink))
            }
            .frame(width: w, height: g.size.height, alignment: .bottomLeading)
        }
        .frame(height: height + gap + askHeight)
    }

    // the five pages; folded: only the active one, as a round button that opens the bar again
    private func tray(open: CGFloat, close: CGFloat) -> some View {
        let width = mix(open, height, close)
        let slot = (open - 2 * inset) / CGFloat(PCTab.allCases.count)
        let index = CGFloat(PCTab.allCases.firstIndex(of: selected) ?? 0)
        let seatWidth = mix(slot, height - 8, close)
        let seatX = mix(inset + slot * index, inset, close)
        let others = 1 - leg(0, 0.34)
        let words = 1 - leg(0, 0.4)
        return ZStack(alignment: .leading) {
            // the chosen page sinks into the tray, in its own hue (from the Zen study, owner 2026-12-17)
            PCPressed(radius: (height - 8) / 2, tint: selected.skin.hue)
                .frame(width: seatWidth, height: height - 8)
                .offset(x: seatX)
            ForEach(Array(PCTab.allCases.enumerated()), id: \.element) { i, t in
                let on = t == selected
                Button {
                    if folded { onUnfold() } else { onSelect(t) }
                } label: {
                    VStack(spacing: 3 * words) {
                        Image(systemName: t.symbol)
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .frame(width: 40, height: 24)
                        Text(t.title).font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .lineLimit(1).fixedSize()
                            .frame(height: 13 * words)
                            .opacity(Double(words))
                    }
                    .foregroundStyle(on ? t.skin.hue.text : PC.ink3)
                    .frame(width: on ? seatWidth : slot, height: height - 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .offset(x: on ? seatX : inset + slot * CGFloat(i))
                .opacity(on ? 1 : Double(others))
                .allowsHitTesting(on || !folded)
                .accessibilityHidden(!on && folded)
                .accessibilityLabel(folded ? "\(t.title), a menü megnyitása" : t.title)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .frame(width: width, height: height, alignment: .leading)
        .clipShape(Capsule())
        .background { PCRaised(radius: height / 2, floating: true) }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: selected)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
    }

    // the Atlas entry: the pearl, „Kérdezz Atlastól" and the microphone
    private func ask(height h: CGFloat) -> some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                PCAtlasMark(size: 26)
                Text("Kérdezz Atlastól").font(.system(.subheadline, design: .rounded).weight(.medium))
                    .foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "mic.fill").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: h)
            .background { PCRaised(radius: height / 2, floating: true) }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Kérdezz Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(PC.onAction)
                .frame(width: height, height: height)
                .background {
                    Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)],
                                                                      startPoint: .top, endPoint: .center), lineWidth: 1))
                        .shadow(color: PC.action.opacity(0.36), radius: 12, x: 0, y: 7)
                }
                .contentShape(Circle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Rögzítés")
    }
}

/// Under the bar, over the page: the content fades into the page's ground so nothing reads through the floating tray.
public struct PCBarFloor: View {
    let skin: PCSkin
    /// The bar is open: the Atlas row stands above the tray, so the floor reaches higher.
    let tall: Bool
    public init(skin: PCSkin = .ma, tall: Bool = false) { self.skin = skin; self.tall = tall }
    public var body: some View {
        LinearGradient(colors: [skin.ground.opacity(0), skin.ground.opacity(0.82), skin.ground.opacity(0.94)],
                       startPoint: .top, endPoint: .init(x: 0.5, y: tall ? 0.5 : 0.7))
            .frame(height: tall ? 180 : 128)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
