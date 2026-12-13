import SwiftUI

// ATLAS · Fényasztal: the frame every main page shares — the brand mark, the header with the date block, the week
// strip, and the dock (five tabs, „Kérdezd Atlastól", „+") that folds into one row when the page scrolls.

/// The ATLAS mark: a ring with one meridian and a lit point, in a framed cell.
public struct FABrandMark: View {
    var size: CGFloat
    public init(size: CGFloat = 40) { self.size = size }
    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(FA.cell)
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).strokeBorder(FA.lineStrong.opacity(0.8), lineWidth: 1.2)
            Circle().stroke(FA.lightHi, lineWidth: size * 0.05).padding(size * 0.2)
            Ellipse().stroke(FA.light, lineWidth: size * 0.035).frame(width: size * 0.26).padding(.vertical, size * 0.2)
            Rectangle().fill(FA.light).frame(height: size * 0.035).padding(.horizontal, size * 0.2)
            Circle().fill(FA.lightHi).frame(width: size * 0.11, height: size * 0.11).offset(x: size * 0.21, y: -size * 0.21)
        }
        .frame(width: size, height: size)
        .shadow(color: FA.glow(0.45), radius: size * 0.16)
        .accessibilityHidden(true)
    }
}

/// The header of every main page: mark · ATLAS · the page's name · controls · the date block (opens the calendar).
/// `compact` is its scrolled state: one slim row.
public struct FAHeader<Controls: View>: View {
    let page: String
    /// „VASÁRNAP · DEC." — the small line over the day number.
    let dateTop: String
    /// „13"
    let dateBig: String
    /// „dec. 13., vasárnap" for VoiceOver.
    let dateSpoken: String
    var isToday: Bool
    var compact: Bool
    let onCalendar: () -> Void
    @ViewBuilder var controls: Controls
    public init(page: String, dateTop: String, dateBig: String, dateSpoken: String, isToday: Bool = true,
                compact: Bool = false, onCalendar: @escaping () -> Void, @ViewBuilder controls: () -> Controls) {
        self.page = page; self.dateTop = dateTop; self.dateBig = dateBig; self.dateSpoken = dateSpoken
        self.isToday = isToday; self.compact = compact; self.onCalendar = onCalendar; self.controls = controls()
    }
    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            FABrandMark(size: compact ? 30 : 40)
            VStack(alignment: .leading, spacing: compact ? 0 : 1) {
                Text("ATLAS").font(.custom(Lagy.outfitFamily, size: compact ? 13 : 19, relativeTo: .headline).weight(.medium))
                    .tracking(compact ? 2.2 : 3).foregroundStyle(FA.ink)
                Text(page).font(.custom(Lagy.outfitFamily, size: compact ? 13 : 15, relativeTo: .subheadline).weight(.regular))
                    .foregroundStyle(FA.light)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas, \(page)")
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            controls
            Button(action: onCalendar) {
                HStack(alignment: .center, spacing: 6) {
                    VStack(alignment: .trailing, spacing: -3) {
                        Text(dateTop).faMicro(isToday ? FA.ink2 : FA.warm).lineLimit(1)
                        if !compact {
                            Text(dateBig).font(FAFont.num(36, .thin, relativeTo: .largeTitle)).monospacedDigit()
                                .foregroundStyle(isToday ? FA.ink : FA.warm).contentTransition(.numericText())
                        }
                    }
                    if compact {
                        Text(dateBig).font(FAFont.num(20, .light, relativeTo: .title3)).monospacedDigit()
                            .foregroundStyle(isToday ? FA.ink : FA.warm).contentTransition(.numericText())
                    }
                    Image(systemName: "calendar").font(.system(size: 13, weight: .light)).foregroundStyle(FA.light)
                }
                .padding(.leading, 6)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(FAPressStyle())
            .accessibilityLabel("Dátum: \(dateSpoken)")
            .accessibilityHint("Megnyitja a naptárat")
        }
        .padding(.horizontal, FA.margin)
        .padding(.vertical, compact ? 4 : 8)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// A day's mark on the week strip.
public enum FADayMark: Sendable, Equatable {
    case none, dot, done, planned, missed
}

public struct FAWeekDay: Identifiable, Sendable, Equatable {
    public let id: String
    public let letter: String
    public let number: String
    public var mark: FADayMark
    /// A second, smaller mark under the first (sport next to gym).
    public var second: FADayMark
    public var isToday: Bool
    public var enabled: Bool
    public var spoken: String
    public init(id: String, letter: String, number: String, mark: FADayMark = .none, second: FADayMark = .none,
                isToday: Bool = false, enabled: Bool = true, spoken: String) {
        self.id = id; self.letter = letter; self.number = number; self.mark = mark; self.second = second
        self.isToday = isToday; self.enabled = enabled; self.spoken = spoken
    }
}

/// The shared week strip: seven cells, the selected one lit, today underlined; a swipe moves a week.
public struct FAWeekStrip: View {
    let days: [FAWeekDay]
    var selected: String?
    let onPick: (String) -> Void
    /// −1 = the week before, +1 = the week after; `nil` hides the gesture.
    var onWeek: ((Int) -> Void)?
    public init(days: [FAWeekDay], selected: String?, onPick: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil) {
        self.days = days; self.selected = selected; self.onPick = onPick; self.onWeek = onWeek
    }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { d in
                let on = d.id == selected
                Button { FAHaptics.select(); onPick(d.id) } label: {
                    VStack(spacing: 2) {
                        Text(d.letter).font(FAFont.micro).foregroundStyle(on ? FA.lightHi : FA.ink3)
                        Text(d.number).font(FAFont.num(16, on ? .medium : .regular, relativeTo: .body)).monospacedDigit()
                            .foregroundStyle(on ? FA.ink : d.enabled ? FA.ink2 : FA.ink3.opacity(0.5))
                        markView(d.mark, small: false)
                        if d.second != .none { markView(d.second, small: true) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? FA.cellLit : .clear)
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(on ? FA.lineStrong : FA.lineSoft, lineWidth: on ? 1.2 : 1)
                    }
                    .overlay(alignment: .bottom) {
                        if d.isToday { Capsule().fill(FA.light).frame(width: 14, height: 2).offset(y: -3) }
                    }
                    .shadow(color: on ? FA.glow(0.4) : .clear, radius: 5)
                    .contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .disabled(!d.enabled)
                .accessibilityLabel(d.spoken)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.horizontal, FA.margin)
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            guard let onWeek, abs(v.translation.width) > abs(v.translation.height) * 1.5, abs(v.translation.width) > 44 else { return }
            onWeek(v.translation.width > 0 ? -1 : 1)
        })
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder private func markView(_ m: FADayMark, small: Bool) -> some View {
        let s: CGFloat = small ? 4 : 6
        switch m {
        case .none: Color.clear.frame(width: s, height: s)
        case .dot: Circle().fill(small ? FA.second : FA.light).frame(width: s, height: s)
        case .done:
            if small { Circle().fill(FA.second).frame(width: s, height: s) } else {
                Image(systemName: "checkmark").font(.system(size: 7, weight: .bold)).foregroundStyle(FA.ok).frame(width: s, height: s)
            }
        case .planned: Circle().stroke(small ? FA.second.opacity(0.7) : FA.light.opacity(0.8), lineWidth: 1).frame(width: s, height: s)
        case .missed: Circle().stroke(FA.alert, style: StrokeStyle(lineWidth: 1, dash: [1.5, 1.5])).frame(width: s, height: s)
        }
    }
}

/// One tab on the dock.
public struct FADockTab: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let icon: String
    public init(_ id: String, _ title: String, icon: String) { self.id = id; self.title = title; self.icon = icon }
}

