import SwiftUI

// The shared frame of the five main pages: one header, one day picker, one scroll behaviour.
//  · expanded: ATLAS wordmark, the page name, the selected date (opens the calendar), the week of pebbles
//  · scrolled: the plate drifts up into fog and a compact mist bar keeps ATLAS · page · date in reach
//  · the page tells the shell how far it has scrolled, so the bottom bar can fold

/// What the bottom bar and the compact header follow. One per shell; pages write it, only the chrome reads it —
/// so scrolling never re-renders a page.
@MainActor @Observable public final class TSChrome {
    /// 0 = the bar is open (five tabs), 1 = folded (active tab's icon + the Ask field).
    public var fold: CGFloat = 0
    public init() {}
    public func open() { fold = 0 }
}

extension EnvironmentValues {
    @Entry public var tsChrome: TSChrome? = nil
}

/// A mark under a day of the week strip. Each page says what its marks mean.
public enum TSDayMark: Sendable, Equatable {
    case none
    /// Something was recorded that day.
    case dot
    /// The day's thing is done.
    case check
    /// A 0…1 level: the pebble fills like a pool (a day's score).
    case level(Double)
}

/// One day of the strip.
public struct TSWeekDay: Identifiable, Sendable, Equatable {
    public let id: String
    public let letter: String
    public let number: Int
    public let isToday: Bool
    public let isFuture: Bool
    public var mark: TSDayMark
    public let spoken: String
    public init(id: String, letter: String, number: Int, isToday: Bool, isFuture: Bool, mark: TSDayMark = .none, spoken: String) {
        self.id = id; self.letter = letter; self.number = number; self.isToday = isToday; self.isFuture = isFuture
        self.mark = mark; self.spoken = spoken
    }
}

/// The week of pebbles. Tap a day; swipe the row to move a week.
public struct TSWeekStrip: View {
    private let days: [TSWeekDay]
    private let selected: String
    private let markHint: String?
    private let onSelect: (TSWeekDay) -> Void
    private let onWeek: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var drag: CGFloat = 0

