import SwiftUI
import BoopCore
import BoopDesign

/// Lezárás: an optional own evaluation, then the red button; the zárójelentés opens after it
/// (mezo-r36n9.177, spike `MezoCloseSheetSpike`).
struct MezoCloseSheet: View {
    let card: MezoCard
    let model: MezociklusokModel
    let hue: Hue
    let onClosed: (WireBlock) -> Void
    let onCancel: () -> Void
    @State private var note = ""
    @FocusState private var noteFocused: Bool

    var body: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Mezociklus · lezárás", title: "Lezárod a „\(card.title)” mezociklust?",
                     closable: !model.busy) {
            Text("Most a \(card.currentWeek). hétnél tartasz \(mezoOf(card.weeks)). A zárójelentés a mostani állapotot rögzíti, Boop pár perc múlva hozzáírja az értékelését.")
                .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            // Edzés redesign (spec 2026-11-27 §5.4, mezo-r36n9.197.4): the evaluation is its own card.
            VKGlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Saját értékelés · nem kötelező").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        .accessibilityHidden(true)
                    TextField("Hogy sikerült? (nem kötelező)", text: $note, axis: .vertical)
                        .lineLimit(3...6).font(.body).foregroundStyle(VK.ink)
                        .focused($noteFocused)
                        .padding(14).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.07)))
                        .accessibilityLabel("Saját értékelés, nem kötelező")
                }
            }
            if let error = model.lastError {
                Text(error).font(.footnote).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            MezoButton(title: "Lezárás", style: .destructive, busy: model.busy) {
                noteFocused = false
                Task { if let closed = await model.close(running: card, selfEval: note) { onClosed(closed) } }
            }
            .disabled(model.busy)
            MezoButton(title: "Mégse", style: .secondary, action: onCancel)
                .disabled(model.busy)
        }
        .scrollDismissesKeyboard(.interactively)
        .interactiveDismissDisabled(model.busy)
    }
}
