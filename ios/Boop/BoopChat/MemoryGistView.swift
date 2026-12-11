import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.379: one memory's text. A past conversation reads as a dialogue — „Te” and „Boop” above each turn —
/// never as one block with „Felhasználó:” and „Mezo:” inside it.
struct MemoryGistView: View {
    let kind: String
    let gist: String

    var body: some View {
        let turns = ChatMemoryText.turns(ChatMemoryText.readable(kind: kind, gist))
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(turns.enumerated()), id: \.offset) { _, turn in
                VStack(alignment: .leading, spacing: 4) {
                    if let speaker = turn.speaker {
                        Text(speaker.label)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(speaker == .boop ? VK.alvas2 : VK.ink2)
                            .accessibilityHidden(true)
                    }
                    ChatRichText(text: turn.text)
                }
                .padding(.leading, turn.speaker == .boop ? 10 : 0)
                .overlay(alignment: .leading) {
                    if turn.speaker == .boop {
                        Capsule().fill(VK.alvas2.opacity(0.5)).frame(width: 2).accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(turn.speaker.map { "\($0.label): " + ChatText.plain(turn.text) } ?? ChatText.plain(turn.text))
            }
        }
    }
}
