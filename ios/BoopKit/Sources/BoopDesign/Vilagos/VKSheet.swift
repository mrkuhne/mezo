import SwiftUI

/// The deep screens' pieces in the new look (spec §11, S6 `mezo-r36n9.288.10`): a sheet frame, its close button,
/// the two buttons and a chip. Built from the S1 tokens; nothing here is a new visual idea.

/// A sheet in the new look: a short lit head (the page's own mesh, bottom corners rounded), a quiet eyebrow and a bold
/// title, the content below on the ground. The glass close sits top-right — a tall sheet's drag competes with its
/// scroll, so every sheet has a way out that is not a drag.
/// Present with `.presentationBackground(VK.ground)`, `.presentationCornerRadius(34)`.
public struct VKSheetFrame<Content: View>: View {
    let tone: VKHeroTone
    let eyebrow: String?
    let title: String
    let closable: Bool
    let content: Content
    @Environment(\.dismiss) private var dismiss

    public init(tone: VKHeroTone = .ma, eyebrow: String? = nil, title: String, closable: Bool = true,
                @ViewBuilder content: () -> Content) {
        self.tone = tone; self.eyebrow = eyebrow; self.title = title; self.closable = closable; self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow {
                        Text(eyebrow).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    }
                    Text(title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 24)
                .padding(.trailing, closable ? 40 : 0)
                .background { VKHeroPanel(tone: tone) }
                VStack(spacing: 12) { content }
                    .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground)
        .overlay(alignment: .topTrailing) {
            if closable { VKCloseButton { dismiss() }.padding(.top, 12).padding(.trailing, 12) }
        }
        .vkScheme()
    }
}

/// A sheet's or cover's way out: a glass circle, 44 pt to the finger.
public struct VKCloseButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    public init(symbol: String = "xmark", label: String = "Bezárom", action: @escaping () -> Void) {
        self.symbol = symbol; self.label = label; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// Boop's full-width button, in one place (mezo-r36n9.405): primary = white capsule with dark ink, secondary = glass
/// capsule, destructive = red for what cannot be undone, hue = an area's own quiet tint. It sinks and ticks when
/// pressed (`VKPressStyle`); `busy` shows a spinner in place of the label and takes no taps.
public struct VKButton: View {
    public enum Style: Equatable, Sendable { case primary, secondary, destructive, hue(VKHue) }
    let title: String
    let style: Style
    let icon: String?
    let trailing: String?
    let busy: Bool
    let height: CGFloat
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    public init(_ title: String, style: Style, icon: String? = nil, trailing: String? = nil, busy: Bool = false,
                height: CGFloat = 54, action: @escaping () -> Void) {
        self.title = title; self.style = style; self.icon = icon; self.trailing = trailing; self.busy = busy
        self.height = height; self.action = action
    }
    public init(_ title: String, primary: Bool = true, icon: String? = nil, trailing: String? = nil, busy: Bool = false,
                height: CGFloat = 54, action: @escaping () -> Void) {
        self.init(title, style: primary ? .primary : .secondary, icon: icon, trailing: trailing, busy: busy, height: height,
                  action: action)
    }

    private var ink: Color {
        if TSLook.on {
            switch style {
            case .primary: return TS.onSage
            case .secondary: return TS.ink
            case .destructive: return TS.blushText
            case .hue(let h): return h.text
            }
        }
        switch style {
        case .primary: return VK.ground
        case .secondary, .destructive: return VK.ink
        case .hue(let h): return Color.vk(h.light, light: .white)
        }
    }

