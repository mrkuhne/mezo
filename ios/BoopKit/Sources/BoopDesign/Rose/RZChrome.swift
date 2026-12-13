import SwiftUI
import Observation

/// What the pages tell the shell while they scroll: the dock folds when the reader goes down the page and opens
/// again on the way up. One object for all five pages.
@MainActor @Observable public final class RZChrome {
    public var dockCollapsed = false
    public init() {}
    public func expand() { if dockCollapsed { dockCollapsed = false } }
}

/// One day of the shared week strip.
public struct RZWeekDay: Identifiable, Equatable, Sendable {
    public enum Mark: Equatable, Sendable { case none, dot, done, planned, missed, ring(Double) }
    /// yyyy-MM-dd
    public let id: String
    public let letter: String
    public let number: String
    public var isToday: Bool
    public var isSelected: Bool
    public var isDisabled: Bool
    public var mark: Mark
    /// A second, smaller mark under the first (a sport day beside a workout).
    public var secondDot: Color?
    public var accessibility: String
    public init(id: String, letter: String, number: String, isToday: Bool = false, isSelected: Bool = false, isDisabled: Bool = false,
                mark: Mark = .none, secondDot: Color? = nil, accessibility: String) {
        self.id = id; self.letter = letter; self.number = number; self.isToday = isToday; self.isSelected = isSelected
        self.isDisabled = isDisabled; self.mark = mark; self.secondDot = secondDot; self.accessibility = accessibility
    }
}

/// **The week strip** — one component on every page that has a week; the pages only differ in what a mark means.
/// A tap picks the day; a horizontal swipe asks for the previous or next week when the page supports it.
public struct RZWeekStrip: View {
    let days: [RZWeekDay]
    var accent: Color
    let onPick: (String) -> Void
    var onShift: ((Int) -> Void)?
    @Namespace private var ns
    public init(days: [RZWeekDay], accent: Color = RZ.copperText, onPick: @escaping (String) -> Void, onShift: ((Int) -> Void)? = nil) {
        self.days = days; self.accent = accent; self.onPick = onPick; self.onShift = onShift
    }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { d in cell(d) }
        }
        .padding(5)
        .background {
            Capsule().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(RZ.glassEdge, lineWidth: 0.7))
                .shadow(color: RZ.glassShadow.opacity(0.6), radius: 10, x: 0, y: 5)
        }
        .id(days.first?.id)
        .transition(.opacity)
        .rzAnimation(RZMotion.component, value: days.first?.id)
        .rzAnimation(RZMotion.component, value: days.first(where: \.isSelected)?.id)
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onShift, abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
            onShift(g.translation.width < 0 ? 1 : -1)
        }, including: onShift == nil ? .subviews : .all)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A hét napjai")
        .accessibilityAction(named: "Előző hét") { onShift?(-1) }
        .accessibilityAction(named: "Következő hét") { onShift?(1) }
    }

    private func cell(_ d: RZWeekDay) -> some View {
        Button { onPick(d.id) } label: {
            VStack(spacing: 3) {
                Text(d.letter).font(.system(size: 11, weight: .semibold)).foregroundStyle(d.isSelected ? RZ.onMetal.opacity(0.85) : RZ.ink3)
                Text(d.number).font(RZType.number(17, relativeTo: .body)).foregroundStyle(d.isSelected ? RZ.onMetal : RZ.ink)
                mark(d).frame(height: 8)
            }
            .frame(maxWidth: .infinity, minHeight: 58)
            .background {
                if d.isSelected {
                    Capsule().fill(RZ.metal)
                        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 1))
                        .shadow(color: RZ.glassShadow, radius: 6, x: 0, y: 3)
                        .matchedGeometryEffect(id: "sel", in: ns)
                } else if d.isToday {
                    Capsule().strokeBorder(RZ.copper.opacity(0.6), lineWidth: 1.2)
                }
            }
            .opacity(d.isDisabled ? 0.38 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(RZPress(tick: false, scale: 0.94))
        .disabled(d.isDisabled)
        .sensoryFeedback(.selection, trigger: d.isSelected) { _, now in now }
        .accessibilityLabel(d.accessibility)
        .accessibilityAddTraits(d.isSelected ? .isSelected : [])
    }

    @ViewBuilder private func mark(_ d: RZWeekDay) -> some View {
        let c = d.isSelected ? RZ.onMetal : accent
        HStack(spacing: 3) {
            switch d.mark {
            case .none: Color.clear.frame(width: 6, height: 6)
            case .dot: Circle().fill(c).frame(width: 5, height: 5)
            case .done: Image(systemName: "checkmark").font(.system(size: 8, weight: .black)).foregroundStyle(c)
            case .planned: Circle().strokeBorder(c, lineWidth: 1.3).frame(width: 7, height: 7)
            case .missed: Circle().strokeBorder(d.isSelected ? RZ.onMetal : RZ.alert, style: StrokeStyle(lineWidth: 1.3, dash: [2, 1.6])).frame(width: 7, height: 7)
            case .ring(let v):
                ZStack {
                    Circle().stroke(c.opacity(0.25), lineWidth: 1.6)
                    Circle().trim(from: 0, to: max(0.04, min(1, v))).stroke(c, style: StrokeStyle(lineWidth: 1.6, lineCap: .round)).rotationEffect(.degrees(-90))
                }.frame(width: 8, height: 8)
            }
            if let s = d.secondDot { Circle().fill(d.isSelected ? RZ.onMetal.opacity(0.8) : s).frame(width: 4, height: 4) }
        }
    }
}

