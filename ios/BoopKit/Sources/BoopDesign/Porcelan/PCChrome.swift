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
    /// The pages on screen with their own foot of buttons (`pcOwnFoot`): the bar steps aside while there is one.
    public var footed: Set<UUID> = []
    /// The selected day, shared by all five pages; nil = today (so midnight never strands a page on yesterday).
    public var day: Date?
    public init() {}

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
/// day's short date and a small „Ma" button returns to today; a page may add one control of its own. The bell (every
/// page) and the credit counter (Ma, Napló) come from the shell through the environment (`pcBell`, `pcCredit`).
public struct PCHeader<Control: View>: View {
    let isToday: Bool
    /// The shown day; its short date is written in the calendar button when it is not today.
    let day: Date?
    let onCalendar: () -> Void
    let onSettings: () -> Void
    let onToday: () -> Void
    @ViewBuilder var control: Control
    @Environment(\.pcSkin) private var skin
    /// The shell's doors (A2, `mezo-r36n9.421.4`): the bell on every main page, the credit counter where the shell
    /// hands it in (Ma and Napló). A page never passes them: the header reads them, so every page has them.
    @Environment(\.pcBell) private var bell
    @Environment(\.pcCredit) private var credit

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
            row(dated: false, compact: true)   // the bell and the credit counter on the smallest phone
        }
        .frame(height: 50)
        .animation(PCMotion.component, value: isToday)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func row(dated: Bool, compact: Bool = false) -> some View {
        HStack(spacing: compact ? 4 : 8) {
            PCWordmark(compact: compact)
            Spacer(minLength: 6)
            if !isToday {
                Button(action: onToday) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward").font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
                        // the narrowest row keeps the arrow only; VoiceOver still hears „Vissza a mai napra"
                        if !compact { Text("Ma").font(.system(.subheadline, design: .rounded).weight(.semibold)).fixedSize() }
                    }
                    .foregroundStyle(skin.hue.text).padding(.horizontal, compact ? 0 : 12).frame(minWidth: 36).frame(height: 36)
                    .background { PCRaised(radius: 18) }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Vissza a mai napra")
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
            calendarButton(dated: dated)
            control
            if let credit { PCCreditCounter(tenths: credit.tenths, action: credit.open) }
            if let bell { PCBellButton(count: bell.count, action: bell.open) }
            PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular, action: onSettings)
        }
    }

    /// Today: a round button. Another day: the button carries that day's short date.
    private func calendarButton(dated: Bool) -> some View {
        let text = isToday || !dated ? nil : day.map(Self.short)
        return Button(action: onCalendar) {
            HStack(spacing: 7) {
                PCSymbol("calendar", size: 16, weight: .regular)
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

// MARK: - The header's doors: the bell and the credit counter (A2, mezo-r36n9.421.4)

/// The bell a main page's header shows (`mezo-r36n9.460`): how many to-dos wait on him, and the opener of its sheet.
public struct PCHeaderBell: Sendable {
    public let count: Int
    public let open: @MainActor @Sendable () -> Void
    public init(count: Int, open: @escaping @MainActor @Sendable () -> Void) { self.count = count; self.open = open }
}

/// The credit counter a main page's header shows (`mezo-r36n9.458`): the balance in tenths, and the door to Keretem.
public struct PCHeaderCredit: Sendable {
    public let tenths: Int
    public let open: @MainActor @Sendable () -> Void
    public init(tenths: Int, open: @escaping @MainActor @Sendable () -> Void) { self.tenths = tenths; self.open = open }
}

private struct PCBellKey: EnvironmentKey { static let defaultValue: PCHeaderBell? = nil }
private struct PCCreditKey: EnvironmentKey { static let defaultValue: PCHeaderCredit? = nil }
public extension EnvironmentValues {
    /// Set by the shell for every main page; nil = no bell in the header.
    var pcBell: PCHeaderBell? {
        get { self[PCBellKey.self] }
        set { self[PCBellKey.self] = newValue }
    }
    /// Set by the shell for the pages that show the balance (Ma, Napló); nil = no counter.
    var pcCredit: PCHeaderCredit? {
        get { self[PCCreditKey.self] }
        set { self[PCCreditKey.self] = newValue }
    }
}

/// The bell: a raised round button with the clay bell, the count of to-dos in a small capsule in the page's hue. The
/// count is the button's spoken value; the drawn number is hidden so it is not said twice.
public struct PCBellButton: View {
    let count: Int
    let action: @MainActor @Sendable () -> Void
    @Environment(\.pcSkin) private var skin
    public init(count: Int, action: @escaping @MainActor @Sendable () -> Void) { self.count = count; self.action = action }

    public var body: some View {
        Button { action() } label: {
            PCSymbol("bell", size: 16, weight: .regular).foregroundStyle(PC.ink)
                .frame(width: 40, height: 40)
                .background { PCRaised(radius: 20) }
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text(count > 9 ? "9+" : "\(count)")
                            .font(.system(.caption2, design: .rounded).weight(.bold)).monospacedDigit()
                            .foregroundStyle(PC.tile)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(skin.hue.text))
                            .offset(x: 4, y: -3)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Értesítések")
        .accessibilityValue(count == 0 ? "nincs teendő" : "\(count) teendő")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The credit counter: a raised capsule with the credit mark and the balance („41,2"). A gain climbs a tenth at a time
/// with a short glow, as on the old head (`VKCreditCounter`); a loss, Reduce Motion or `still` just changes.
public struct PCCreditCounter: View {
    let tenths: Int
    var still: Bool
    let action: @MainActor @Sendable () -> Void
    @State private var shown: Int?
    @State private var glow = 0.0
    @State private var rolling: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(tenths: Int, still: Bool = false, action: @escaping @MainActor @Sendable () -> Void) {
        self.tenths = tenths; self.still = still; self.action = action
    }

    private var calm: Bool { still || reduceMotion }

    public var body: some View {
        Button { action() } label: {
            HStack(spacing: 6) {
                VKCreditGlyph(color: PC.ink, size: 15, glow: glow)
                Text(VKCreditCounter.text(shown ?? tenths))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                    .contentTransition(calm ? .opacity : .numericText(value: Double(shown ?? tenths)))
                    .foregroundStyle(PC.ink)
                    .lineLimit(1).fixedSize()
            }
            .padding(.leading, 11).padding(.trailing, 13)
            .frame(minHeight: 40)
            .background { PCRaised(radius: 20) }
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kredit: \(VKCreditCounter.text(tenths))")
        .accessibilityHint("Megnyitja a Keretemet")
        .accessibilityAddTraits(.isButton)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear { if shown == nil { shown = tenths } }
        .onChange(of: tenths) { old, new in roll(from: shown ?? old, to: new) }
        .onDisappear { rolling?.cancel() }
    }

    private func roll(from: Int, to: Int) {
        rolling?.cancel()
        if calm || to < from {
            withAnimation(PCMotion.component) { shown = to }
            return
        }
        let interval = min(0.22, max(0.07, 3.0 / Double(to - from)))
        rolling = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.5)) { glow = 1 }
            var v = from
            while v < to {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { return }
                v += 1
                withAnimation(.smooth(duration: interval * 0.95)) { shown = v }
            }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.easeInOut(duration: 1.1)) { glow = 0 }
        }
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

// MARK: - Page scaffold

/// A main page: the ground, the one-row header pinned on top (it gains a porcelain shelf once the content runs
/// under it), the scrolling content, and the scroll watcher that folds the bottom navigation. The header never
/// grows a page title, not even on scroll.
public struct PCPage<Header: View, Content: View>: View {
    let tab: PCTab
    var lean: PCLean?
    /// How far the content scrolls before the header gains its shelf: a page that opens with a full-width photo behind
    /// the header waits until the photo is gone.
    var shelfAfter: CGFloat
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var under = false

    public init(tab: PCTab, lean: PCLean? = nil, shelfAfter: CGFloat = 6, @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.tab = tab; self.lean = lean; self.shelfAfter = shelfAfter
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
                .environment(\.pcGlassFloat, true)
                .padding(.bottom, 4)
                .background(alignment: .bottom) {
                    PCHeaderShelf(lean: lean ?? tab.lean).opacity(under ? 1 : 0).ignoresSafeArea(edges: .top)
                }
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
            let isUnder = new > shelfAfter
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
            // in glass the shelf is frosted: what runs under the header blurs away instead of reading through the wordmark
            if PCGlass.floats {
                Rectangle().fill(.ultraThinMaterial)
                skin.ground.opacity(0.62)
            } else {
                skin.ground
            }
            PCOwnWash(skin: skin, weight: lean.weights.cool * (PCGlass.floats ? 0.5 : 1))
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
                        PCSymbol(t.symbol, size: 18, quiet: !on)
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

    // the Atlas entry: the mark, „Kérdezz Atlastól" and the microphone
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
                    if PCGlass.floats { PCGlassFloat(radius: height / 2, tint: PC.action.opacity(0.85)) } else {
                    Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)],
                                                                      startPoint: .top, endPoint: .center), lineWidth: 1))
                        .shadow(color: PC.action.opacity(0.36), radius: 12, x: 0, y: 7)
                    }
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
        LinearGradient(colors: [skin.ground.opacity(0), skin.ground.opacity(PCGlass.floats ? 0.42 : 0.82), skin.ground.opacity(PCGlass.floats ? 0.74 : 0.94)],
                       startPoint: .top, endPoint: .init(x: 0.5, y: tall ? 0.5 : 0.7))
            .frame(height: tall ? 180 : 128)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
