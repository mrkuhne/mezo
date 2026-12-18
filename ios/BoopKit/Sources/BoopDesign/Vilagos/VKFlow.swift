import SwiftUI

/// The first-run and connect screens in the new look (S6 `mezo-r36n9.288.10`): a full-screen step with the lit head
/// (back, the crumb, the eyebrow, a bold title and its line) and the content on the ground. `NKFlowFrame`'s
/// behaviour, §11 dress.
public struct VKFlowFrame<Content: View>: View {
    let tone: VKHeroTone, crumb: String, eyebrow: String, title: String, sub: String
    let onBack: (() -> Void)?
    let page: Bool
    /// The character's picture under the words, standing on the head's lower edge; nil = words only.
    let scene: String?
    let content: Content
    public init(tone: VKHeroTone = .alvas, crumb: String, eyebrow: String, title: String, sub: String, onBack: (() -> Void)?, page: Bool = false,
                scene: String? = nil,
                @ViewBuilder content: () -> Content) {
        self.tone = tone; self.crumb = crumb; self.eyebrow = eyebrow; self.title = title; self.sub = sub
        self.onBack = onBack; self.page = page; self.scene = PCLook.scene(scene); self.content = content()
    }
    public var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                if page { pageHead } else { stepHead }
                VStack(spacing: 12) { content }
                    .padding(.horizontal, 16).padding(.bottom, 60)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: page ? onBack : nil)
        .vkScheme()
    }

    /// One step of a flow: the crumb over a centred question.
    private var stepHead: some View {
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
            .padding(.horizontal, 24).padding(.top, scene == nil ? 34 : 18).padding(.bottom, scene == nil ? 34 : 18)
            if let scene { PCHeadFigure(scene, height: 164, maxWidth: 230) }
        }
        .frame(maxWidth: .infinity)
        .background { VKHeroPanel(tone: tone) }
    }

    /// A pushed page rather than a step (mezo-r36n9.405): the shared head, then the sentence.
    private var pageHead: some View {
        VStack(alignment: .leading, spacing: 14) {
            VKPageHead(title, line: eyebrow)
            if !sub.isEmpty {
                Text(sub).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6).padding(.horizontal, 16).padding(.bottom, 24)
        .background { VKHeroPanel(tone: tone) }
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
                                .background(Capsule().fill(t.warn ? VK.worse.opacity(0.14) : VK.fg.opacity(0.08)))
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

/// A text field in the new look: the label above, a quiet card-fill box, the problem in the worse colour under it.
public struct VKField: View {
    let label: String
    @Binding var text: String
    let kind: LagyField.Kind, content: UITextContentType?, problem: String?
    public init(_ label: String, text: Binding<String>, kind: LagyField.Kind = .name, content: UITextContentType? = nil, problem: String? = nil) {
        self.label = label; self._text = text; self.kind = kind; self.content = content; self.problem = problem
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            Group {
                if kind == .password { SecureField("", text: $text) } else { TextField("", text: $text) }
            }
            .font(.body).foregroundStyle(VK.ink).tint(VK.fg)
            .keyboardType(kind == .email ? .emailAddress : (kind == .code ? .asciiCapable : .default))
            .textContentType(content)
            .textInputAutocapitalization(kind.capitalizesWords ? .words : .never)
            .autocorrectionDisabled(kind.autocorrectionDisabled)
            .padding(.horizontal, 16).frame(minHeight: 52)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(problem == nil ? VK.fg.opacity(0.12) : VK.worse.opacity(0.9), lineWidth: 1))
            .accessibilityLabel(label)
            if let problem {
                Text(problem).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A full screen on the ground with a soft lit top (sign-in, the greeting, offline) and an optional way back.
public struct VKScreen<Content: View>: View {
    let tone: VKHeroTone, onBack: (() -> Void)?, content: Content
    public init(tone: VKHeroTone = .ma, onBack: (() -> Void)?, @ViewBuilder content: () -> Content) {
        self.tone = tone; self.onBack = onBack; self.content = content()
    }
    public var body: some View {
        ZStack(alignment: .topLeading) {
            VK.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                VKHeroPanel(tone: tone).frame(height: 380)
                    .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
                Spacer(minLength: 0)
            }
            .ignoresSafeArea()
            ScrollView { content.padding(.horizontal, 20).padding(.bottom, 40) }
                .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            if let onBack {
                VKCloseButton(symbol: "chevron.left", label: "Vissza", action: onBack).padding(.leading, 16).padding(.top, 4)
            }
        }
        .vkScheme()
    }
}
