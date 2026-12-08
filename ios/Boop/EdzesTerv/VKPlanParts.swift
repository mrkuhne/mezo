import SwiftUI
import BoopCore
import BoopDesign

// The Edzés deep screens' shared pieces in the Világos look (S6 step 10d, `mezo-r36n9.288.10`): a Dynamic Type font
// that keeps the old call sites' point sizes as a starting point, the card with its quiet title, the empty line and a
// sentence-case label. Nothing here is a new visual idea — it is the kit's tokens in the builder's shape.

/// Maps a design point size onto a Dynamic Type text style (system font, sentence-case labels; no serif, no Outfit).
private struct PlanScaledFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    private var style: Font.TextStyle {
        // The old all-caps mono labels (9–11 pt) become sentence-case footnotes.
        let s = design == .monospaced && size < 12 ? size + 2 : size
        switch s {
        case ..<10.5: return .caption2
        case ..<12.5: return .caption
        case ..<14: return .footnote
        case ..<15.5: return .subheadline
        case ..<17: return .callout
        case ..<18.5: return .headline
        case ..<21: return .title3
        case ..<26: return .title2
        case ..<32: return .title
        default: return .largeTitle
        }
    }

    func body(content: Content) -> some View {
        let d: Font.Design = size >= 19 ? .rounded : .default
        content
            .font(.system(style, design: design == .monospaced ? .default : d).weight(weight == .regular && size >= 19 ? .semibold : weight))
            .monospacedDigit()
    }
}

extension View {
    /// A Dynamic Type system font picked by the old design size.
    func planFont(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(PlanScaledFont(size: size, weight: weight, design: design))
    }
}

/// The builder's accents in the training hue.
enum PlanInk {
    static let accent = VK.terheles2
    static let fill = VK.terheles
    static let warn = VK.terheles2
    static let good = VK.better
    static let bad = VK.worse
}

/// A card with a quiet sentence-case title (and a trailing note) — replaces `NKSectionCard`.
struct PlanCard<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: Content
    init(_ title: String, trailing: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.trailing = trailing; self.content = content()
    }
    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(VK.ink3) }
                }
                content
            }
        }
    }
}

/// The quiet „nothing here" line — replaces `NKNoFreshData`.
struct PlanNoData: View {
    let line: String
    init(_ line: String) { self.line = line }
    var body: some View {
        Text(line).font(.footnote).foregroundStyle(VK.ink3)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
    }
}

/// A small sentence-case label above a group inside a sheet or card.
struct PlanLabel: View {
    let text: String
    var color: Color = VK.ink2
    init(_ text: String, color: Color = VK.ink2) { self.text = text; self.color = color }
    var body: some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(color)
            .accessibilityAddTraits(.isHeader)
    }
}
