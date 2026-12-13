import SwiftUI
import BoopDesign

/// What a tab's bottom bar looks like right now. One per tab: each tab has its own scroll position.
@MainActor @Observable final class KVChrome {
    /// Folded to `[ icon ][ Kérdezd Atlastól ][ + ]` (the page was scrolled down).
    var collapsed = false
}

/// What the five pages share (spec §5): the day they show and the way to the other tabs.
@MainActor @Observable final class KVShell {
    /// The day every page shows: nil = today, else `yyyy-MM-dd`. A page that picks a day writes it; the others
    /// follow where their own rules allow it.
    var day: String?
    /// The tab that was up before the current one (the bar's well slides in from there).
    var previous: VKTab?
}

/// One day of the shared week strip. The page decides what the mark means and says so in `a11y`.
struct KVWeekDay: Identifiable, Equatable {
    enum Mark: Equatable { case none, dot, done, planned, missed, ring(Double) }
    let id: String            // yyyy-MM-dd
    var letter: String
    var number: String
    var isToday: Bool
    var isSelected: Bool
    var isFuture = false
    var mark: Mark = .none
    /// A second lane under the mark (the Edzés strip's sport dot).
    var lane: Color? = nil
    var a11y: String
}

/// What the shared header shows.
struct KVHead: Equatable {
    var tab: VKTab
    /// The big date line: „Vasárnap, december 13.”
    var dateTitle: String
    /// The pinned row's date: „dec. 13.”
    var dateShort: String
    var isToday: Bool
    /// A quiet line over the date (Ma's greeting).
    var eyebrow: String? = nil
    var week: [KVWeekDay]
}

/// Dates of the shared header, Hungarian, Monday first.
enum KVDates {
    static let hu = Locale(identifier: "hu_HU")
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = hu
        c.firstWeekday = 2
        return c
    }

    static func ymd(_ d: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /// „Vasárnap, december 13.”
    static func title(_ d: Date) -> String {
        let weekday = d.formatted(.dateTime.weekday(.wide).locale(hu))
        let day = d.formatted(.dateTime.month(.wide).day().locale(hu))
        return weekday.prefix(1).uppercased(with: hu) + weekday.dropFirst() + ", " + day
    }

    /// „dec. 13.”
    static func short(_ d: Date) -> String { d.formatted(.dateTime.month(.abbreviated).day().locale(hu)) }

    /// The Monday-first week of `selected`, with the page's own mark per day.
    static func week(selected: String, today: String, futureOpen: Bool = false,
                     mark: (String) -> KVWeekDay.Mark = { _ in .none },
                     word: (String, KVWeekDay.Mark) -> String = { _, _ in "" }) -> [KVWeekDay] {
        guard let sel = date(selected) else { return [] }
        let cal = calendar
        let back = (cal.component(.weekday, from: sel) + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -back, to: sel) else { return [] }
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: monday) else { return nil }
            let id = ymd(d)
            let m = mark(id)
            let spoken = d.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(hu))
            let extra = word(id, m)
            return KVWeekDay(id: id, letter: letters[i], number: String(cal.component(.day, from: d)),
                             isToday: id == today, isSelected: id == selected, isFuture: !futureOpen && id > today,
                             mark: m, a11y: [id == today ? "Ma" : nil, spoken, extra.isEmpty ? nil : extra]
                                .compactMap { $0 }.joined(separator: ", "))
        }
    }

    /// The same weekday `weeks` away, never after today.
    static func shift(_ day: String, weeks: Int, today: String) -> String {
        guard let d = date(day), let moved = calendar.date(byAdding: .day, value: 7 * weeks, to: d) else { return day }
        return min(ymd(moved), today)
    }
}

// MARK: The lockup

/// `ATLAS / MA` — the brand and the page title in one line (spec §2, signature 1).
struct KVLockup: View {
    let tab: VKTab

