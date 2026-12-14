import SwiftUI

/// What the pages tell the shell's chrome: has the page been scrolled down (the dock folds), and how far the head has
/// gone (the condensed bar fades in). One instance, in the environment of the Harmat shell.
@MainActor @Observable
public final class HMChromeState {
    /// The dock is folded: active tab icon · „Kérdezd Atlastól" · „+".
    public var folded = false
    public init() {}

    /// A page's scroll moved from `old` to `new` (content offset, 0 = top). Folds after a real push down, opens on a
    /// pull back or at the top — a threshold on each side, so a resting finger never flickers the dock.
    public func scrolled(from old: CGFloat, to new: CGFloat) {
        if new <= 8 { set(false); travel = 0; return }
        let step = new - old
        guard abs(step) < 400 else { return }          // a programmatic jump is not a gesture
        travel = (step > 0) == (travel > 0) ? travel + step : step
        if travel > 28, new > 60 { set(true) } else if travel < -24 { set(false) }
    }

    public func open() { set(false); travel = 0 }

    private var travel: CGFloat = 0
    private func set(_ value: Bool) {
        guard folded != value else { return }
        withAnimation(HMMotion.navigation) { folded = value }
    }
}

/// One tab of the dock.
public struct HMDockTab: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var symbol: String
    public init(id: String, title: String, symbol: String) { self.id = id; self.title = title; self.symbol = symbol }
}

/// **The dock.** Seven controls in one row: a milk pill with the five tabs · Atlas's dew · „+". When the page scrolls
/// down the pill folds left into the active tab's icon and the dew grows into the long „Kérdezd Atlastól" field with
/// the microphone; „+" never moves. Scrolling up, or a tap on the icon, opens it again. One interruptible spring.
public struct HMDock: View {
    let tabs: [HMDockTab]
    let selected: String
    let folded: Bool
    let onTab: (String) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Namespace private var arch
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(tabs: [HMDockTab], selected: String, folded: Bool, onTab: @escaping (String) -> Void,
                onUnfold: @escaping () -> Void, onAsk: @escaping () -> Void, onMic: @escaping () -> Void,
                onPlus: @escaping () -> Void) {
        self.tabs = tabs; self.selected = selected; self.folded = folded; self.onTab = onTab
        self.onUnfold = onUnfold; self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private let side: CGFloat = 56

    public var body: some View {
        HStack(spacing: 8) {
            tabPill
            askField
            plus
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: tabs

    private var tabPill: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let active = tab.id == selected
                let hidden = folded && !active
                Button {
                    if folded { onUnfold() } else { onTab(tab.id) }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                            .symbolEffect(.bounce, options: .nonRepeating, value: reduce ? false : active)
                        // the reference: every tab carries its name; folded, only the active icon remains
                        if !folded {
                            Text(tab.title).font(.system(size: 10, weight: active ? .bold : .medium, design: .rounded))
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .transition(.opacity.combined(with: .scale(scale: 0.8)))
                        }
                    }
                    .foregroundStyle(active ? HM.emeraldText : HM.ink3)
                    .frame(maxWidth: hidden ? 0 : .infinity, minHeight: side - 10)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(HM.mintSoft)
                                .matchedGeometryEffect(id: "arch", in: arch)
                        }
                    }
                    .opacity(hidden ? 0 : 1)
                    .contentShape(.rect)
                }
                .buttonStyle(HMPress())
                .allowsHitTesting(!hidden)
                .accessibilityHidden(hidden)
                .accessibilityLabel(folded ? "\(tab.title), menü megnyitása" : tab.title)
                .accessibilityAddTraits(active ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(5)
        .frame(maxWidth: folded ? side : .infinity)
        .frame(height: side)
        .hmChrome(in: Capsule())
    }

    // MARK: Atlas

    private var askField: some View {
        HStack(spacing: 0) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    HMDew(size: folded ? 26 : 30, live: true)
                    if folded {
                        Text("Kérdezd Atlastól").font(.subheadline.weight(.medium)).foregroundStyle(HM.ink2)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .transition(.opacity)
                        Spacer(minLength: 0)
                    }
                }
                .padding(.leading, folded ? 14 : 0)
                .frame(maxWidth: folded ? .infinity : side, minHeight: side, alignment: folded ? .leading : .center)
                .contentShape(.rect)
            }
            .buttonStyle(HMPress())
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")

            if folded {
                Button(action: onMic) {
                    Image(systemName: "mic.fill").font(.callout.weight(.semibold)).foregroundStyle(HM.emeraldText)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(HM.mintSoft))
                        .padding(.trailing, 6)
                        .contentShape(.rect)
                }
                .buttonStyle(HMPress())
                .accessibilityLabel("Mondd el Atlasnak")
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .frame(maxWidth: folded ? .infinity : side)
        .frame(height: side)
        .hmChrome(in: Capsule())
    }

    // MARK: +

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(HM.onFill)
                .frame(width: side, height: side)
                .background(Circle().fill(LinearGradient(colors: [HM.emerald, HM.emeraldFill], startPoint: .top, endPoint: .bottom)))
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .shadow(color: HM.emerald.opacity(0.38), radius: 12, y: 6)
                .contentShape(Circle())
        }
        .buttonStyle(HMPress())
        .accessibilityLabel("Rögzítés")
    }
}

/// Under the dock: the page melts into the ground, so content never reads through the milk.
public struct HMDockFloor: View {
    public init() {}
    public var body: some View {
        LinearGradient(colors: [HM.groundFlat.opacity(0), HM.groundFlat.opacity(0.78), HM.groundFlat.opacity(0.94)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 128)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Set by every pushed page (`vkPage()`), a `ShellPage` or a page of the tab's own: the Harmat dock hides while one is up.
public struct HMInnerPageKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
