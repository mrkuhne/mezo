import SwiftUI

public struct ZMNavItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let glyph: ZMGlyph
    public init(id: String, title: String, glyph: ZMGlyph) { self.id = id; self.title = title; self.glyph = glyph }
}

/// The floating bottom bar: `[ five tabs ] (Atlas) (+)`. Folded (the page scrolls down): the tabs fold left into the
/// active tab's coin, the Atlas coin grows into the long „Kérdezd Atlastól" field with a mic, the + stays. Tap the folded
/// coin (or scroll up) to open it again. Frosted glass, one morph, interruptible (the shell animates `folded`).
public struct ZMNavBar: View {
    let items: [ZMNavItem]
    let selected: String
    let folded: Bool
    let onSelect: (String) -> Void
    let onUnfold: () -> Void
    let onAtlas: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Namespace private var glass
    @Namespace private var tabs

    public init(items: [ZMNavItem], selected: String, folded: Bool, onSelect: @escaping (String) -> Void,
                onUnfold: @escaping () -> Void, onAtlas: @escaping () -> Void, onMic: @escaping () -> Void,
                onPlus: @escaping () -> Void) {
        self.items = items; self.selected = selected; self.folded = folded; self.onSelect = onSelect
        self.onUnfold = onUnfold; self.onAtlas = onAtlas; self.onMic = onMic; self.onPlus = onPlus
    }

    private var active: ZMNavItem { items.first { $0.id == selected } ?? items[0] }

    public var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 8) {
                if folded {
                    foldedCoin
                        .glassEffect(.regular.interactive(), in: .circle)
                        .glassEffectID("tabs", in: glass)
                    askField
                        .glassEffect(.regular.tint(ZM.slateA.opacity(0.85)).interactive(), in: .capsule)
                        .glassEffectID("atlas", in: glass)
                } else {
                    tabPill
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .glassEffectID("tabs", in: glass)
                    atlasCoin
                        .glassEffect(.regular.tint(ZM.slateA.opacity(0.85)).interactive(), in: .circle)
                        .glassEffectID("atlas", in: glass)
                }
                plusCoin
                    .glassEffect(.regular.tint(ZM.glacier.opacity(0.9)).interactive(), in: .circle)
                    .glassEffectID("plus", in: glass)
            }
        }
        .padding(.horizontal, 14)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: selected)
    }

    // MARK: open

    private var tabPill: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button { onSelect(item.id) } label: {
                    VStack(spacing: 3) {
                        ZMGlyphView(item.glyph, size: 21, weight: item.id == selected ? 1.9 : 1.5)
                        Text(item.title).font(.system(size: 10, weight: item.id == selected ? .semibold : .medium))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(item.id == selected ? ZM.glacier : ZM.ink2)
                    .frame(maxWidth: .infinity, minHeight: ZM.navHeight - 8)
                    .background {
                        if item.id == selected {
                            Capsule().fill(ZM.glacierSoft).padding(.horizontal, 3)
                                .matchedGeometryEffect(id: "sel", in: tabs)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(item.id == selected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(4)
        .frame(height: ZM.navHeight)
        .animation(ZMMotion.component, value: selected)
    }

    private var atlasCoin: some View {
        Button(action: onAtlas) {
            ZMGlyphView(.atlas, size: 24, weight: 1.6)
                .foregroundStyle(ZM.onSlate)
                .frame(width: ZM.navHeight, height: ZM.navHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Kérdezd Atlastól")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }

    // MARK: folded

    private var foldedCoin: some View {
        Button(action: onUnfold) {
            ZMGlyphView(active.glyph, size: 22, weight: 1.9)
                .foregroundStyle(ZM.glacier)
                .frame(width: ZM.navHeight, height: ZM.navHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(active.title), a menü kinyitása")
        .accessibilityHint("Megmutatja mind az öt oldalt")
    }

    private var askField: some View {
        HStack(spacing: 10) {
            Button(action: onAtlas) {
                HStack(spacing: 10) {
                    ZMGlyphView(.atlas, size: 20, weight: 1.6)
                    Text("Kérdezd Atlastól").font(.body).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(ZM.onSlate)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            Button(action: onMic) {
                ZMGlyphView(.mic, size: 20, weight: 1.6).foregroundStyle(ZM.onSlate)
                    .frame(width: 44, height: 44).contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Diktálás")
            .accessibilityHint("Megnyitja a beszélgetést, ott diktálhatsz")
        }
        .padding(.leading, 18).padding(.trailing, 8)
        .frame(maxWidth: .infinity)
        .frame(height: ZM.navHeight)
    }

    private var plusCoin: some View {
        Button(action: onPlus) {
            ZMGlyphView(.plus, size: 22, weight: 2)
                .foregroundStyle(ZM.onSlate)
                .frame(width: ZM.navHeight, height: ZM.navHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }
}