/// The dock. Open: „Kérdezd Atlastól" + „+" over the five tabs. Folded (the page scrolled down): the active tab's
/// icon · the question field with the mic · „+" in one row. A tap on the icon opens it again.
public struct FADock: View {
    let tabs: [FADockTab]
    let selected: String
    var folded: Bool
    let onSelect: (String) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    public init(tabs: [FADockTab], selected: String, folded: Bool, onSelect: @escaping (String) -> Void,
                onUnfold: @escaping () -> Void, onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.tabs = tabs; self.selected = selected; self.folded = folded; self.onSelect = onSelect
        self.onUnfold = onUnfold; self.onAsk = onAsk; self.onPlus = onPlus
    }

    public var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                if folded, let t = tabs.first(where: { $0.id == selected }) {
                    Button { FAHaptics.tap(); onUnfold() } label: { cell(t, on: true, labelled: false) }
                        .buttonStyle(FAPressStyle())
                        .frame(width: 50, height: 46)
                        .matchedGeometryEffect(id: "tab-\(t.id)", in: ns)
                        .accessibilityLabel("\(t.title), a menü megnyitása")
                }
                askField
                plus
            }
            if !folded {
                HStack(spacing: 5) {
                    ForEach(tabs) { t in
                        let on = t.id == selected
                        Button { if !on { FAHaptics.select() }; onSelect(t.id) } label: { cell(t, on: on, labelled: true) }
                            .buttonStyle(FAPressStyle())
                            .frame(height: 52)
                            .matchedGeometryEffect(id: "tab-\(t.id)", in: ns)
                            .accessibilityLabel(t.title)
                            .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                    }
                }
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 14)),
                    removal: .opacity.combined(with: .offset(x: -36))))
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 9)
        .padding(.bottom, 4)
        .background(alignment: .top) { plate }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : FAMotion.nav, value: folded)
        .animation(reduceMotion ? nil : FAMotion.component, value: selected)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The dock's plate: the ground closing over the page, a lit edge on top.
    private var plate: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [FA.ground.opacity(0), FA.ground.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                .frame(height: 26).offset(y: -26)
            FA.ground.opacity(scheme == .dark ? 0.94 : 0.96)
            LinearGradient(colors: [.clear, FA.lineStrong.opacity(0.8), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
            Ellipse().fill(FA.glow(0.22)).frame(height: 30).blur(radius: 18).offset(y: -14).padding(.horizontal, 40)
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func cell(_ t: FADockTab, on: Bool, labelled: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: t.icon).font(.system(size: 19, weight: .light)).symbolVariant(on ? .fill : .none)
            if labelled {
                Text(t.title).font(.custom(Lagy.outfitFamily, size: 10.5, relativeTo: .caption2).weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .foregroundStyle(on ? FA.lightHi : FA.ink2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            let shape = RoundedRectangle(cornerRadius: FA.rCell, style: .continuous)
            shape.fill(on ? FA.cellLit : FA.cell)
            shape.strokeBorder(on ? FA.lineStrong : FA.line, lineWidth: on ? 1.3 : 1)
        }
        .shadow(color: on ? FA.glow(0.5) : .clear, radius: 7)
        .contentShape(.rect)
    }

    private var askField: some View {
        Button { FAHaptics.tap(); onAsk() } label: {
            HStack(spacing: 9) {
                FAAtlasDot(size: 22)
                Text("Kérdezd Atlastól").font(FAFont.body).foregroundStyle(FA.ink2).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Image(systemName: "mic").font(.system(size: 16, weight: .light)).foregroundStyle(FA.light)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                Capsule().fill(FA.panel)
                Capsule().strokeBorder(FA.line, lineWidth: 1)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(FAPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal, írva vagy hanggal")
        .accessibilityAddTraits(.isButton)
    }

    private var plus: some View {
        Button { FAHaptics.tap(); onPlus() } label: {
            Image(systemName: "plus").font(.system(size: 20, weight: .regular)).foregroundStyle(FA.onLight)
                .frame(width: 46, height: 46)
                .background { Circle().fill(LinearGradient(colors: [FA.lightHi, FA.light], startPoint: .top, endPoint: .bottom)) }
                .shadow(color: FA.glow(0.6), radius: 9)
                .contentShape(.circle)
        }
        .buttonStyle(FAPressStyle())
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }
}

/// Atlas's face in small: a lit ring with a core.
public struct FAAtlasDot: View {
    var size: CGFloat
    public init(size: CGFloat = 22) { self.size = size }
    public var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [FA.lightHi, FA.light.opacity(0.2)], center: .center, startRadius: 0, endRadius: size * 0.5))
                .padding(size * 0.24)
            Circle().stroke(FA.light, lineWidth: 1.2)
        }
        .frame(width: size, height: size)
        .shadow(color: FA.glow(0.6), radius: 4)
        .accessibilityHidden(true)
    }
}

/// A pushed page (anything under `vkPage()`) says so, and the dock steps aside.
public struct FADockHiddenKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
