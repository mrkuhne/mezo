import SwiftUI

/// **The bottom bar** (addendum §21): seven things in one row without crowding —
///
///     open:    [ Ma · Étel · Napló · Edzés · Test ]  ( Atlas )  ( + )
///     folded:  ( active tab )  [ Atlas · Kérdezd Atlastól ·········· mic ]  ( + )
///
/// Scrolling down folds it: the five tabs slide left into the coin of the active tab, and the Atlas coin opens
/// into the long „Kérdezd Atlastól” field. Scrolling up, reaching the top or a tap on the folded coin opens it
/// again. The „+” never moves. One spring drives all of it, so a reversed scroll catches the motion mid-flight.
struct MTNavBar: View {
    let tab: MTTab
    let collapsed: Bool
    let onTab: (MTTab) -> Void
    let onExpand: () -> Void
    let onAtlas: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void

    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce

    private let height: CGFloat = 60

    var body: some View {
        HStack(spacing: 8) {
            if collapsed {
                foldedTab
                askField
            } else {
                tabs
                atlasCoin
            }
            plus
        }
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // MARK: open

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(MTTab.allCases) { t in
                let on = t == tab
                Button {
                    MTHaptic.select()
                    onTab(t)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.symbol)
                            .symbolVariant(on ? .fill : .none)
                            .font(.system(size: 18, weight: on ? .semibold : .medium))
                            .frame(height: 22)
                            .matchedGeometryEffect(id: on ? "active-icon" : "icon-\(t.rawValue)", in: ns)
                        Text(t.title).font(MT.text(10.5, on ? .heavy : .semibold, relativeTo: .caption2))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? MT.leafText : MT.ink3)
                    .frame(maxWidth: .infinity, minHeight: height - 8)
                    .background {
                        if on {
                            Capsule().fill(MT.leafSoft)
                                .matchedGeometryEffect(id: "tab-thumb", in: ns)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t.title)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .frame(height: height)
        .background { frost(Capsule()).matchedGeometryEffect(id: "tabs-ground", in: ns) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Főoldalak")
        .transition(.opacity.animation(MTMotion.micro))
    }

    private var atlasCoin: some View {
        Button { MTHaptic.tick(); onAtlas() } label: {
            MTAtlasMark(size: 32)
                .matchedGeometryEffect(id: "atlas-mark", in: ns)
                .frame(width: height, height: height)
                .background { frost(Capsule()).matchedGeometryEffect(id: "atlas-ground", in: ns) }
                .contentShape(.circle)
        }
        .mtPressable()
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    // MARK: folded

    private var foldedTab: some View {
        Button { MTHaptic.select(); onExpand() } label: {
            Image(systemName: tab.symbol)
                .symbolVariant(.fill)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(MT.leafText)
                .matchedGeometryEffect(id: "active-icon", in: ns)
                .frame(width: height, height: height)
                .background { frost(Capsule()).matchedGeometryEffect(id: "tabs-ground", in: ns) }
                .contentShape(.circle)
        }
        .buttonStyle(MTPressStyle(dip: 0.92))
        .accessibilityLabel("\(tab.title). Főoldalak megnyitása")
        .transition(.opacity.animation(MTMotion.micro))
    }

    private var askField: some View {
        HStack(spacing: 0) {
            Button { MTHaptic.tick(); onAtlas() } label: {
                HStack(spacing: 10) {
                    MTAtlasMark(size: 30)
                        .matchedGeometryEffect(id: "atlas-mark", in: ns)
                    Text("Kérdezd Atlastól").font(MT.text(15, .semibold, relativeTo: .subheadline))
                        .foregroundStyle(MT.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        .transition(.opacity)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 14)
                .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            Button { MTHaptic.tick(); onMic() } label: {
                Image(systemName: "mic").font(.system(size: 17, weight: .semibold)).foregroundStyle(MT.ink2)
                    .frame(width: 48, height: height)
                    .contentShape(.rect)
            }
            .buttonStyle(MTPressStyle(dip: 0.88))
            .accessibilityLabel("Kérdezd hangban")
            .transition(.opacity)
        }
        .frame(height: height)
        .background { frost(Capsule()).matchedGeometryEffect(id: "atlas-ground", in: ns) }
    }

    // MARK: always

    private var plus: some View {
        Button { MTHaptic.tick(); onPlus() } label: {
            Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(MT.onLeaf)
                .frame(width: height, height: height)
                .background {
                    Circle().fill(LinearGradient(colors: [MT.leafHi, MT.leaf], startPoint: .top, endPoint: .bottom))
                        .overlay { Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1) }
                        .shadow(color: MT.leaf.opacity(0.38), radius: 12, y: 6)
                }
                .contentShape(.circle)
        }
        .buttonStyle(MTPressStyle(dip: 0.9))
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }

    private func frost<S: InsettableShape>(_ shape: S) -> some View {
        shape.fill(.ultraThinMaterial)
            .overlay { shape.fill(MT.milk) }
            .overlay { shape.strokeBorder(MT.milkEdge, lineWidth: 1) }
            .shadow(color: MT.shade(0.14), radius: 16, y: 8)
    }
}

/// Under the bar, over the page: the page melts into the ground so a busy block never reads through the frost.
struct MTBarFloor: View {
    var body: some View {
        LinearGradient(colors: [MT.groundMid.opacity(0), MT.groundMid.opacity(0.82), MT.groundMid.opacity(0.96)],
                       startPoint: .top, endPoint: .init(x: 0.5, y: 0.7))
            .frame(height: 132)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
