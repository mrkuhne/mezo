import SwiftUI

/// **The week strip of the shared head.** The same seven days on every page; each page brings its own marks through
/// `VKWeekDay` (done / planned / missed / a goal ring, and an optional second dot). The picked day is the emerald
/// disc, today wears a ring. A sideways swipe asks for the next or the previous week.
public struct HMWeekStrip: View {
    let days: [VKWeekDay]
    let onPick: (String) -> Void
    var onWeek: ((Int) -> Void)?
    @State private var edge: Edge = .trailing
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(days: [VKWeekDay], onPick: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil) {
        self.days = days; self.onPick = onPick; self.onWeek = onWeek
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                Button { onPick(day.date) } label: { cell(day) }
                    .buttonStyle(HMPress())
                    .accessibilityLabel(day.accessibility)
                    .accessibilityAddTraits(day.isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .id(days.first?.date ?? "")
        .transition(reduce ? .opacity : .asymmetric(insertion: .move(edge: edge).combined(with: .opacity),
                                                    removal: .move(edge: edge == .trailing ? .leading : .trailing).combined(with: .opacity)))
        .contentShape(.rect)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onWeek, abs(g.translation.width) > 48, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
            let step = g.translation.width < 0 ? 1 : -1
            edge = step > 0 ? .trailing : .leading
            withAnimation(HMMotion.component) { onWeek(step) }
        })
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func cell(_ day: VKWeekDay) -> some View {
        VStack(spacing: 6) {
            Text(day.letter).font(.caption2.weight(.semibold)).foregroundStyle(day.isSelected ? HM.emeraldText : HM.ink3)
            ZStack {
                if day.isSelected {
                    Circle().fill(HM.emeraldFill).shadow(color: HM.emerald.opacity(0.35), radius: 8, y: 4)
                } else if day.isToday {
                    Circle().strokeBorder(HM.emerald, lineWidth: 1.6)
                } else if case .ring = day.mark {
                    Circle().strokeBorder(HM.track, lineWidth: 2.4)
                }
                if case .ring(let p) = day.mark, !day.isSelected {
                    Circle().trim(from: 0, to: max(0.001, min(1, p)))
                        .stroke(HM.emerald, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(1.2)
                }
                Text(day.number).font(.hmNumberS).monospacedDigit()
                    .foregroundStyle(day.isSelected ? HM.onFill : HM.ink)
            }
            .frame(width: 38, height: 38)
            HStack(spacing: 3) {
                mark(day.mark)
                if let dot = day.dot { Circle().fill(dot).frame(width: 5, height: 5) }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
    }

    @ViewBuilder private func mark(_ mark: VKWeekDay.Mark) -> some View {
        switch mark {
        case .done: Circle().fill(HM.emerald).frame(width: 5, height: 5)
        case .planned: Circle().strokeBorder(HM.ink3, lineWidth: 1.2).frame(width: 6, height: 6)
        case .missed: Circle().fill(HM.coral).frame(width: 5, height: 5)
        case .none, .ring: Color.clear.frame(width: 5, height: 5)
        }
    }
}

/// **The shared head of the five main pages.** Row 1: the ATLAS name, the page's own controls, the calendar. Row 2: the
/// page's name and the picked day. Row 3: the week. Same type, same margins, same sizes everywhere; only the controls
/// and the marks are the page's own.
public struct HMHeader<Controls: View>: View {
    let page: String
    let dateLine: String
    let days: [VKWeekDay]
    let onPick: (String) -> Void
    var onWeek: ((Int) -> Void)?
    let onCalendar: () -> Void
    @ViewBuilder var controls: Controls

    public init(page: String, dateLine: String, days: [VKWeekDay], onPick: @escaping (String) -> Void,
                onWeek: ((Int) -> Void)? = nil, onCalendar: @escaping () -> Void,
                @ViewBuilder controls: () -> Controls) {
        self.page = page; self.dateLine = dateLine; self.days = days; self.onPick = onPick
        self.onWeek = onWeek; self.onCalendar = onCalendar; self.controls = controls()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HMWordmark()
                Spacer(minLength: 8)
                controls
                HMRoundButton("calendar", label: "Naptár", action: onCalendar)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(page).font(.hmPageName).foregroundStyle(HM.ink).accessibilityAddTraits(.isHeader)
                Text(dateLine).font(.subheadline.weight(.medium)).foregroundStyle(HM.ink2)
                    .lineLimit(1).minimumScaleFactor(0.8).contentTransition(.opacity)
                Spacer(minLength: 0)
            }
            if !days.isEmpty {
                HMWeekStrip(days: days, onPick: onPick, onWeek: onWeek).padding(.top, 2)
            }
        }
        .padding(.horizontal, HM.margin)
        .padding(.top, 6)
    }
}

extension HMHeader where Controls == EmptyView {
    public init(page: String, dateLine: String, days: [VKWeekDay], onPick: @escaping (String) -> Void,
                onWeek: ((Int) -> Void)? = nil, onCalendar: @escaping () -> Void) {
        self.init(page: page, dateLine: dateLine, days: days, onPick: onPick, onWeek: onWeek, onCalendar: onCalendar) { EmptyView() }
    }
}

/// The name, always visible: the dew and the six letters.
public struct HMWordmark: View {
    public init() {}
    public var body: some View {
        HStack(spacing: 7) {
            HMDew(size: 16)
            Text("ATLAS").font(.hmWordmark).tracking(3.6).foregroundStyle(HM.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}

/// **A main page's frame**: the thermal ground, one scroll with the shared head on top, the condensed head that takes
/// over once the head has scrolled away, and the scroll signal the dock folds on.
public struct HMPage<Head: View, Content: View>: View {
    let page: String
    let dateChip: String
    var warmth: Double
    let onCalendar: () -> Void
    var refresh: (@Sendable () async -> Void)?
    @ViewBuilder var head: Head
    @ViewBuilder var content: Content
    @Environment(HMChromeState.self) private var chrome: HMChromeState?
    @State private var condensed = false

    public init(page: String, dateChip: String, warmth: Double = 0.5, onCalendar: @escaping () -> Void,
                refresh: (@Sendable () async -> Void)? = nil,
                @ViewBuilder head: () -> Head, @ViewBuilder content: () -> Content) {
        self.page = page; self.dateChip = dateChip; self.warmth = warmth; self.onCalendar = onCalendar
        self.refresh = refresh; self.head = head(); self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .top) {
            HMGround(warmth: warmth)
            scroll
            if condensed {
                HMCondensedHead(page: page, dateChip: dateChip, onCalendar: onCalendar)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
            }
        }
    }

    @ViewBuilder private var scroll: some View {
        let view = ScrollView {
            VStack(spacing: 0) {
                head
                content
            }
            .padding(.bottom, HM.dockRoom)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { g in g.contentOffset.y + g.contentInsets.top } action: { old, new in
            chrome?.scrolled(from: old, to: new)
            let now = new > 96
            if now != condensed { withAnimation(HMMotion.component) { condensed = now } }
        }
        if let refresh { view.refreshable { await refresh() } } else { view }
    }
}

/// The head after the scroll: name · page on the left, the picked day as a chip that opens the calendar.
public struct HMCondensedHead: View {
    let page: String
    let dateChip: String
    let onCalendar: () -> Void
    public init(page: String, dateChip: String, onCalendar: @escaping () -> Void) {
        self.page = page; self.dateChip = dateChip; self.onCalendar = onCalendar
    }
    public var body: some View {
        HStack(spacing: 8) {
            HMWordmark()
            Text("·").foregroundStyle(HM.ink3)
            Text(page).font(.hmHeadline).foregroundStyle(HM.ink)
            Spacer(minLength: 8)
            Button(action: onCalendar) {
                HStack(spacing: 5) {
                    Image(systemName: "calendar").font(.caption.weight(.bold))
                    Text(dateChip).font(.hmCaption).lineLimit(1)
                }
                .foregroundStyle(HM.emeraldText)
                .padding(.horizontal, 12).frame(minHeight: 34)
                .background(Capsule().fill(HM.mintSoft))
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(HMPress())
            .accessibilityLabel("Naptár, \(dateChip)")
        }
        .padding(.leading, 16).padding(.trailing, 6)
        .frame(height: 50)
        .hmChrome(in: Capsule())
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// **A pushed page's frame** in the look: the same ground, a pinned back button and title, one scroll.
public struct HMDetailPage<Content: View>: View {
    let title: String
    var warmth: Double
    let onBack: () -> Void
    @ViewBuilder var content: Content
    public init(_ title: String, warmth: Double = 0.5, onBack: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title; self.warmth = warmth; self.onBack = onBack; self.content = content()
    }
    public var body: some View {
        ZStack(alignment: .top) {
            HMGround(warmth: warmth)
            ScrollView {
                VStack(spacing: 0) { content }
                    .padding(.top, 64)
                    .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            HStack(spacing: 10) {
                HMRoundButton("chevron.left", label: "Vissza", action: onBack)
                Text(title).font(.hmHeadline).foregroundStyle(HM.ink).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, 6).padding(.trailing, 16)
            .frame(height: 56)
            .hmChrome(in: Capsule())
            .padding(.horizontal, 12)
            .padding(.top, 2)
        }
    }
}
