import SwiftUI
import BoopCore
import BoopDesign

/// „Pontosítom": his own wording of a fact or a life event — the old sheet's field (prefilled with the fact), and
/// „Megjegyzem" as the sheet's one filled action, off while the field is empty.
struct PAHetedRefineSheet: View {
    let ask: AHetedAsk
    let onSave: (String) -> Void
    let onClose: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        PCSheetPage("Hogyan igaz?", scene: "beszelget", figureShown: !focused, onClose: onClose) {
            PCWell(padding: PC.tilePadding) {
                TextField("Írd le a saját szavaiddal", text: $text, prompt: Text("Írd le a saját szavaiddal").foregroundStyle(PC.ink3),
                          axis: .vertical)
                    .lineLimit(2...5).font(.system(.body, design: .rounded)).foregroundStyle(PC.ink).tint(PC.action)
                    .focused($focused)
            }
        } foot: {
            PCSheetFoot("Megjegyzem", disabled: words.isEmpty) {
                guard !words.isEmpty else { return }
                onSave(words); onClose()
            }
        }
        .onAppear { text = ask.title }
        // the server takes at most this much; a longer text would come back refused and be lost
        .onChange(of: text) { _, new in if new.count > 500 { text = String(new.prefix(500)) } }
    }
}
