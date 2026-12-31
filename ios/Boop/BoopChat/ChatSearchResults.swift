import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.315: what the conversation list shows while he searches (the approved spike) — the messages that
/// contain the words, then quietly the ones about the same thing. A tap opens the conversation at that message.
struct ChatSearchResults: View {
    let model: ChatSearchModel
    let title: (ChatSearchHit) -> String
    let onOpen: (ChatSearchHit) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.phase == .done && model.words.isEmpty && model.similar.isEmpty {
                Text("Nincs találat erre: „\(model.shownQuery)”").font(.footnote).foregroundStyle(VK.ink3).padding(.top, 6)
            }
            if !model.words.isEmpty {
                head("Találatok")
                ForEach(model.words) { row($0) }
            }
            if !model.similar.isEmpty {
                head("Hasonló téma").padding(.top, model.words.isEmpty ? 0 : 8)
                ForEach(model.similar) { row($0) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func head(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).padding(.top, 6)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ hit: ChatSearchHit) -> some View {
        let name = title(hit)
        let when = ChatDrawer.when(hit.at)
        return Button { onOpen(hit) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.styled(hit)).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(typeSize.isAccessibilitySize ? 8 : 3)
                    .multilineTextAlignment(.leading)
                Text(when.isEmpty ? name : "\(name) · \(when)").font(.footnote).foregroundStyle(VK.ink3).lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
            .padding(.vertical, 10).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.fg.opacity(0.06)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
        .accessibilityLabel(when.isEmpty ? "Találat: \(hit.snippet). \(name)" : "Találat: \(hit.snippet). \(name), \(when)")
    }

    /// The snippet with every match bold and bright.
    static func styled(_ hit: ChatSearchHit) -> AttributedString {
        var text = AttributedString(hit.snippet)
        for range in hit.highlightRanges {
            guard let lower = AttributedString.Index(range.lowerBound, within: text),
                  let upper = AttributedString.Index(range.upperBound, within: text) else { continue }
            text[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
            text[lower..<upper].foregroundColor = VK.ink
        }
        return text
    }
}
