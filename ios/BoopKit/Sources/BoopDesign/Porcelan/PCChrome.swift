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
        case .ma: .balanced
        case .etel: .warm
        case .naplo: .pale
        case .edzes: .warm
        case .test: .cool
        }
    }
    public var index: Int { PCTab.allCases.firstIndex(of: self) ?? 0 }
}

/// What the pages tell the frame: whether the bar is folded, and the one day the whole app looks at.
@MainActor @Observable
public final class PCChromeState {
    /// The bottom bar is folded into the active tab's icon and the „Kérdezd Atlastól" field.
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

/// The one header of ATLAS: the wordmark, the page's name, the selected date, the calendar and the account —
/// the same on all five pages. A page may add one control of its own on the right.
public struct PCHeader<Control: View>: View {
    let page: String
    let dateLine: String
    let isToday: Bool
    let onCalendar: () -> Void
    let onAccount: () -> Void
    let onToday: () -> Void
    @ViewBuilder var control: Control

    public init(page: String, dateLine: String, isToday: Bool, onCalendar: @escaping () -> Void,
                onAccount: @escaping () -> Void, onToday: @escaping () -> Void, @ViewBuilder control: () -> Control) {
        self.page = page; self.dateLine = dateLine; self.isToday = isToday
        self.onCalendar = onCalendar; self.onAccount = onAccount; self.onToday = onToday; self.control = control()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PCWordmark()
                Spacer(minLength: 8)
                control
                PCRoundButton("calendar", label: "Naptár", action: onCalendar)
                PCRoundButton("person.fill", label: "Fiók", action: onAccount)
            }
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text(page).font(PCFont.page).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(dateLine).font(.system(.subheadline, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .contentTransition(.opacity)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            if !isToday {
                Button(action: onToday) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold)).accessibilityHidden(true)
                        Text("Vissza a mai napra").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(PC.actionText).padding(.horizontal, 14).frame(minHeight: 36)
                    .background(Capsule().fill(PC.actionSoft))
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

public extension PCHeader where Control == EmptyView {
    init(page: String, dateLine: String, isToday: Bool, onCalendar: @escaping () -> Void,
         onAccount: @escaping () -> Void, onToday: @escaping () -> Void) {
        self.init(page: page, dateLine: dateLine, isToday: isToday, onCalendar: onCalendar, onAccount: onAccount,
                  onToday: onToday) { EmptyView() }
    }
}

/// „ATLAS" — the wordmark with the Atlas mark, always on screen.
public struct PCWordmark: View {
    var compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public var body: some View {
        HStack(spacing: 8) {
            PCAtlasMark(size: compact ? 16 : 20)
            Text("ATLAS").font(PCFont.display(compact ? 12 : 14, .semibold, relativeTo: .footnote)).tracking(compact ? 3 : 4)
                .foregroundStyle(PC.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

// MARK: - Week strip

/// The shared week strip: seven days on a pressed-in rail, the selected one a raised porcelain bead. It reads the
/// kit's `VKWeekDay`, so every page keeps the marks it already computes.
public struct PCWeekStrip: View {
    let days: [VKWeekDay]
    let hue: PCHue
    let onPick: (String) -> Void
    /// A horizontal drag past the threshold asks for the week before (-1) or after (+1).
    var onShift: ((Int) -> Void)?
    @Namespace private var bead
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(days: [VKWeekDay], hue: PCHue = .action, onPick: @escaping (String) -> Void, onShift: ((Int) -> Void)? = nil) {
        self.days = days; self.hue = hue; self.onPick = onPick; self.onShift = onShift
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: {
                    VStack(spacing: 5) {
                        Text(day.letter).font(.system(.caption2, design: .rounded).weight(.semibold))
                            .foregroundStyle(day.isSelected ? PC.actionText : PC.ink3)
                        Text(day.number).font(PCFont.number(17, .semibold, relativeTo: .body))
                            .foregroundStyle(day.isSelected ? PC.ink : PC.ink2)
                        PCWeekMark(mark: day.mark, isToday: day.isToday, hue: hue, dot: day.dot)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if day.isSelected {
                            PCRaised(radius: 18).matchedGeometryEffect(id: "bead", in: bead)
                        }
                    }
                    .overlay(alignment: .top) {
                        if day.isToday && !day.isSelected {
                            Circle().fill(PC.action).frame(width: 5, height: 5).offset(y: 2)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.accessibility)
                .accessibilityAddTraits(day.isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(4)
        .background { PCPressed(radius: 22) }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: days.first(where: \.isSelected)?.date)
        .sensoryFeedback(.selection, trigger: days.first(where: \.isSelected)?.date)
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onShift, abs(g.translation.width) > 60, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
            onShift(g.translation.width < 0 ? 1 : -1)
        })
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A day's mark on the Porcelán strip.
struct PCWeekMark: View {
    let mark: VKWeekDay.Mark
    let isToday: Bool
    let hue: PCHue
    let dot: Color?
    private let size: CGFloat = 18
    var body: some View {
        ZStack {
            switch mark {
            case .done:
                Circle().fill(hue.strong)
                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(PC.onAction)
            case .planned:
                Circle().strokeBorder(hue.strong.opacity(isToday ? 1 : 0.6), lineWidth: 2)
            case .missed:
                Circle().strokeBorder(PC.worse.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5]))
            case .none:
                Circle().fill(PC.ink3.opacity(0.28)).frame(width: 5, height: 5)
            case .ring(let f):
                Circle().stroke(PC.ink3.opacity(0.2), lineWidth: 2.5)
                Circle().trim(from: 0, to: max(0, min(1, f)))
                    .stroke(hue.strong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if let dot { Circle().fill(dot).frame(width: 6, height: 6).offset(x: 3, y: 3) }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Page scaffold

/// A main page: the ground, the scrolling content under the shared header, a compact bar that appears once the
/// header has scrolled away, and the scroll watcher that folds the bottom navigation.
public struct PCPage<Header: View, Content: View>: View {
    let tab: PCTab
    var lean: PCLean?
    let dateLine: String
    let onCalendar: () -> Void
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var condensed = false

    public init(tab: PCTab, lean: PCLean? = nil, dateLine: String, onCalendar: @escaping () -> Void,
                @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.tab = tab; self.lean = lean; self.dateLine = dateLine; self.onCalendar = onCalendar
        self.header = header(); self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                header
                content
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 8)
            .padding(.bottom, 132)   // room for the floating bar
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
            // the header has gone: show the compact bar
            let gone = new > 96
            if gone != condensed { withAnimation(reduceMotion ? PCMotion.fade : PCMotion.component) { condensed = gone } }
            // direction folds or opens the bottom bar; near the top it is always open
            guard let chrome else { return }
            if new <= 24 { if chrome.folded { chrome.folded = false } }
            else if new - old > 6 { if !chrome.folded { chrome.folded = true } }
            else if old - new > 10 { if chrome.folded { chrome.folded = false } }
        }
        .background { PCGround(lean: lean ?? tab.lean) }
        .overlay(alignment: .top) {
            if condensed {
                PCCompactBar(page: tab.title, dateLine: dateLine, onCalendar: onCalendar)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

/// The condensed header: wordmark · page · date, and the calendar — pinned once the large header is gone.
struct PCCompactBar: View {
    let page: String
    let dateLine: String
    let onCalendar: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            PCWordmark(compact: true)
            Rectangle().fill(PC.hairline).frame(width: 1, height: 16).accessibilityHidden(true)
            Text(page).font(PCFont.display(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink).lineLimit(1)
            Text(dateLine).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Button(action: onCalendar) {
                Image(systemName: "calendar").font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(PC.ink).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityLabel("Naptár")
        }
        .padding(.leading, 16).padding(.trailing, 6)
        .frame(height: 48)
        .background { PCRaised(radius: 24, floating: true) }
        .padding(.horizontal, 12).padding(.top, 2)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - Bottom navigation

/// The bottom navigation: one porcelain tray with the five pages, the Atlas entry and the „+". Folded (the page
/// scrolled down) the tray shrinks into the active page's icon and the Atlas entry stretches into
/// „Kérdezd Atlastól"; a tap on the icon — or scrolling up — opens it again. One spring, turnable mid-way.
public struct PCNavBar: View {
    let selected: PCTab
    let folded: Bool
    let onSelect: (PCTab) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var seat

    public init(selected: PCTab, folded: Bool, onSelect: @escaping (PCTab) -> Void, onUnfold: @escaping () -> Void,
                onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.selected = selected; self.folded = folded; self.onSelect = onSelect; self.onUnfold = onUnfold
        self.onAsk = onAsk; self.onPlus = onPlus
    }

    private let height: CGFloat = 60

    public var body: some View {
        HStack(spacing: 8) {
            tray
            ask
            plus
        }
        .padding(.horizontal, 12)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: folded)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: selected)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // the five pages; folded: only the active one, as a round button that opens the bar again
    private var tray: some View {
        HStack(spacing: 0) {
            ForEach(PCTab.allCases) { t in
                if !folded || t == selected {
                    Button {
                        if folded { onUnfold() } else { onSelect(t) }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: t.symbol)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .foregroundStyle(t == selected ? PC.actionText : PC.ink3)
                                .frame(width: 40, height: 30)
                                .background {
                                    if t == selected {
                                        Capsule().fill(PC.actionSoft).matchedGeometryEffect(id: "seat", in: seat)
                                    }
                                }
                            if !folded {
                                Text(t.title).font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(t == selected ? PC.ink : PC.ink3)
                                    .lineLimit(1).fixedSize()
                                    .transition(.opacity)
                            }
                        }
                        .frame(maxWidth: folded ? nil : .infinity, minHeight: height)
                        .frame(width: folded ? height : nil)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress(tick: false))
                    .accessibilityLabel(folded ? "\(t.title), a menü megnyitása" : t.title)
                    .accessibilityAddTraits(t == selected ? [.isButton, .isSelected] : .isButton)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.5)))
                }
            }
        }
        .padding(.horizontal, folded ? 0 : 4)
        .frame(maxWidth: folded ? height : .infinity)
        .frame(height: height)
        .background { PCRaised(radius: height / 2, floating: true) }
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
    }

    // the Atlas entry: a pearl; folded, the „Kérdezd Atlastól" field with the microphone
    private var ask: some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                PCAtlasMark(size: 30)
                if folded {
                    Text("Kérdezd Atlastól").font(.system(.subheadline, design: .rounded).weight(.medium))
                        .foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        .transition(.opacity)
                    Spacer(minLength: 0)
                    Image(systemName: "mic.fill").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PC.ink3).transition(.opacity).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, folded ? 14 : 0)
            .frame(maxWidth: folded ? .infinity : height)
            .frame(width: folded ? nil : height, height: height)
            .background { PCRaised(radius: height / 2, floating: true) }
            .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("Kérdezd Atlastól")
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

/// Under the bar, over the page: the content fades into the ground so nothing reads through the floating tray.
public struct PCBarFloor: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [PC.ground.opacity(0), PC.ground.opacity(0.88), PC.ground.opacity(0.96)],
                       startPoint: .top, endPoint: .init(x: 0.5, y: 0.7))
            .frame(height: 128)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
