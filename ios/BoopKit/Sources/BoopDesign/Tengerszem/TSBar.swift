import SwiftUI

/// The five main pages, in order.
public enum TSTab: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    /// Thin line icons, like the reference's set.
    public var symbol: String {
        switch self {
        case .ma: "sun.horizon"
        case .etel: "fork.knife"
        case .naplo: "book.pages"
        case .edzes: "dumbbell"
        case .test: "figure.stand"
        }
    }
    public var weather: TSWeather {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
}

/// The bottom bar. Open: a mist capsule with the five pages, Atlas's round entry, and the sage "+".
/// Scrolled: the five fold leftward into the active page's icon, Atlas's entry stretches into the
/// "Kérdezd Atlastól" field with the mic, and the "+" stays where the thumb left it. The fold follows the scroll
/// (`TSChrome.fold`), so it can be stopped and reversed mid-way; a tap on the folded icon opens it again.
public struct TSBar: View {
    private let tab: TSTab
    private let onSelect: (TSTab) -> Void
    private let onAsk: () -> Void
    private let onMic: () -> Void
    private let onPlus: () -> Void
    @Environment(\.tsChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var still

    public init(tab: TSTab, onSelect: @escaping (TSTab) -> Void, onAsk: @escaping () -> Void,
                onMic: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.tab = tab; self.onSelect = onSelect; self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private let h: CGFloat = 58
    private let gap: CGFloat = 8

    public var body: some View {
        let p = chrome?.fold ?? 0
        GeometryReader { geo in
            let w = geo.size.width
            let tabsOpen = w - 2 * h - 2 * gap
            let tabsW = tabsOpen + (h - tabsOpen) * p
            let askW = w - tabsW - h - 2 * gap
            HStack(spacing: gap) {
                tabs(width: tabsW, open: tabsOpen, p: p)
                ask(width: askW, p: p)
                plus
            }
        }
        .frame(height: h)
        .padding(.horizontal, 10)
        .padding(.bottom, 2)
        .sensoryFeedback(.selection, trigger: tab)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: the five pages

    private func tabs(width: CGFloat, open: CGFloat, p: CGFloat) -> some View {
        let all = TSTab.allCases
        let slot = open / CGFloat(all.count)
        let active = CGFloat(all.firstIndex(of: tab) ?? 0)
        return ZStack(alignment: .leading) {
            // the reference's nav: a soft sage tile under the active page (icon and label)
            let tw = lerp(min(slot - 6, 64), 46, p), th = lerp(h - 10, 46, p)
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TS.sageSoft)
                .frame(width: tw, height: th)
                .offset(x: lerp(slot * active + (slot - tw) / 2, (h - tw) / 2, p))
                .animation(TSMotion.component, value: tab)
            ForEach(Array(all.enumerated()), id: \.element.id) { i, t in
                let on = t == tab
                let x = lerp(slot * CGFloat(i), (h - slot) / 2, p)
                Button {
                    if p > 0.5 { withAnimation(TSMotion.nav) { chrome?.open() } } else { onSelect(t) }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.symbol)
                            .font(.system(size: 19, weight: on ? .medium : .light))
                            .frame(height: 24)
                        Text(t.title).font(.system(size: 10, weight: on ? .semibold : .regular))
                            .opacity(Double(1 - min(p * 3, 1)))
                            .frame(height: 12 * (1 - p), alignment: .top)
                            .clipped()
                    }
                    .foregroundStyle(on ? TS.sageText : TS.ink2)
                    .frame(width: slot, height: h)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle(tick: false))
                .offset(x: x)
                .opacity(on ? 1 : Double(1 - min(p * 2.2, 1)))
                .allowsHitTesting(on || p < 0.4)
                .accessibilityHidden(!on && p > 0.4)
                .accessibilityLabel(p > 0.5 ? "\(t.title), a menü megnyitása" : t.title)
                .accessibilityAddTraits(on ? .isSelected : [])
                // the bar keeps fixed sizes like the system tab bar; at accessibility text sizes a long press shows
                // the tab big in the centre of the screen (large content viewer), as the system bar does
                .accessibilityShowsLargeContentViewer { Label(t.title, systemImage: t.symbol) }
            }
        }
        .frame(width: width, height: h, alignment: .leading)
        .clipShape(Capsule())
        .tsMist(in: Capsule(), strong: true)
        .shadow(color: .black.opacity(0.10), radius: 14, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
    }

    // MARK: Atlas

    private func ask(width: CGFloat, p: CGFloat) -> some View {
        let wide = Double(min(max((p - 0.45) / 0.45, 0), 1))
        return ZStack(alignment: .leading) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    TSAtlasMark(size: 24, color: TS.sageText)
                        .frame(width: h - 2 * 12)
                    Text("Kérdezd Atlastól").font(.body).foregroundStyle(TS.ink2).lineLimit(1)
                        .opacity(wide)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 12)
                .frame(width: width, height: h, alignment: .leading)
                .contentShape(Capsule())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            if wide > 0.05 {
                HStack {
                    Spacer(minLength: 0)
                    Button(action: onMic) {
                        Image(systemName: "mic").font(.body.weight(.regular)).foregroundStyle(TS.ink2)
                            .frame(width: TS.touch, height: TS.touch)
                            .contentShape(Circle())
                    }
                    .buttonStyle(TSPressStyle())
                    .accessibilityLabel("Kérdés hanggal")
                    .padding(.trailing, 7)
                }
                .frame(width: width, height: h)
                .opacity(wide)
            }
        }
        .frame(width: width, height: h)
        .clipShape(Capsule())
        .tsMist(in: Capsule(), strong: true)
        .shadow(color: .black.opacity(0.10), radius: 14, y: 6)
    }

    // MARK: +

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 22, weight: .regular)).foregroundStyle(TS.onSage)
                .frame(width: h, height: h)
                .background { Circle().fill(TS.sage) }
                .overlay { Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1) }
                .shadow(color: TS.sage.opacity(0.45), radius: 12, y: 6)
                .contentShape(Circle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityShowsLargeContentViewer { Label("Rögzítés", systemImage: "plus") }
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
}

/// Under the bar: the page thins into the ground so content never reads through the glass.
public struct TSBarFloor: View {
    public init() {}
    public var body: some View {
        // round 2: a light veil only — the photograph stays visible under the glass bar, as in the reference
        LinearGradient(colors: [TS.ground.opacity(0), TS.ground.opacity(0.40), TS.ground.opacity(0.62)],
                       startPoint: .top, endPoint: .init(x: 0.5, y: 0.8))
            .frame(height: 132)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
