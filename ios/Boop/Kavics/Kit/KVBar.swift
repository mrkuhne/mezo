import SwiftUI
import BoopDesign

/// **The bottom bar** (spec §5), one row in both states:
/// open — `[ Ma · Étel · Napló · Edzés · Test ][ ATLAS ][ + ]`,
/// folded after a scroll down — `[ the tab's icon ][ Kérdezd Atlastól … mic ][ + ]`.
/// The five tabs fold into the active tab's icon and the ATLAS entry grows into the question field in one
/// interruptible spring; a tap on the icon (or scrolling up) opens the tabs again. The „+” never moves.
struct KVBar: View {
    let tab: VKTab
    let collapsed: Bool
    /// The tab that was up before this one: the well slides in from there.
    var from: VKTab? = nil
    let onSelect: (VKTab) -> Void
    let onExpand: () -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void

    @Namespace private var ns
    @State private var well: VKTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(tab: VKTab, collapsed: Bool, from: VKTab? = nil, onSelect: @escaping (VKTab) -> Void,
         onExpand: @escaping () -> Void, onAsk: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.tab = tab
        self.collapsed = collapsed
        self.from = from
        self.onSelect = onSelect
        self.onExpand = onExpand
        self.onAsk = onAsk
        self.onPlus = onPlus
        _well = State(initialValue: tab)
    }

    private let h = KV.barHeight

    var body: some View {
        HStack(spacing: 8) {
            if collapsed {
                foldedTab
                askField
            } else {
                tabs
                askOrb
            }
            plus
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
        .animation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion), value: collapsed)
        .onAppear {
            // arriving on this tab: the well comes over from the tab the person left
            guard let from, from != tab, !reduceMotion else { well = tab; return }
            well = from
            withAnimation(KVMotion.component) { well = tab }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: Open

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(VKTab.allCases) { t in
                Button {
                    guard t != tab else { return }
                    onSelect(t)
                } label: {
                    VStack(spacing: 3) {
                        KVIcon(glyph: t.kvGlyph, size: 22, weight: t == well ? 1.9 : 1.6)
                            .matchedGeometryEffect(id: t == tab ? "icon" : "icon-\(t.rawValue)", in: ns)
                        Text(t.title).font(.kv(10.5, t == well ? .bold : .medium, relativeTo: .caption2))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(t == well ? t.kvHue.ink : KV.ink3)
                    .frame(maxWidth: .infinity, minHeight: h - 8)
                    .background {
                        if t == well {
                            KVWellShape(radius: (h - 8) / 2, tint: t.kvHue.tint)
                                .matchedGeometryEffect(id: "well", in: ns)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(KVPressStyle(tick: false))
                .accessibilityLabel(t.title)
                .accessibilityAddTraits(t == tab ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .frame(height: h)
        .background { KVRaisedShape(radius: h / 2, lift: 0.8).matchedGeometryEffect(id: "tabs", in: ns) }
        .sensoryFeedback(.selection, trigger: tab)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
    }

    private var askOrb: some View {
        Button(action: onAsk) {
            KVAtlasMark(size: 26).matchedGeometryEffect(id: "mark", in: ns)
                .frame(width: h, height: h)
                .background { KVRaisedShape(radius: h / 2, lift: 0.8).matchedGeometryEffect(id: "ask", in: ns) }
                .contentShape(.circle)
        }
        .buttonStyle(.kvPress)
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal.")
    }

    // MARK: Folded

    private var foldedTab: some View {
        Button(action: onExpand) {
            KVIcon(glyph: tab.kvGlyph, size: 22, weight: 1.9).matchedGeometryEffect(id: "icon", in: ns)
                .foregroundStyle(tab.kvHue.ink)
                .frame(width: h, height: h)
                .background { KVRaisedShape(radius: h / 2, lift: 0.8).matchedGeometryEffect(id: "tabs", in: ns) }
                .contentShape(.circle)
        }
        .buttonStyle(.kvPress)
        .accessibilityLabel("\(tab.title), főoldalak")
        .accessibilityHint("Megmutatja az öt főoldalt.")
    }

    private var askField: some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                KVAtlasMark(size: 24).matchedGeometryEffect(id: "mark", in: ns)
                Text("Kérdezd Atlastól").font(KVType.body).foregroundStyle(KV.ink2)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .transition(.opacity)
                Spacer(minLength: 4)
                Image(systemName: "mic").font(.system(size: 17, weight: .regular)).foregroundStyle(KV.ink3)
                    .transition(.opacity)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: h)
            .background { KVRaisedShape(radius: h / 2, lift: 0.8).matchedGeometryEffect(id: "ask", in: ns) }
            .contentShape(.capsule)
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal, írva vagy hanggal.")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: The plus

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 21, weight: .medium))
                .foregroundStyle(KV.onSage)
                .frame(width: h, height: h)
                .background {
                    Circle().fill(LinearGradient(colors: [KVHue.sage.strong.opacity(0.88), KVHue.sage.strong],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                        .shadow(color: KV.liftShade, radius: 9, x: 4, y: 6)
                }
                .contentShape(.circle)
        }
        .buttonStyle(.kvPress)
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést.")
    }
}

/// The bar on its floor: under it the page fades into the ground, so content never reads through the bar.
struct KVBarDock: View {
    let tab: VKTab
    let chrome: KVChrome
    var from: VKTab? = nil
    let onSelect: (VKTab) -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [KV.ground.opacity(0), KV.ground.opacity(0.9), KV.ground],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.62))
                .frame(height: 128)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            KVBar(tab: tab, collapsed: chrome.collapsed, from: from, onSelect: onSelect,
                  onExpand: { withAnimation(KVMotion.pick(KVMotion.nav, reduce: reduceMotion)) { chrome.collapsed = false } },
                  onAsk: onAsk, onPlus: onPlus)
        }
    }
}
