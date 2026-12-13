import SwiftUI
import BoopDesign

// The bottom navigation: three glass objects in one row.
//   open:      [ Ma  Étel  Napló  Edzés  Test ]  ( Atlas )  ( + )
//   scrolled:  ( active page )  [ Kérdezd Atlastól …… mic ]  ( + )
// Scrolling down folds the dock leftwards into the active page's icon while Atlas's pearl grows into the long ask
// field; scrolling up, or a tap on the icon, opens the dock again. One spring, interruptible mid-flight. Every target
// is at least 44 pt on the smallest iPhone.

struct AtriumBar: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onSelect: (ATRoom) -> Void
    let onAsk: () -> Void
    let onPlus: () -> Void

    static let height: CGFloat = 60

    var body: some View {
        let collapsed = chrome.collapsed
        HStack(spacing: 8) {
            dock(collapsed: collapsed)
            ask(collapsed: collapsed)
            plus
        }
        .frame(height: Self.height)
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : ATMotion.nav, value: collapsed)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : ATMotion.nav, value: chrome.room)
        .sensoryFeedback(.selection, trigger: chrome.room)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: The dock

    private func dock(collapsed: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(ATRoom.allCases) { r in
                let active = r == chrome.room
                let shown = !collapsed || active
                Button {
                    if collapsed { chrome.expandBar() } else { onSelect(r) }
                } label: {
                    ATGlyphView(glyph: r.glyph, size: 20, weight: active ? 1.9 : 1.7,
                                color: active ? AT.onSage : AT.sageDeep)
                        .frame(width: 42, height: 42)
                        .background {
                            if !active {
                                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.42))
                                    .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.9), lineWidth: 0.8) }
                            }
                        }
                    .frame(maxWidth: shown ? .infinity : 0, maxHeight: .infinity)
                    .opacity(shown ? 1 : 0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ATPressStyle(scale: 0.92, tick: false))
                .allowsHitTesting(shown)
                .accessibilityHidden(!shown)
                .accessibilityLabel(collapsed ? "Menü megnyitása, most: \(r.title)" : r.title)
                .accessibilityAddTraits(active && !collapsed ? [.isSelected] : [])
            }
        }
        // the active tile: one shape that slides between the tabs (a matched-geometry tile could stay behind at the
        // old tab when the room changed without an animation, e.g. on launch)
        .background(alignment: .topLeading) {
            GeometryReader { g in
                let idx = CGFloat(chrome.room.index)
                let tab = collapsed ? g.size.width : g.size.width / CGFloat(ATRoom.allCases.count)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [AT.sage.mix(with: .white, by: 0.12), AT.sage], startPoint: .top, endPoint: .bottom))
                    .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 0.8) }
                    .shadow(color: AT.shade.opacity(0.2), radius: 4, y: 2)
                    .frame(width: 42, height: 42)
                    .offset(x: (collapsed ? 0 : idx * tab) + (tab - 42) / 2, y: (g.size.height - 42) / 2)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, collapsed ? 0 : 6)
        .frame(maxWidth: collapsed ? Self.height : .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: Self.height / 2, style: .continuous))
        .atSlab(RoundedRectangle(cornerRadius: Self.height / 2, style: .continuous), lift: 0.7)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
    }

    // MARK: Atlas

    private func ask(collapsed: Bool) -> some View {
        Button(action: onAsk) {
            HStack(spacing: 10) {
                if collapsed {
                    Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .regular)).foregroundStyle(AT.ink2)
                        .transition(.opacity)
                } else {
                    ATOrb(size: 34, alive: true)
                }
                if collapsed {
                    Text("Kérdezd Atlastól").font(.subheadline).foregroundStyle(AT.ink2)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .transition(.opacity.combined(with: .offset(x: 12)))
                    Spacer(minLength: 0)
                    Image(systemName: "mic").font(.system(size: 17, weight: .regular)).foregroundStyle(AT.ink3)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, collapsed ? 14 : 0)
            .frame(maxWidth: collapsed ? .infinity : Self.height, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle(scale: 0.96))
        .clipShape(Capsule(style: .continuous))
        .atSlab(Capsule(style: .continuous), lift: 0.7)
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    // MARK: The quick log

    private var plus: some View {
        Button(action: onPlus) {
            ATGlyphView(glyph: .plus, size: 24, weight: 1.9, color: AT.onSage)
                .frame(width: Self.height, height: Self.height)
                .background { Circle().fill(AT.sage).padding(5) }
                .contentShape(Circle())
        }
        .buttonStyle(ATPressStyle(scale: 0.92))
        .atSlab(Circle(), lift: 0.7)
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }
}

/// Under the bar, over the page: the content fades into the floor so nothing busy reads through the glass.
struct AtriumBarFloor: View {
    var body: some View {
        // round 2: a light frost, not an opaque floor — the room stays visible under the bar
        LinearGradient(stops: [.init(color: AT.floor.opacity(0), location: 0),
                               .init(color: AT.floor.opacity(0.45), location: 0.6),
                               .init(color: AT.floor.opacity(0.7), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 132)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