    var body: some View {
        HStack(spacing: 0) {
            Text("ATLAS").font(KVType.wordmark).tracking(4).foregroundStyle(KV.ink2)
            Text("/").font(KVType.wordmark).foregroundStyle(KV.ink3).padding(.horizontal, 8)
            Text(tab.title.uppercased(with: KVDates.hu)).font(.kv(12.5, .bold, relativeTo: .caption)).tracking(3)
                .foregroundStyle(tab.kvHue.ink)
                .contentTransition(.opacity)
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ATLAS, \(tab.title)")
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: The week strip

/// The one week strip of all five pages: seven days, the page's own marks, a swipe to the next or previous week.
struct KVWeekStrip: View {
    let days: [KVWeekDay]
    var hue: KVHue
    let onPick: (String) -> Void
    var onWeek: ((Int) -> Void)? = nil
    @Namespace private var ns
    @State private var lastKey = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var key: String { days.first?.id ?? "" }
    private var hasLane: Bool { days.contains { $0.lane != nil } }
    private var hasMark: Bool { days.contains { $0.mark != .none } }

    var body: some View {
        let forward = key >= lastKey
        ZStack {
            HStack(spacing: 0) { ForEach(days) { cell($0) } }
                .id(key)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .animation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion), value: key)
        .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: days.first { $0.isSelected }?.id)
        .clipped()
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onWeek, abs(g.translation.width) > 50, abs(g.translation.width) > abs(g.translation.height) else { return }
            onWeek(g.translation.width > 0 ? -1 : 1)
        })
        .sensoryFeedback(.selection, trigger: days.first { $0.isSelected }?.id)
        .onChange(of: key, initial: true) { _, k in lastKey = k }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Előző hét") { onWeek?(-1) }
        .accessibilityAction(named: "Következő hét") { onWeek?(1) }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func cell(_ d: KVWeekDay) -> some View {
        Button { onPick(d.id) } label: {
            VStack(spacing: 6) {
                Text(d.letter).font(KVType.label).tracking(0.6)
                    .foregroundStyle(d.isSelected ? hue.ink : KV.ink3)
                ZStack {
                    if d.isSelected {
                        Circle().fill(hue.strong).matchedGeometryEffect(id: "day", in: ns)
                            .shadow(color: KV.liftShade, radius: 5, x: 2, y: 3)
                    } else if d.isToday {
                        Circle().strokeBorder(hue.strong, lineWidth: 1.5)
                    }
                    if case .ring(let f) = d.mark, !d.isSelected {
                        Circle().stroke(KV.well, lineWidth: 3)
                        Circle().trim(from: 0, to: max(0.001, min(1, f)))
                            .stroke(hue.strong, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    Text(d.number).font(KVType.numS)
                        .foregroundStyle(d.isSelected ? hue.onStrong : (d.isFuture ? KV.ink3.opacity(0.55) : KV.ink))
                }
                .frame(width: 38, height: 38)
                if hasMark { mark(d).frame(width: 8, height: 8) }
                if hasLane { Circle().fill(d.lane ?? .clear).frame(width: 5, height: 5) }
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .contentShape(.rect)
        }
        .buttonStyle(.kvPress)
        .disabled(d.isFuture)
        .accessibilityLabel(d.a11y)
        .accessibilityAddTraits(d.isSelected ? .isSelected : [])
    }

    @ViewBuilder private func mark(_ d: KVWeekDay) -> some View {
        switch d.mark {
        case .none, .ring: Color.clear
        case .dot: Circle().fill(hue.soft).padding(1.5)
        case .done: Circle().fill(hue.strong)
        case .planned: Circle().strokeBorder(hue.strong, lineWidth: 1.5)
        case .missed: Circle().strokeBorder(KVHue.brick.strong, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
        }
    }
}

extension KVHue {
    /// Text on the hue's `strong` fill.
    var onStrong: Color {
        self == .sage ? KV.onSage : Color.vk(Color(hex: 0x121612), light: Color(hex: 0x1F2622))
    }
}

// MARK: The page frame

/// The frame of a main page: the scroll view, the shared large header on top of the content, the pinned short
/// header once the page is scrolled, the room for the bottom bar — and it tells the bar when to fold.
struct KVPage<Trailing: View, Content: View>: View {
    let head: KVHead
    let onPickDay: (String) -> Void
    var onWeek: ((Int) -> Void)? = nil
    let onCalendar: () -> Void
    var onToday: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    @Environment(KVChrome.self) private var chrome: KVChrome?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinned = false
    @State private var track = Track()

    private struct Sample: Equatable { var y: CGFloat; var room: CGFloat }
    private final class Track { var anchor: CGFloat = 0; var down = true }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                large
                content()
            }
            .padding(.bottom, KV.barClearance)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Sample.self) { g in
            Sample(y: g.contentOffset.y + g.contentInsets.top, room: g.contentSize.height - g.containerSize.height)
        } action: { old, new in scrolled(old, new) }
        .overlay(alignment: .top) {
            if pinned {
                pinnedRow.transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .kvGround()
    }

    /// Folds the bar after a real scroll down, opens it after a real scroll up; a bounce at either end does nothing.
    private func scrolled(_ old: Sample, _ new: Sample) {
        let wantPinned = new.y > 96
        if wantPinned != pinned {
            withAnimation(KVMotion.pick(KVMotion.component, reduce: reduceMotion)) { pinned = wantPinned }
        }
        guard let chrome, new.room > 80 else { return }
        if new.y <= 12 { fold(false, chrome); track.anchor = new.y; return }
        if new.y >= new.room - 2 { return }
        let goingDown = new.y > old.y
        if goingDown != track.down { track.down = goingDown; track.anchor = old.y }
        if goingDown, new.y - track.anchor > 28 { fold(true, chrome) }
        if !goingDown, track.anchor - new.y > 28 { fold(false, chrome) }
    }

    private func fold(_ on: Bool, _ chrome: KVChrome) {
        guard chrome.collapsed != on else { return }
        withAnimation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion)) { chrome.collapsed = on }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                KVLockup(tab: head.tab)
                Spacer(minLength: 8)
                trailing()
            }
            .frame(minHeight: 44)

            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Button(action: onCalendar) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let eyebrow = head.eyebrow {
                            Text(eyebrow).font(KVType.callout).foregroundStyle(KV.ink2)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(head.dateTitle).font(KVType.title).foregroundStyle(KV.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .contentTransition(.opacity)
                            Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(head.tab.kvHue.ink)
                        }
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.kvPress)
                .accessibilityLabel((head.isToday ? "Ma, " : "") + head.dateTitle)
                .accessibilityHint("Naptár: másik nap választása.")
                Spacer(minLength: 4)
                if !head.isToday, let onToday {
                    KVChip(text: "Ma", hue: head.tab.kvHue, symbol: "arrow.uturn.backward", action: onToday)
                        .accessibilityLabel("Vissza a mai napra")
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(KVMotion.pick(KVMotion.component, reduce: reduceMotion), value: head.isToday)

            KVWeekStrip(days: head.week, hue: head.tab.kvHue, onPick: onPickDay, onWeek: onWeek)
        }
        .padding(.horizontal, KV.margin)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var pinnedRow: some View {
        HStack(spacing: 10) {
            KVLockup(tab: head.tab)
            Spacer(minLength: 8)
            Button(action: onCalendar) {
                HStack(spacing: 6) {
                    Text(head.isToday ? "Ma · \(head.dateShort)" : head.dateShort).font(KVType.callout)
                        .foregroundStyle(KV.ink2)
                    Image(systemName: "calendar").font(.system(size: 13, weight: .regular))
                        .foregroundStyle(head.tab.kvHue.ink)
                }
                .padding(.horizontal, 12).frame(minHeight: 34)
                .background { KVRaisedShape(radius: 17, lift: 0.4) }
                .frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityLabel("Naptár, \(head.dateShort)")
        }
        .padding(.horizontal, KV.margin)
        .frame(height: 48)
        .background {
            KV.ground.opacity(0.94).ignoresSafeArea(edges: .top)
                .overlay(alignment: .bottom) { KVHair() }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

extension KVPage where Trailing == EmptyView {
    init(head: KVHead, onPickDay: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil,
         onCalendar: @escaping () -> Void, onToday: (() -> Void)? = nil,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(head: head, onPickDay: onPickDay, onWeek: onWeek, onCalendar: onCalendar, onToday: onToday,
                  trailing: { EmptyView() }, content: content)
    }
}

// MARK: The shared day

/// Keeps a page's own selected day in step with the day the five pages share (`KVShell.day`): when the page comes
/// up and the shared day differs from its own, the page's own pick runs with it. The page writes the shared day
/// itself in its pick (`shell.day = picked == today ? nil : picked`).
private struct KVFollowDay: ViewModifier {
    @Environment(KVShell.self) private var shell: KVShell?
    /// The page's own day: nil = today.
    let mine: String?
    let apply: (String?) -> Void

    func body(content: Content) -> some View {
        content.onAppear {
            guard let shell, shell.day != mine else { return }
            apply(shell.day)
        }
    }
}

extension View {
    /// `mine` = the page's own selected day (nil = today); `apply` = the page's own pick (nil = back to today).
    func kvFollowDay(mine: String?, apply: @escaping (String?) -> Void) -> some View {
        modifier(KVFollowDay(mine: mine, apply: apply))
    }
}
