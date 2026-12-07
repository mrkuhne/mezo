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
        .preferredColorScheme(.dark)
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

/// The two buttons of the new look: primary = white capsule, dark ink; secondary = glass capsule, white ink.
public struct VKButton: View {
    let title: String
    let primary: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    public init(_ title: String, primary: Bool = true, action: @escaping () -> Void) {
        self.title = title; self.primary = primary; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold))
                .foregroundStyle(primary ? VK.ground : VK.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background {
                    if primary { Capsule().fill(.white) }
                    else { Capsule().fill(.white.opacity(0.001)).glassEffect(.regular.interactive(), in: .capsule) }
                }
                .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
    }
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
                .foregroundStyle(on ? VK.ground : VK.ink)
                .padding(.horizontal, 14).frame(minHeight: 38)
                .background {
                    if on { Capsule().fill(.white) }
                    else { Capsule().fill(.white.opacity(0.085)).overlay(Capsule().strokeBorder(.white.opacity(0.12))) }
                }
        }
        .buttonStyle(.plain)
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
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sub.map { "\(title) · \($0)" } ?? title)
        .accessibilityAddTraits(.isButton)
    }
}

/// A filled glyph in a hue-25 % disc with a soft glow of the hue — the timeline's icon language (spec §11).
public struct VKGlyphDisc: View {
    let icon: String
    let hue: Color
    var size: CGFloat
    public init(icon: String, hue: Color, size: CGFloat = 36) { self.icon = icon; self.hue = hue; self.size = size }
    public var body: some View {
        Image(systemName: icon).font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(hue)
            .frame(width: size, height: size)
            .background(Circle().fill(hue.opacity(0.25)))
            .shadow(color: hue.opacity(0.35), radius: 8)
            .accessibilityHidden(true)
    }
}
