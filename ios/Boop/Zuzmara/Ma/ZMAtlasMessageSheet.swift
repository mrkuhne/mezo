import SwiftUI
import BoopCore
import BoopDesign

/// Atlas's whole morning message in Atlas · Zúzmara (mezo-r36n9.439): the Ma window card shows only the headline, a tap
/// opens this sheet — the headline and every paragraph of the brief in serif — and a round button goes on into the chat.
struct ZMAtlasMessageSheet: View {
    let headline: String
    let texts: [String]
    let onChat: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var paragraphs: [String] { texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    ZMGlyphView(.atlas, size: 18).foregroundStyle(ZM.glacier)
                    Text("Atlas").font(.caption.weight(.semibold)).foregroundStyle(ZM.ink2)
                    Spacer(minLength: 8)
                    ZMCoinButton(.close, label: "Bezárom") { dismiss() }
                }
                Text(headline.isEmpty ? "Atlas üzenete" : headline)
                    .font(.system(.title, design: .serif).weight(.medium)).foregroundStyle(ZM.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, t in
                    Text(t).font(.system(.body, design: .serif)).foregroundStyle(ZM.ink)
                        .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer(minLength: 0)
                    ZMRoundButton(.chevron, label: "Tovább a beszélgetésre", hint: "Megnyitja a beszélgetést Atlasszal",
                                  kind: .prominent, action: onChat)
                }
            }
            .padding(.horizontal, ZM.margin)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background { ZMGround() }
    }
}
