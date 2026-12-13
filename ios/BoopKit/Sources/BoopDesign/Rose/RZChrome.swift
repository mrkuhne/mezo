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
        // one letter set on every page: „Sze" / „Szo" from older week models read „Sz", like the shared week
        self.id = id; self.letter = letter.count > 2 ? String(letter.prefix(2)) : letter; self.number = number
        self.isToday = isToday; self.isSelected = isSelected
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
        HStack(spacing: 2) {
            ForEach(days) { d in cell(d) }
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
            VStack(spacing: 5) {
                Text(d.letter).font(.system(size: 10, weight: .bold)).textCase(.uppercase).tracking(1)
                    .foregroundStyle(d.isSelected ? RZ.copperText : RZ.ink3)
                // each day is its own small coin: pearl, the chosen one a cocoa jewel with a copper rim
                Text(d.number).font(RZType.number(17, relativeTo: .body)).foregroundStyle(d.isSelected ? RZ.onMetal : RZ.ink)
                    .frame(width: 42, height: 42)
                    .background {
                        if d.isSelected {
                            Circle().fill(RZ.cocoa)
                                .overlay(Circle().strokeBorder(RZ.metalLine, lineWidth: 1.6))
                                .overlay(Ellipse().fill(LinearGradient(colors: [.white.opacity(0.25), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 26, height: 14).offset(y: -9))
                                .shadow(color: RZ.glassShadow.opacity(1.3), radius: 8, x: 0, y: 5)
                                .matchedGeometryEffect(id: "sel", in: ns)
                        } else {
                            Circle().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                                .overlay(Circle().strokeBorder(d.isToday ? AnyShapeStyle(RZ.metalLine) : AnyShapeStyle(RZ.glassRim.opacity(0.8)),
                                                               lineWidth: d.isToday ? 1.6 : 1))
                                .shadow(color: RZ.glassShadow.opacity(0.7), radius: 6, x: 0, y: 3)
                        }
                    }
                mark(d).frame(height: 8)
            }
            .frame(maxWidth: .infinity, minHeight: 76)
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
        let c = d.isSelected ? RZ.copperText : accent
        HStack(spacing: 3) {
            switch d.mark {
            case .none: Color.clear.frame(width: 6, height: 6)
            case .dot: Circle().fill(c).frame(width: 5, height: 5)
            case .done: Image(systemName: "checkmark").font(.system(size: 8, weight: .black)).foregroundStyle(c)
            case .planned: Circle().strokeBorder(c, lineWidth: 1.3).frame(width: 7, height: 7)
            case .missed: Circle().strokeBorder(RZ.alert, style: StrokeStyle(lineWidth: 1.3, dash: [2, 1.6])).frame(width: 7, height: 7)
            case .ring(let v):
                ZStack {
                    Circle().stroke(c.opacity(0.25), lineWidth: 1.6)
                    Circle().trim(from: 0, to: max(0.04, min(1, v))).stroke(c, style: StrokeStyle(lineWidth: 1.6, lineCap: .round)).rotationEffect(.degrees(-90))
                }.frame(width: 8, height: 8)
            }
            if let s = d.secondDot { Circle().fill(s).frame(width: 4, height: 4) }
        }
    }
}

/// What a page hands the shared header. The title and the date line are no longer drawn (owner 2026-12-13: „a header
/// legyen nagyon rövid egy sor kb app név naptár ikon és beállítások"); VoiceOver still hears them, and the calendar
/// shows the chosen day's number on its page.
public struct RZHeaderSpec {
    public var title: String
    /// „Ma · december 13., szombat" — the page writes it; spoken, not drawn.
    public var dateLine: String
    public var isToday: Bool
    public var onCalendar: () -> Void
    /// Shown as a small „Ma" pill while another day is open.
    public var onToday: (() -> Void)?
    public var onAccount: (() -> Void)?
    public init(title: String, dateLine: String, isToday: Bool = true, onCalendar: @escaping () -> Void,
                onToday: (() -> Void)? = nil, onAccount: (() -> Void)? = nil) {
        self.title = title; self.dateLine = dateLine; self.isToday = isToday; self.onCalendar = onCalendar
        self.onToday = onToday; self.onAccount = onAccount
    }
    /// The chosen day's number for the calendar's page: the first one- or two-digit number of the date line.
    public var dayNumber: String? {
        dateLine.split(whereSeparator: { !$0.isNumber }).map(String.init).first { $0.count <= 2 }
    }
}

/// **The shared header** of the five main pages — one short line: the ATLAS mark and name, then the calendar (its page
/// shows the chosen day) and the settings. No page name and no date line under it: the dock names the page, the week
/// strip and the calendar show the day. It stays at the top; once the page moves under it, it turns to frosted glass.
public struct RZHeader: View {
    let spec: RZHeaderSpec
    let scrolled: Bool
    public init(_ spec: RZHeaderSpec, scrolled: Bool = false) { self.spec = spec; self.scrolled = scrolled }
    public var body: some View {
        ZStack {
            RZBrand(spoken: "Atlas, \(spec.title), \(spec.dateLine)")
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                RZCalendarButton(day: spec.dayNumber, picked: !spec.isToday, label: "Naptár, \(spec.dateLine)", action: spec.onCalendar)
                if !spec.isToday, let onToday = spec.onToday {
                    Button(action: onToday) {
                        Label("Ma", systemImage: "arrow.uturn.backward").font(.subheadline.weight(.semibold))
                            .foregroundStyle(RZ.copperText).padding(.horizontal, 12).frame(minHeight: 34)
                            .background(Color.vk(.white.opacity(0.1), light: .white.opacity(0.75)), in: Capsule())
                            .overlay(Capsule().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 0.8))
                            .frame(minHeight: 44).contentShape(.rect)
                    }
                    .buttonStyle(RZPress())
                    .accessibilityLabel("Vissza a mai napra")
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
                }
                Spacer(minLength: 8)
                if let onAccount = spec.onAccount { RZCircleButton("gearshape", label: "Beállítások és fiók", action: onAccount) }
            }
        }
        .padding(.horizontal, RZ.Space.page)
        .padding(.top, 2).padding(.bottom, 6)
        .background(alignment: .bottom) {
            Rectangle().fill(.ultraThinMaterial).overlay(RZ.groundTop.opacity(0.45))
                .overlay(alignment: .bottom) { Rectangle().fill(RZ.hairline).frame(height: 0.6) }
                .ignoresSafeArea(edges: .top)
                .opacity(scrolled ? 1 : 0)
        }
        .rzAnimation(RZMotion.component, value: spec.isToday)
        .rzAnimation(RZMotion.component, value: scrolled)
    }
}

