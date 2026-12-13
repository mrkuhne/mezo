import SwiftUI

/// One day on the shared week strip. The page decides what its mark means (a check-in, a weigh-in, a session, a
/// food score); the strip only draws it.
public struct CKWeekDay: Identifiable, Equatable, Sendable {
    public let date: String          // yyyy-MM-dd
    public let letter: String
    public let number: String
    public let isToday: Bool
    public let isSelected: Bool
    public let enabled: Bool
    public let mark: CKNode.State
    /// A second, small mark above the first (a sport day next to a gym day).
    public let dot: Bool
    /// A share (0…1) drawn as a ring instead of a node (the food score of that day).
    public let ring: Double?
    public let accessibility: String
    public var id: String { date }

    public init(date: String, letter: String, number: String, isToday: Bool, isSelected: Bool, enabled: Bool = true,
                mark: CKNode.State = .none, dot: Bool = false, ring: Double? = nil, accessibility: String) {
        self.date = date; self.letter = letter; self.number = number; self.isToday = isToday
        self.isSelected = isSelected; self.enabled = enabled; self.mark = mark; self.dot = dot; self.ring = ring
        self.accessibility = accessibility
    }
}

/// A contextual control in the header's corner.
public struct CKHeaderAction: Identifiable {
    public let id: String
    let symbol: String
    let label: String
    let action: () -> Void
    public init(_ symbol: String, label: String, action: @escaping () -> Void) {
        self.id = label; self.symbol = symbol; self.label = label; self.action = action
    }
}

/// **The header** — the same on all five pages: the ATLAS wordmark, the page's name, the selected date (it opens the
/// one calendar), the one week strip, and at most two contextual controls. Only the marks and the controls differ.
public struct CKHeader: View {
    let page: String
    let dateLine: String
    let days: [CKWeekDay]
    let hue: Color
    let onCalendar: () -> Void
    let onPick: (String) -> Void
    let onWeek: ((Int) -> Void)?
    let onToday: (() -> Void)?
    let actions: [CKHeaderAction]
    @State private var direction = 1
    @Namespace private var lens
    @Environment(\.accessibilityReduceMotion) private var reduce

    /// - Parameters:
    ///   - onWeek: steps the strip a week back (−1) or forward (+1); nil = the strip does not page.
    ///   - onToday: shown as „Vissza a mára" when the selected day is not today; nil hides it.
    public init(page: String, dateLine: String, days: [CKWeekDay], hue: Color, onCalendar: @escaping () -> Void,
                onPick: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil, onToday: (() -> Void)? = nil,
                actions: [CKHeaderAction] = []) {
        self.page = page; self.dateLine = dateLine; self.days = days; self.hue = hue
        self.onCalendar = onCalendar; self.onPick = onPick; self.onWeek = onWeek; self.onToday = onToday
        self.actions = actions
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                CKWordmark()
                Spacer(minLength: 8)
                ForEach(actions) { a in CKIconButton(a.symbol, label: a.label, action: a.action) }
            }
            .frame(minHeight: CK.hit)

            Text(page)
                .font(.ckDisplay(40, .light, relativeTo: .largeTitle))
                .foregroundStyle(CK.ink)
                .accessibilityAddTraits(.isHeader)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .padding(.top, 6)

