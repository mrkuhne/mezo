import SwiftUI
import BoopCore
import BoopDesign

/// Boop's Markdown as the chat shows it (mezo-r36n9.318): headings, bullet and numbered lists, **bold** and *italic*
/// without the raw marks. `cursor` adds the orange caret while the answer is still arriving.
struct ChatRichText: View {
    let text: String
    var cursor = false

    var body: some View {
        let blocks = ChatText.blocks(text)
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                line(block, last: i == blocks.count - 1)
            }
            if blocks.isEmpty && cursor { caret }
        }
        .foregroundStyle(VK.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(ChatText.plain(text))
    }

    @ViewBuilder private func line(_ block: ChatTextBlock, last: Bool) -> some View {
        switch block {
        case .heading(let s):
            styled(s, last: last).font(.headline).padding(.top, 4).accessibilityAddTraits(.isHeader)
        case .paragraph(let s):
            styled(s, last: last).font(.body).lineSpacing(4)
        case .bullet(let s):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("•").font(.body.weight(.bold)).foregroundStyle(VK.terheles)
                styled(s, last: last).font(.body).lineSpacing(4)
            }
        case .numbered(let n, let s):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(n).").font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink3)
                styled(s, last: last).font(.body).lineSpacing(4)
            }
        }
    }

    private func styled(_ s: String, last: Bool) -> Text {
        let body = Text(ChatText.inline(s))
        return cursor && last ? body + Text(" ▍").foregroundStyle(VK.terheles) : body
    }

    private var caret: some View { Text("▍").foregroundStyle(VK.terheles) }
}