/// What a page hands the shared header.
public struct RZHeaderSpec {
    public var title: String
    /// „Ma · december 13., szombat" — the page writes it.
    public var dateLine: String
    public var isToday: Bool
    public var onCalendar: () -> Void
    /// Shown as a „Vissza a mai napra" pill while another day is open.
    public var onToday: (() -> Void)?
    public var onAccount: (() -> Void)?
    public init(title: String, dateLine: String, isToday: Bool = true, onCalendar: @escaping () -> Void,
                onToday: (() -> Void)? = nil, onAccount: (() -> Void)? = nil) {
        self.title = title; self.dateLine = dateLine; self.isToday = isToday; self.onCalendar = onCalendar
        self.onToday = onToday; self.onAccount = onAccount
    }
}

/// **The shared header** of the five main pages: the ATLAS mark and name (always there), the page's controls on the
/// right in one place, then the page name with the chosen day under it, and — where the page has one — the week.
public struct RZHeader<Extra: View>: View {
    let spec: RZHeaderSpec
    let tone: RZTone
    let week: RZWeekStrip?
    let extra: Extra
    public init(_ spec: RZHeaderSpec, tone: RZTone, week: RZWeekStrip? = nil, @ViewBuilder extra: () -> Extra) {
        self.spec = spec; self.tone = tone; self.week = week; self.extra = extra()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                RZBrand()
                Spacer(minLength: 8)
                extra
                RZCircleButton("calendar", label: "Naptár, másik nap választása", action: spec.onCalendar)
                if let onAccount = spec.onAccount { RZCircleButton("person", label: "Fiók", action: onAccount) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(spec.title).font(RZType.page).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
                HStack(spacing: 10) {
                    Text(spec.dateLine).font(.subheadline.weight(.medium)).foregroundStyle(spec.isToday ? RZ.ink2 : tone.accent)
                        .contentTransition(.opacity)
                    if !spec.isToday, let onToday = spec.onToday {
                        Button(action: onToday) {
                            Label("Vissza a mai napra", systemImage: "arrow.uturn.backward").font(.caption.weight(.semibold))
                                .foregroundStyle(RZ.copperText).padding(.horizontal, 10).frame(minHeight: 30)
                                .background(RZ.copper.opacity(0.14), in: Capsule())
                                .frame(minHeight: 44).contentShape(.rect)
                        }
                        .buttonStyle(RZPress())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                }
            }
            .padding(.leading, 4)
            if let week { week }
        }
        .rzAnimation(RZMotion.component, value: spec.isToday)
    }
}