    public var body: some View {
        Button { if !busy { action() } } label: {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(ink) } else {
                    if let icon { Image(systemName: icon).font(.body.weight(.semibold)).accessibilityHidden(true) }
                    Text(title).font(.body.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                    if let trailing { Image(systemName: trailing).font(.footnote.weight(.bold)).accessibilityHidden(true) }
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: height)
            .background { ground }
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(VKPressStyle())
        .accessibilityLabel(title)
    }

    @ViewBuilder private var ground: some View {
        if TSLook.on {
            switch style {
            case .primary: Capsule().fill(TS.sage)
            case .secondary, .destructive: Capsule().fill(TS.well)
            case .hue(let h): Capsule().fill(h.strong.opacity(0.16))
            }
        } else { oldGround }
    }

    @ViewBuilder private var oldGround: some View {
        switch style {
        case .primary: Capsule().fill(VK.fg)
        case .secondary: Capsule().fill(VK.fg.opacity(0.001)).glassEffect(.regular.interactive(), in: .capsule)
        case .destructive: Capsule().fill(VK.worse)
        case .hue(let h):
            Capsule().fill(Color.vk(h.strong.opacity(0.22), light: h.strong))
                .overlay(Capsule().strokeBorder(h.light.opacity(0.35), lineWidth: 1))
        }
    }
}

public extension View {
    /// A `VKButton` only as wide as its words; at the accessibility sizes it takes the row, so long words never push the page wider.
    func vkHug() -> some View { modifier(VKHug()) }
}

private struct VKHug: ViewModifier {
    @Environment(\.dynamicTypeSize) private var type
    func body(content: Content) -> some View { content.fixedSize(horizontal: !type.isAccessibilitySize, vertical: false) }
}

/// A chip that toggles: quiet card fill when off, white with dark ink when on.
public struct VKChip: View {
    let title: String
    let on: Bool
    let action: () -> Void
    public init(_ title: String, on: Bool, action: @escaping () -> Void) {
        self.title = title; self.on = on; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .foregroundStyle(TSLook.on ? (on ? TS.sageText : TS.ink) : (on ? VK.ground : VK.ink))
                .padding(.horizontal, 14).frame(minHeight: 38)
                .background {
                    if TSLook.on { Capsule().fill(on ? TS.sageSoft : TS.well) }
                    else if on { Capsule().fill(VK.fg) }
                    else { Capsule().fill(VK.fg.opacity(0.085)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.12))) }
                }
        }
        .buttonStyle(VKPressStyle(tick: false))
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A tile with a glyph in a hue disc, a title and a short line — the "+" sheet's doors and every grid of choices.
public struct VKTile: View {
    let icon: String
    let hue: Color
    let title: String
    let sub: String?
    let action: () -> Void
    public init(icon: String, hue: Color, title: String, sub: String? = nil, action: @escaping () -> Void) {
        self.icon = icon; self.hue = hue; self.title = title; self.sub = sub; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                VKGlyphDisc(icon: icon, hue: hue)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if let sub {
                        Text(sub).font(.caption).foregroundStyle(VK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(14).frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .background { VKCardBackground(radius: 20) }
            .vkTint(hue, at: .topLeading, strength: 0.16, radius: 20)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(VKPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sub.map { "\(title) · \($0)" } ?? title)
        .accessibilityAddTraits(.isButton)
    }
}

/// A row's or tile's icon in a `size` square: the §12.6 glossy 3D icon (`VKGlossIcon`, the drawn `kaja-<art>` picture
/// when there is one, else the gloss stand-in over the glyph). Was the §11 hue-25 % disc until mezo-r36n9.288.25.
public struct VKGlyphDisc: View {
    let icon: String
    let hue: Color
    var size: CGFloat
    var art: String?
    public init(icon: String, hue: Color, size: CGFloat = 36, art: String? = nil) {
        self.icon = icon; self.hue = hue; self.size = size; self.art = art
    }
    public var body: some View {
        VKGlossIcon(symbol: icon, hue: hue, size: size * 0.5, art: art ?? VKArt.forSymbol[icon])
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The drawn picture (`kaja-<name>`, §12.6) a glyph stands in for outside the Kaja room. A missing asset falls back to
/// the gloss stand-in, so a name may be listed before its drawing ships.
public enum VKArt {
    public static let forSymbol: [String: String] = [
        // drawings that already ship (Kaja + Edzés sets)
        "drop.fill": "water", "wineglass.fill": "alcohol", "flame.fill": "macro-kcal", "bolt.fill": "edzes-bolt",
        "dumbbell.fill": "edzes-dumbbell", "figure.strengthtraining.traditional": "edzes-barbell",
        "figure.run": "edzes-run", "timer": "edzes-timer", "calendar": "edzes-calendar", "trophy.fill": "edzes-trophy",
        "star.fill": "edzes-star", "medal.fill": "edzes-medal", "sparkles": "edzes-spark", "note.text": "edzes-note",
        "checkmark": "edzes-check", "checkmark.circle.fill": "edzes-check", "forward.fill": "edzes-skip",
        "fork.knife": "meal-main", "cup.and.saucer.fill": "meal-breakfast", "mug.fill": "meal-drink",
        "book.closed.fill": "search-recipe", "cabinet.fill": "search-pantry", "leaf.fill": "plants",
        // slice B's non-Kaja set (mezo-r36n9.288.23, `Assets.xcassets/Ikon/kaja-ikon-*`, spec §12.6)
        "moon.fill": "ikon-sleep", "moon.zzz.fill": "ikon-sleep", "moon.stars.fill": "ikon-sleep",
        "heart.fill": "ikon-heart-rate", "waveform.path.ecg": "ikon-hrv", "figure.walk": "ikon-steps",
        "gauge.with.dots.needle.67percent": "ikon-load", "battery.100.bolt": "ikon-recovery",
        "scalemass.fill": "ikon-weight", "percent": "ikon-body-fat", "cup.and.heat.waves.fill": "ikon-caffeine",
        "pills.fill": "ikon-supplements", "checkmark.bubble.fill": "ikon-checkin", "checklist": "ikon-checkin",
        "book.fill": "ikon-journal", "square.and.pencil": "ikon-journal", "sunset.fill": "ikon-evening",
        "sunrise.fill": "ikon-morning", "camera.fill": "ikon-photo", "pencil": "ikon-text",
        "bubble.left.fill": "ikon-chat", "barcode.viewfinder": "ikon-barcode", "mic.fill": "ikon-mic",
        "figure.outdoor.cycle": "ikon-cycling", "figure.pool.swim": "ikon-swim", "figure.yoga": "ikon-yoga",
        "sportscourt.fill": "ikon-ball", "basketball.fill": "ikon-ball", "mountain.2.fill": "ikon-hike",
        "target": "ikon-target", "gearshape.fill": "ikon-gear", "bell.fill": "ikon-bell",
        "chart.line.uptrend.xyaxis": "ikon-trend", "bed.double.fill": "ikon-bed", "questionmark": "ikon-question",
    ]
}

/// A glass capsule that slides in from the top for 2.2 s („Víz · hozzáadva"), with a success haptic. With an action
/// („Visszavonom") it stays 6 s and the action is a white capsule at its end. The new look of `nkToast` (S6).
public struct VKToast: ViewModifier {
    @Binding var text: String?
    var action: String?
    var onAction: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let t = text {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").font(.subheadline).foregroundStyle(VK.better)
                            .accessibilityHidden(true)
                        Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                        if let action {
                            Button {
                                onAction()
                                withAnimation(.easeInOut) { text = nil }
                            } label: {
                                Text(action).font(.subheadline.weight(.bold)).foregroundStyle(VK.ground)
                                    .padding(.horizontal, 12).frame(minHeight: 32)
                                    .background(Capsule().fill(VK.fg))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.leading, 16).padding(.trailing, action == nil ? 16 : 6).frame(minHeight: 44)
                    // the glass is a background that takes no touches, so the action button gets its taps
                    .background { Color.clear.glassEffect(.regular, in: .capsule).allowsHitTesting(false) }
                    .padding(.top, 6).padding(.horizontal, 16)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .accessibilityElement(children: .combine)
                    .task(id: t) {
                        try? await Task.sleep(for: .seconds(action == nil ? 2.2 : 6))
                        withAnimation(.easeInOut) { if text == t { text = nil } }
                    }
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.8), value: text)
            .sensoryFeedback(.success, trigger: text) { _, new in new != nil }
    }
}

public extension View {
    func vkToast(_ text: Binding<String?>) -> some View { modifier(VKToast(text: text)) }
    func vkToast(_ text: Binding<String?>, action: String?, onAction: @escaping () -> Void) -> some View {
        modifier(VKToast(text: text, action: action, onAction: onAction))
    }
}

/// The „+" floating over a room page in the new look: a glass circle bottom-right.
public struct VKFloatingPlus: View {
    let raised: Bool
    let action: () -> Void
    public init(raised: Bool, action: @escaping () -> Void) { self.raised = raised; self.action = action }
    public var body: some View {
        VStack {
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                Button(action: action) {
                    Image(systemName: "plus").font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(TSLook.on ? TS.onSage : VK.ink)
                        .frame(width: 58, height: 58)
                        .background { if TSLook.on { Circle().fill(TS.sage) } }
                }
                .buttonStyle(.plain)
                .modifier(VKPlusGlass())
                .shadow(color: VK.shade(0.35), radius: 12, y: 4)
                .accessibilityLabel("Rögzítés")
            }
            .padding(.trailing, 20)
            .padding(.bottom, raised ? 78 : 18)
        }
    }
}

/// The floating plus's glass: the glass circle in the old look, nothing under Tengerszem (the sage disc is its own).
private struct VKPlusGlass: ViewModifier {
    func body(content: Content) -> some View {
        if TSLook.on { content } else { content.glassEffect(.regular.interactive(), in: .circle) }
    }
}

public extension View {
    /// How a new-look sheet is presented: the ground behind it, the large corner, the grabber.
    func vkSheetStyle(_ detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        presentationDetents(detents)
            .presentationBackground(VK.ground)
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
            .vkScheme()
    }
}
