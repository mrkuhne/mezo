import SwiftUI

/// The first-run and connect screens in the new look (S6 `mezo-r36n9.288.10`): a full-screen step with the lit head
/// (back, the crumb, the eyebrow, a bold title and its line) and the content on the ground. `NKFlowFrame`'s
/// behaviour, §11 dress.
public struct VKFlowFrame<Content: View>: View {
    let tone: VKHeroTone, crumb: String, eyebrow: String, title: String, sub: String
    let onBack: (() -> Void)?
    let content: Content
    public init(tone: VKHeroTone = .alvas, crumb: String, eyebrow: String, title: String, sub: String, onBack: (() -> Void)?,
                @ViewBuilder content: () -> Content) {
        self.tone = tone; self.crumb = crumb; self.eyebrow = eyebrow; self.title = title; self.sub = sub
        self.onBack = onBack; self.content = content()
    }
    public var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                VStack(spacing: 0) {
                    HStack {
                        if let onBack { VKCloseButton(symbol: "chevron.left", label: "Vissza", action: onBack) }
                        else { Color.clear.frame(width: 44, height: 44) }
                        Spacer()
                        Text(crumb).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.horizontal, 16).padding(.top, 8)
                    VStack(spacing: 8) {
                        Text(eyebrow).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Text(title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                            .minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                        Text(sub).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 24).padding(.top, 34).padding(.bottom, 34)
                }
                .frame(maxWidth: .infinity)
                .background { VKHeroPanel(tone: tone) }
                VStack(spacing: 12) { content }
                    .padding(.horizontal, 16).padding(.bottom, 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

/// A small chip under a row's title ("alvás, mozgás, pulzus"); `warn` in the worse colour.
public struct VKTag: Hashable, Sendable {
    public let text: String
    public let warn: Bool
    public init(_ text: String, warn: Bool = false) { self.text = text; self.warn = warn }
}

/// A card row: a lit glyph, the title and its chips, an optional chevron (`NKRow`'s shape).
public struct VKTagRow: View {
    let icon: String, hue: Color, title: String, tags: [VKTag], chevron: Bool
    public init(icon: String, hue: Color, title: String, tags: [VKTag] = [], chevron: Bool = false) {
        self.icon = icon; self.hue = hue; self.title = title; self.tags = tags; self.chevron = chevron
    }
    public var body: some View {
        HStack(spacing: 14) {
            VKGlyphDisc(icon: icon, hue: hue, size: 42)
            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !tags.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(tags, id: \.self) { t in
                            Text(t.text).font(.caption.weight(.semibold))
                                .foregroundStyle(t.warn ? VK.worse : VK.ink2)
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Capsule().fill(t.warn ? VK.worse.opacity(0.14) : .white.opacity(0.08)))
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                }
            }
            Spacer(minLength: 6)
            if chevron { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKCardBackground() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
