import SwiftUI
import BoopCore
import BoopDesign

/// „Mire alapozom" in Porcelán: how often the pattern held (a drawn row of marks), the detail, the evidence lines and
/// the rule of the answer — the same content as the old evidence sheet.
struct PAHetedEvidenceSheet: View {
    let ask: AHetedAsk
    let onClose: () -> Void

    var body: some View {
        PCSheetPage(ask.title, scene: "tervez", onClose: onClose) {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mire alapozom").font(PCFont.label).foregroundStyle(ask.pcHue.text).textCase(.uppercase).tracking(0.6)
                        .accessibilityAddTraits(.isHeader)
                    if ask.hits + ask.misses > 0 {
                        Text("\(ask.hits + ask.misses) alkalomból \(ask.hits)-szer volt igaz").font(PCFont.tile).foregroundStyle(PC.ink)
                        HStack(spacing: 4) {
                            ForEach(0..<min(ask.hits + ask.misses, 30), id: \.self) { i in
                                RoundedRectangle(cornerRadius: 4).fill(i < ask.hits ? PC.better : PC.hairline).frame(height: 22)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    if let d = ask.detail {
                        Text(d).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                    }
                    ForEach(ask.evidence, id: \.self) { e in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle().fill(PC.better).frame(width: 6, height: 6).accessibilityHidden(true)
                            Text(e).fixedSize(horizontal: false, vertical: true)
                        }
                        .font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    if ask.hits + ask.misses == 0 && ask.evidence.isEmpty {
                        Text("Ezt még kevés alkalom mutatja, ezért kérdezlek: ha figyeljük, a következő hetekben megnézem, igaz-e.")
                            .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            PCSheetNote("Ha rólad szól, jelöld igaznak: beépítem a tanácsaimba. Ha nem, nem hozom elő többet.")
        }
    }
}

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
    }
}