/// The ATLAS mark and name, as they stand at the top of every main page and in the compact bar.
public struct RZBrand: View {
    var compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public var body: some View {
        HStack(spacing: 8) {
            RZEmblem(size: compact ? 20 : 26)
            Text("ATLAS").font(RZType.display(compact ? 14 : 16, .semibold, relativeTo: .headline)).tracking(compact ? 3 : 4)
                .foregroundStyle(RZ.copperText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}

/// **The page scaffold** of a main page: the dawn ground, the shared header as the first thing in the scroll, a
/// compact bar that takes over once the header has scrolled away, and the scroll watcher that folds the dock.
/// The page's own blocks go in `content`; they get the page margins and the room for the dock.
public struct RZPage<Extra: View, Content: View>: View {
    let tone: RZTone
    let spec: RZHeaderSpec
    let week: RZWeekStrip?
    let refresh: (@MainActor () async -> Void)?
    let extra: Extra
    let content: Content
    @Environment(RZChrome.self) private var chrome: RZChrome?
    @State private var compact = false
    @State private var probe = RZScrollProbe()

    public init(tone: RZTone, header: RZHeaderSpec, week: RZWeekStrip? = nil, refresh: (@MainActor () async -> Void)? = nil,
                @ViewBuilder extra: () -> Extra, @ViewBuilder content: () -> Content) {
        self.tone = tone; self.spec = header; self.week = week; self.refresh = refresh; self.extra = extra(); self.content = content()
    }

    public var body: some View {
        scroll
            .background { RZGround(tone) }
            .overlay(alignment: .top) { RZCompactBar(spec: spec, shown: compact) }
            .onDisappear { chrome?.expand() }
    }

    @ViewBuilder private var scroll: some View {
        let s = ScrollView {
            VStack(alignment: .leading, spacing: RZ.Space.xl) {
                RZHeader(spec, tone: tone, week: week) { extra }
                content
            }
            .padding(.horizontal, RZ.Space.page)
            .padding(.top, 6)
            .padding(.bottom, RZ.Space.dock)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: RZScrollSample.self) { g in
            RZScrollSample(y: ((g.contentOffset.y + g.contentInsets.top) / 6).rounded() * 6,
                           atEnd: g.contentOffset.y + g.containerSize.height >= g.contentSize.height + g.contentInsets.bottom - 4)
        } action: { _, now in track(now) }
        if let refresh { s.refreshable { await refresh() } } else { s }
    }

    /// Down the page for a while → fold; up a little, or back at the top → open. The rubber band at the end and a
    /// few points of jitter change nothing.
    private func track(_ s: RZScrollSample) {
        let dy = s.y - probe.last
        probe.last = s.y
        let nowCompact = s.y > 92
        if nowCompact != compact { withAnimation(RZMotion.component) { compact = nowCompact } }
        guard let chrome else { return }
        if s.y <= 12 { probe.anchor = s.y; set(chrome, false); return }
        guard dy != 0, !s.atEnd else { return }
        let down = dy > 0
        if down != probe.down { probe.down = down; probe.anchor = s.y - dy }
        let travel = s.y - probe.anchor
        if down, travel > 30, s.y > 70 { set(chrome, true) } else if !down, travel < -18 { set(chrome, false) }
    }
    private func set(_ chrome: RZChrome, _ v: Bool) {
        guard chrome.dockCollapsed != v else { return }
        withAnimation(RZMotion.nav) { chrome.dockCollapsed = v }
    }
}

public extension RZPage where Extra == EmptyView {
    init(tone: RZTone, header: RZHeaderSpec, week: RZWeekStrip? = nil, refresh: (@MainActor () async -> Void)? = nil,
         @ViewBuilder content: () -> Content) {
        self.init(tone: tone, header: header, week: week, refresh: refresh, extra: { EmptyView() }, content: content)
    }
}

struct RZScrollSample: Equatable { let y: CGFloat; let atEnd: Bool }
final class RZScrollProbe { var last: CGFloat = 0; var anchor: CGFloat = 0; var down = false }

/// The bar that stays when the header has scrolled away: the mark, the page and the day in one line, the calendar.
/// Real frosted material — it is the control layer, the page moves under it.
struct RZCompactBar: View {
    let spec: RZHeaderSpec
    let shown: Bool
    var body: some View {
        HStack(spacing: 10) {
            RZBrand(compact: true)
            Rectangle().fill(RZ.hairline).frame(width: 1, height: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(spec.title).font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink)
                Text(spec.dateLine).font(.caption2).foregroundStyle(RZ.ink2).lineLimit(1)
            }
            Spacer(minLength: 6)
            Button(action: spec.onCalendar) {
                Image(systemName: "calendar").font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink)
                    .frame(width: 44, height: 44).contentShape(.rect)
            }
            .buttonStyle(RZPress())
            .accessibilityLabel("Naptár, másik nap választása")
        }
        .padding(.leading, RZ.Space.page).padding(.trailing, 8)
        .frame(height: 48)
        .background(alignment: .bottom) {
            Rectangle().fill(.ultraThinMaterial).overlay(RZ.groundTop.opacity(0.35))
                .overlay(alignment: .bottom) { Rectangle().fill(RZ.hairline).frame(height: 0.6) }
                .ignoresSafeArea(edges: .top)
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : -8)
        .allowsHitTesting(shown)
        .accessibilityHidden(!shown)
    }
}
