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

/// **The header** (owner 2026-12-13: „A header legyen nagyon rövid, egy sor: app név, naptár ikon és beállítások, és
/// egyből jöjjön alatta a tartalom vagy a napválasztó"). No page name and no date line on screen: the bottom bar says
/// which page this is, the lit day on the strip says which day. This view is the week strip under the top row; the page
/// name stays for VoiceOver as the page's heading.
public struct CKHeader: View {
    let page: String
    let days: [CKWeekDay]
    let hue: Color
    let onPick: (String) -> Void
    let onWeek: ((Int) -> Void)?
    @State private var direction = 1
    @Namespace private var lens
    @Environment(\.accessibilityReduceMotion) private var reduce

    /// - Parameters:
    ///   - page: read by VoiceOver as the page's heading; never drawn.
    ///   - onWeek: steps the strip a week back (−1) or forward (+1); nil = the strip does not page.
    public init(page: String, days: [CKWeekDay], hue: Color, onPick: @escaping (String) -> Void,
                onWeek: ((Int) -> Void)? = nil) {
        self.page = page; self.days = days; self.hue = hue; self.onPick = onPick; self.onWeek = onWeek
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 0)
                .accessibilityElement()
                .accessibilityLabel(page)
                .accessibilityAddTraits(.isHeader)
            if !days.isEmpty { strip }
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

/// **The top row** — the only header line, the same on all five pages: the ATLAS wordmark, then „Ma" while another day
/// is shown, the one calendar and the settings. It stays put while the page scrolls under it.
public struct CKTopRow: View {
    let dateLine: String
    let onCalendar: () -> Void
    let onToday: (() -> Void)?
    @Environment(\.ckSettings) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(dateLine: String, onCalendar: @escaping () -> Void, onToday: (() -> Void)? = nil) {
        self.dateLine = dateLine; self.onCalendar = onCalendar; self.onToday = onToday
    }

    public var body: some View {
        HStack(spacing: 8) {
            CKWordmark()
            Spacer(minLength: 8)
            if let onToday {
                Button("Ma", action: onToday)
                    .buttonStyle(CKSecondaryButtonStyle(compact: true))
                    .accessibilityLabel("Vissza a mára")
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
            CKIconButton("calendar", label: "Naptár", action: onCalendar)
                .accessibilityValue(dateLine)
                .accessibilityHint("Megnyitja a naptárat")
            if let settings { CKIconButton("gearshape", label: "Beállítások") { settings() } }
        }
        .frame(height: CK.hit)
        .animation(CK.motion(CK.component, reduce: reduce), value: onToday == nil)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A main page's frame: the sky, the scroll view that reports to the chrome, the one-line top row pinned over it, the
/// page's strip and content under it. Every main page is built inside one of these.
public struct CKPage<Header: View, Content: View>: View {
    let tab: CKTab
    let dateLine: String
    let active: Bool
    let onCalendar: () -> Void
    let onToday: (() -> Void)?
    let header: Header
    let content: Content
    @Environment(\.ckChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var position = ScrollPosition(edge: .top)

    /// - Parameters:
    ///   - dateLine: the shown day, read by VoiceOver on the calendar button.
    ///   - onToday: back to today; nil while today is shown.
    public init(tab: CKTab, dateLine: String, active: Bool = true, onCalendar: @escaping () -> Void,
                onToday: (() -> Void)? = nil, @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.tab = tab; self.dateLine = dateLine; self.active = active; self.onCalendar = onCalendar
        self.onToday = onToday; self.header = header(); self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.top, CK.hit + 6)
                content
            }
            .padding(.bottom, CKBar.expandedHeight + 56)
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        #if DEBUG
        // simulator review: `-ckScrolled YES` scrolls the shown page down, so the bar folds and the row shades
        .task(id: active) {
            guard active, UserDefaults.standard.bool(forKey: "ckScrolled") else { return }
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(CK.navigation) { position.scrollTo(y: 520) }
            guard UserDefaults.standard.bool(forKey: "ckScrollBack") else { return }
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(CK.navigation) { position.scrollTo(edge: .top) }
        }
        #endif
        .ckChromeScroll(chrome, active: active)
        .background { CKSky(hue: tab.hue, seed: UInt64(CKTab.allCases.firstIndex(of: tab) ?? 0) + 3) }
        .overlay(alignment: .top) {
            CKTopRow(dateLine: dateLine, onCalendar: onCalendar, onToday: onToday)
                .padding(.horizontal, CK.margin - 2)
                .background(alignment: .top) {
                    // once the page runs under the row, the night closes over it so the row stays readable
                    LinearGradient(stops: [.init(color: CK.ground0, location: 0), .init(color: CK.ground0.opacity(0.96), location: 0.68),
                                           .init(color: CK.ground0.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .padding(.bottom, -30)
                        .ignoresSafeArea(edges: .top)
                        .opacity(chrome?.compact == true ? 1 : 0)
                        .allowsHitTesting(false)
                }
        }
        .animation(CK.motion(CK.component, reduce: reduce), value: chrome?.compact)
    }
}