    public init(days: [TSWeekDay], selected: String, markHint: String? = nil,
                onSelect: @escaping (TSWeekDay) -> Void, onWeek: @escaping (Int) -> Void) {
        self.days = days; self.selected = selected; self.markHint = markHint
        self.onSelect = onSelect; self.onWeek = onWeek
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                Button { onSelect(d) } label: { cell(d, seed: i) }
                    .buttonStyle(TSPressStyle())
                    .disabled(d.isFuture)
                    .accessibilityLabel(d.spoken)
                    .accessibilityValue(spokenMark(d))
                    .accessibilityAddTraits(d.id == selected ? .isSelected : [])
                    // the swipe has a VoiceOver answer on every day (actions rotor)
                    .accessibilityAction(named: "Előző hét") { onWeek(-1) }
                    .accessibilityAction(named: "Következő hét") { onWeek(1) }
            }
        }
        .offset(x: still ? 0 : drag * 0.35)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { v in if abs(v.translation.width) > abs(v.translation.height) { drag = v.translation.width } }
                .onEnded { v in
                    let dx = v.translation.width
                    withAnimation(TSMotion.component) { drag = 0 }
                    if abs(dx) > 60, abs(dx) > abs(v.translation.height) { onWeek(dx < 0 ? 1 : -1) }
                }
        )
        .sensoryFeedback(.selection, trigger: selected)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func spokenMark(_ d: TSWeekDay) -> String {
        switch d.mark {
        case .none: ""
        case .dot, .check: markHint ?? "rögzítve"
        case .level(let v): "\(Int((v * 100).rounded())) pont"
        }
    }

    private func cell(_ d: TSWeekDay, seed: Int) -> some View {
        let on = d.id == selected
        return VStack(spacing: 5) {
            Text(d.letter).font(.caption2.weight(.semibold)).tracking(0.6)
                .foregroundStyle(on ? TS.ink : TS.ink3)
            ZStack {
                let tile = RoundedRectangle(cornerRadius: 14, style: .continuous)
                if on {
                    tile.fill(TS.sage)
                        .shadow(color: TS.sage.opacity(0.35), radius: 8, y: 4)
                } else {
                    Color.clear.tsGlass(in: tile, .clear)
                    if case .level(let v) = d.mark {
                        // the day's level: the tile fills from the bottom
                        tile.fill(TS.sage.opacity(0.30))
                            .mask(alignment: .bottom) { Rectangle().frame(height: 44 * CGFloat(min(max(v, 0.06), 1))) }
                    }
                    if d.isToday { tile.strokeBorder(TS.sage, lineWidth: 1.6) }
                }
                VStack(spacing: 1) {
                    Text("\(d.number)").font(.callout.weight(on ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(on ? TS.onSage : (d.isFuture ? TS.ink3.opacity(0.6) : TS.ink))
                    switch d.mark {
                    case .dot:
                        Circle().fill(on ? TS.onSage : TS.sageText).frame(width: 4, height: 4)
                    case .check:
                        Image(systemName: "checkmark").font(.system(size: 8, weight: .bold))
                            .foregroundStyle(on ? TS.onSage : TS.sageText)
                    default:
                        Color.clear.frame(width: 4, height: 4)
                    }
                }
            }
            .frame(width: 42, height: 44)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .contentShape(Rectangle())
        .animation(TSMotion.component, value: on)
    }
}

/// The expanded header: lives at the top of the scroll content, over the plate.
public struct TSHeader<Trailing: View>: View {
    private let title: String
    private let dateLine: String
    private let onDate: () -> Void
    private let strip: TSWeekStrip?
    private let backToToday: (() -> Void)?
    private let trailing: Trailing

    public init(title: String, dateLine: String, onDate: @escaping () -> Void, strip: TSWeekStrip?,
                backToToday: (() -> Void)? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.dateLine = dateLine; self.onDate = onDate; self.strip = strip
        self.backToToday = backToToday; self.trailing = trailing()
    }

    public var body: some View {
        // One short row (owner 2026-12-13, via the Horizont session: „A header legyen nagyon rövid egy sor kb app név
        // naptár ikon és beállítások és egybol jöjjön alatta a tartalom vagy nap választó”): no page title, no date
        // line. The page's name and the day are still spoken: on the wordmark and on the calendar button.
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                TSWordmark()
                    .accessibilityLabel("Atlas, \(title)")
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let backToToday {
                    ViewThatFits(in: .horizontal) {
                        Button(action: backToToday) {
                            Text("Vissza mára").font(.footnote.weight(.semibold)).foregroundStyle(TS.sageText)
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 12).frame(minHeight: 32)
                                .tsMist(in: Capsule())
                                .frame(minHeight: TS.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TSPressStyle())
                        TSIconButton("arrow.uturn.backward", label: "Vissza mára", action: backToToday)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .trailing)))
                }
                TSIconButton("calendar", label: "Naptár", action: onDate)
                    .accessibilityValue(dateLine)
                    .accessibilityHint("Megnyitja a naptárat")
                trailing
            }
            .frame(minHeight: TS.touch)
            if let strip { strip.padding(.top, 10) }
        }
        .padding(.horizontal, TS.margin)
        .animation(TSMotion.component, value: backToToday != nil)
    }
}

