import SwiftUI
import BoopCore
import BoopDesign

/// **The swap's own part of the finder, in Porcelán** (row 17): under the title, the same two chips („ehhez nincs
/// eszközöm", „nem esik jól") with the gym as a small door beside them (it was the text link „Mi van a termemben ›"),
/// the kind picker, the note with its undo, and the scope sentence. Same state and the same server calls as the old
/// slot: this is an extension of `SwapSheet`.
extension SwapSheet {
    var porcelainTop: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { pChips; Spacer(minLength: 0); pGymDoor }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) { pChips }
                    pGymDoor
                }
                VStack(alignment: .leading, spacing: 8) { pChips; pGymDoor }
            }
            if let asking { pAskPick(asking) }
            if let note { pNote(note) }
            PCSheetNote(wholeBlock ? "A csere a mezociklus végéig szól: a nap minden további alkalmán ez lesz."
                                   : "A csere csak a mai edzésre szól, a mezociklusod nem változik.")
        }
    }

    /// The chips need the outgoing exercise's catalogue row; a custom exercise has none, and then neither has anything
    /// true to say. Without suggestions a chip would change nothing he can see: dimmed and silent then.
    @ViewBuilder private var pChips: some View {
        if let out = outRow {
            let edit = missingEdit(for: out)
            let lacking = actions.gym().lacks(out)
            let sore = discomfortPending ?? actions.discomforted(exerciseId)
            let off = failed || swapping
            Group {
                if edit != nil || lacking {
                    PCChip("ehhez nincs eszközöm", selected: lacking || asking != nil) { guarded { await toggleEquipment(out) } }
                        .frameProbe("swap.chip.ehhez nincs eszközöm")
                }
                PCChip("nem esik jól", selected: sore) { guarded { await toggleDiscomfort(!sore) } }
                    .frameProbe("swap.chip.nem esik jól")
            }
            .lineLimit(1...3).fixedSize(horizontal: false, vertical: true)
            .disabled(off || busy)
            .opacity(off ? 0.4 : 1)
        }
    }

    private var pGymDoor: some View {
        PKozbenQuickButton(symbol: "gearshape.fill", label: "Mi van a termemben", action: openGym)
            .frameProbe("swap.gym")
    }

    private func pAskPick(_ kinds: [EquipmentKind]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Melyik hiányzik a termedből?").font(PCFont.body).foregroundStyle(PC.ink2)
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(kinds.enumerated()), id: \.element) { i, k in
                        if i > 0 { PCRule() }
                        Button {
                            if let out = outRow { guarded { await apply(.kind(k), out) } }
                        } label: {
                            PCShelfRow(title: k.label, opens: true)
                        }
                        .buttonStyle(PCPress())
                        .disabled(busy || failed)
                    }
                }
            }
        }
    }

    /// The line and its round undo side by side; a long kind name puts the undo under it.
    private func pNote(_ text: String) -> some View {
        PCWell {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { pNoteText(text); Spacer(minLength: 4); pUndo }
                VStack(alignment: .leading, spacing: 8) { pNoteText(text); pUndo }
            }
        }
    }

    private func pNoteText(_ text: String) -> some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var pUndo: some View {
        if let undo {
            PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 36) {
                guarded {
                    if let problem = await undo() { note = problem; return }
                    note = nil; self.undo = nil
                    await refresh()
                }
            }
            .disabled(busy).opacity(busy ? 0.45 : 1)
        }
    }
}