            HStack(spacing: 10) {
                Button(action: onCalendar) {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar").font(.footnote)
                        Text(dateLine).font(.subheadline).lineLimit(1).minimumScaleFactor(0.8)
                            .contentTransition(.opacity)
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(CK.ink2)
                    .frame(minHeight: CK.hit)
                    .contentShape(.rect)
                }
                .buttonStyle(CKPressStyle())
                .accessibilityLabel("Dátum: \(dateLine)")
                .accessibilityHint("Megnyitja a naptárat")
                Spacer(minLength: 0)
                if let onToday {
                    Button("Vissza a mára", action: onToday)
                        .buttonStyle(CKSecondaryButtonStyle(compact: true))
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(CK.motion(CK.component, reduce: reduce), value: onToday == nil)

            if !days.isEmpty {
                strip.padding(.top, 6)
            }
        }
        .padding(.horizontal, CK.margin)
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: { cell(day) }
                    .buttonStyle(CKPressStyle())
                    .disabled(!day.enabled)
                    .accessibilityLabel(day.accessibility)
                    .accessibilityAddTraits(day.isSelected ? [.isSelected] : [])
            }
        }
        .background(alignment: .bottom) {
            // the week's line: the marks are stations on it
            Rectangle().fill(CK.hairline).frame(height: 1).padding(.horizontal, 22).padding(.bottom, 14)
        }
        .id(days.first?.date)
        .transition(reduce ? .opacity : .asymmetric(
            insertion: .move(edge: direction > 0 ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: direction > 0 ? .leading : .trailing).combined(with: .opacity)))
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard let onWeek, abs(v.translation.width) > abs(v.translation.height) * 1.6, abs(v.translation.width) > 44 else { return }
            direction = v.translation.width < 0 ? 1 : -1
            withAnimation(CK.motion(CK.navigation, reduce: reduce)) { onWeek(direction) }
        })
        .animation(CK.motion(CK.component, reduce: reduce), value: days.first(where: \.isSelected)?.date)
        .sensoryFeedback(.selection, trigger: days.first(where: \.isSelected)?.date)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A hét napjai")
        .accessibilityAdjustableAction { d in
            guard let onWeek else { return }
            direction = d == .increment ? 1 : -1
            onWeek(direction)
        }
    }

    private func cell(_ day: CKWeekDay) -> some View {
        VStack(spacing: 5) {
            Text(day.letter).font(.ckFixed(11, .medium)).foregroundStyle(day.isSelected ? CK.ink2 : CK.ink3)
            Text(day.number)
                .font(.ckFixed(18, day.isSelected ? .medium : .regular))
                .foregroundStyle(!day.enabled ? CK.ink3.opacity(0.6) : day.isSelected ? CK.ink : day.isToday ? CK.cyan : CK.ink2)
            ZStack {
                if let ring = day.ring {
                    CKOrbit(value: ring, hue: hue, line: 2.2).frame(width: 18, height: 18)
                } else {
                    CKNode(day.mark, hue: hue, size: 11)
                }
                if day.dot { Circle().fill(CK.sky).frame(width: 4, height: 4).offset(x: 9, y: -7) }
            }
            .frame(height: 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background {
            if day.isSelected {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(CK.panel)
                    .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(CK.light.opacity(0.8), lineWidth: 1) }
                    .shadow(color: CK.cyan.opacity(0.22), radius: 10)
                    .padding(.horizontal, 3)
                    .matchedGeometryEffect(id: "lens", in: lens)
            }
        }
        .contentShape(.rect)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The wordmark: the Atlas star and the name, letterspaced. Always visible on a main page.
public struct CKWordmark: View {
    public init() {}
    public var body: some View {
        HStack(spacing: 8) {
            CKAtlasMark(size: 15)
            Text("ATLAS").font(.ckFixed(14, .medium)).tracking(5).foregroundStyle(CK.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}

/// The compact strip that stands in once the header has scrolled away: `ATLAS · page · date`. A tap opens the calendar.
public struct CKCompactHeader: View {
    let page: String
    let dateLine: String
    let onTap: () -> Void
    public init(page: String, dateLine: String, onTap: @escaping () -> Void) {
        self.page = page; self.dateLine = dateLine; self.onTap = onTap
    }
    public var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                CKAtlasMark(size: 13)
                Text("ATLAS").font(.ckFixed(12, .medium)).tracking(3.5).foregroundStyle(CK.ink)
                Circle().fill(CK.ink3).frame(width: 3, height: 3)
                Text(page).font(.ckFixed(14, .medium)).foregroundStyle(CK.ink)
                Circle().fill(CK.ink3).frame(width: 3, height: 3)
                Text(dateLine).font(.ckFixed(13)).foregroundStyle(CK.ink2).lineLimit(1)
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .ckChrome(in: Capsule())
            .contentShape(.capsule)
        }
        .buttonStyle(CKPressStyle())
        .accessibilityLabel("Atlas, \(page), \(dateLine)")
        .accessibilityHint("Megnyitja a naptárat")
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// A main page's frame: the sky, the scroll view that reports to the chrome, the header on top of the content, and
/// the compact strip once the header is gone. Every main page is built inside one of these.
public struct CKPage<Header: View, Content: View>: View {
    let tab: CKTab
    let dateLine: String
    let active: Bool
    let onCompactTap: () -> Void
    let header: Header
    let content: Content
    @Environment(\.ckChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(tab: CKTab, dateLine: String, active: Bool = true, onCompactTap: @escaping () -> Void,
                @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.tab = tab; self.dateLine = dateLine; self.active = active; self.onCompactTap = onCompactTap
        self.header = header(); self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.top, 4)
                content
            }
            .padding(.bottom, CKBar.expandedHeight + 56)
        }
        .scrollIndicators(.hidden)
        .ckChromeScroll(chrome, active: active)
        .background { CKSky(hue: tab.hue, seed: UInt64(CKTab.allCases.firstIndex(of: tab) ?? 0) + 3) }
        .overlay(alignment: .top) {
            if chrome?.compact == true, active {
                CKCompactHeader(page: tab.title, dateLine: dateLine, onTap: onCompactTap)
                    .padding(.top, 2)
                    .transition(reduce ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(CK.motion(CK.component, reduce: reduce), value: chrome?.compact)
    }
}