/// "ATLAS" with its mark: always on screen on a main page.
public struct TSWordmark: View {
    private let compact: Bool
    public init(compact: Bool = false) { self.compact = compact }
    public var body: some View {
        HStack(spacing: 7) {
            TSAtlasMark(size: compact ? 16 : 18, color: TS.ink)
            Text("ATLAS").font(TSType.wordmark).tracking(compact ? 3.2 : 4.2).foregroundStyle(TS.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

@MainActor @Observable final class TSScrollModel {
    var offset: CGFloat = 0
}

/// The page scaffold. Give it the weather, the header, and the content; it owns the plate, the scroll, the compact
/// header and the bottom-bar folding.
public struct TSPage<Header: View, Content: View>: View {
    private let weather: TSWeather
    private let title: String
    private let compactDate: String
    private let onCompactDate: () -> Void
    private let profile: [Double]?
    private let hour: Double
    private let plateHeight: CGFloat
    private let refresh: (@Sendable () async -> Void)?
    private let header: Header
    private let content: Content

    @State private var scroll = TSScrollModel()
    @Environment(\.tsChrome) private var chrome

    public init(weather: TSWeather, title: String, compactDate: String, onCompactDate: @escaping () -> Void,
                profile: [Double]? = nil, hour: Double = 9, plateHeight: CGFloat = 400,
                refresh: (@Sendable () async -> Void)? = nil,
                @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.weather = weather; self.title = title; self.compactDate = compactDate; self.onCompactDate = onCompactDate
        self.profile = profile; self.hour = hour; self.plateHeight = plateHeight; self.refresh = refresh
        self.header = header(); self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .top) {
            // round 2: one photograph behind the whole page, as in the reference (the plate band is retired)
            TSBackdrop(weather, offset: scroll.offset)
            scroller
            TSCompactHeader(title: title, date: compactDate, onDate: onCompactDate, scroll: scroll)
        }
    }

    @ViewBuilder private var scroller: some View {
        let view = ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.top, 4)
                content
            }
            .padding(.bottom, 132)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: CGFloat.self) { g in g.contentOffset.y + g.contentInsets.top } action: { old, new in
            scroll.offset = new
            guard let chrome else { return }
            if new <= 8 { if chrome.fold != 0 { chrome.fold = 0 } ; return }
            // the bar follows the finger: 72 pt of travel folds or opens it
            let next = min(max(chrome.fold + (new - old) / 72, 0), 1)
            if next != chrome.fold { chrome.fold = next }
        }
        .onScrollPhaseChange { _, phase in
            guard phase == .idle, let chrome else { return }
            let settled: CGFloat = chrome.fold > 0.5 ? 1 : 0
            if settled != chrome.fold { withAnimation(TSMotion.nav) { chrome.fold = settled } }
        }
        if let refresh { view.refreshable { await refresh() } } else { view }
    }
}

/// The plate behind the scroll: it drifts up slower than the content and thins into fog; pulled down, it stretches.
private struct TSPlateLayer: View {
    let weather: TSWeather
    let profile: [Double]?
    let hour: Double
    let height: CGFloat
    let scroll: TSScrollModel
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let y = scroll.offset
        let pull = max(-y, 0)
        TSPlate(weather, profile: profile, hour: hour)
            .frame(height: height + pull)
            .offset(y: y > 0 ? -y * (still ? 1 : 0.55) : 0)
            .opacity(Double(1 - min(max(y / 300, 0), 1) * 0.85))
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
    }
}

/// The compact header that condenses out of the fog once the page has scrolled.
private struct TSCompactHeader: View {
    let title: String
    let date: String
    let onDate: () -> Void
    let scroll: TSScrollModel

    var body: some View {
        // snaps in or out (never parked half-transparent over the content when a scroll stops between the marks)
        let p: CGFloat = scroll.offset > 124 ? 1 : 0
        HStack(spacing: 10) {
            // no page title here either (owner 2026-12-13): the wordmark and the calendar
            TSWordmark(compact: true)
                .accessibilityLabel("Atlas, \(title)")
            Spacer(minLength: 8)
            Button(action: onDate) {
                Image(systemName: "calendar").font(.body.weight(.medium)).foregroundStyle(TS.ink2)
                    .frame(width: TS.touch, height: TS.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityLabel("Naptár")
            .accessibilityValue(date)
        }
        .padding(.horizontal, 18)
        .frame(height: 48)
        .tsMist(in: Capsule(), strong: true)
        .padding(.horizontal, 12)
        .padding(.top, 2)
        // a veil of mist behind the capsule, up under the status bar: scrolled text fades out instead of running
        // under the clock
        .background(alignment: .top) {
            LinearGradient(stops: [.init(color: TS.ground.opacity(0.86), location: 0), .init(color: TS.ground.opacity(0.55), location: 0.5),
                                   .init(color: TS.ground.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 80)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .opacity(Double(p))
        .offset(y: (1 - p) * -10)
        .allowsHitTesting(p > 0.6)
        .accessibilityHidden(p < 0.6)
        .animation(TSMotion.component, value: p)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