public struct RZCalendarButton: View {
    let day: String?
    let picked: Bool
    let label: String
    let action: () -> Void
    public init(day: String?, picked: Bool, label: String, action: @escaping () -> Void) {
        self.day = day; self.picked = picked; self.label = label; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            page
                .frame(width: 44, height: 44)
                .background {
                    if picked { Circle().fill(RZ.metal).shadow(color: RZ.glassShadow, radius: 8, x: 0, y: 4) }
                    else {
                        Circle().fill(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().strokeBorder(RZ.glassEdge, lineWidth: 0.8))
                            .shadow(color: RZ.glassShadow.opacity(0.6), radius: 6, x: 0, y: 3)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(RZPress())
        .accessibilityLabel(label)
    }
    @ViewBuilder private var page: some View {
        let ink = picked ? RZ.onMetal : RZ.ink
        if let day {
            VStack(spacing: 0) {
                Rectangle().fill(picked ? RZ.onMetal.opacity(0.9) : RZ.copper).frame(height: 5)
                Text(day).font(.system(size: 11, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(ink).frame(maxHeight: .infinity)
                    .contentTransition(.numericText())
            }
            .frame(width: 21, height: 21)
            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4.5, style: .continuous).strokeBorder(ink.opacity(0.85), lineWidth: 1.3))
            .rzAnimation(RZMotion.micro, value: day)
        } else {
            Image(systemName: "calendar").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
        }
    }
}

/// The ATLAS mark and name, as they stand at the top of every main page and above every deeper page's title.
public struct RZBrand: View {
    var compact: Bool
    var spoken: String
    public init(compact: Bool = false, spoken: String = "Atlas") { self.compact = compact; self.spoken = spoken }
    public var body: some View {
        HStack(spacing: 8) {
            RZEmblem(size: compact ? 20 : 26)
            Text("ATLAS").font(RZType.display(compact ? 15 : 18, .regular, relativeTo: .headline)).tracking(compact ? 4 : 6)
                .foregroundStyle(RZ.copperText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

/// **The page scaffold** of a main page: the dawn ground, the one-line header held at the top, the week right under it
/// as the first thing in the scroll, and the scroll watcher that folds the dock. The page's own blocks go in
/// `content`; they get the page margins and the room for the dock.
public struct RZPage<Content: View>: View {
    let tone: RZTone
    let spec: RZHeaderSpec
    let week: RZWeekStrip?
    let refresh: (@MainActor () async -> Void)?
    let content: Content
    @Environment(RZChrome.self) private var chrome: RZChrome?
    @State private var scrolled = false
    @State private var probe = RZScrollProbe()

    public init(tone: RZTone, header: RZHeaderSpec, week: RZWeekStrip? = nil, refresh: (@MainActor () async -> Void)? = nil,
                @ViewBuilder content: () -> Content) {
        self.tone = tone; self.spec = header; self.week = week; self.refresh = refresh; self.content = content()
    }

    public var body: some View {
        scroll
            .safeAreaInset(edge: .top, spacing: 0) { RZHeader(spec, scrolled: scrolled) }
            .background { RZGround(tone) }
            .onDisappear { chrome?.expand() }
    }

    @ViewBuilder private var scroll: some View {
        let s = ScrollView {
            VStack(alignment: .leading, spacing: RZ.Space.xl) {
                if let week { week }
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
        let nowScrolled = s.y > 4
        if nowScrolled != scrolled { scrolled = nowScrolled }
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

struct RZScrollSample: Equatable { let y: CGFloat; let atEnd: Bool }
final class RZScrollProbe { var last: CGFloat = 0; var anchor: CGFloat = 0; var down = false }
