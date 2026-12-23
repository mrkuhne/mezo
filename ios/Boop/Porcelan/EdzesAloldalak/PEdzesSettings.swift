import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Edzés room's small sheets (row 17): „Mi van a termemben" (with „Pihenő vége" behind it),
// „Pihenő vége" itself and „Melyik napot csinálod ma?". Each is an extension of the old sheet: the same state, the same
// editor, the same writes; only the face differs. Eyebrows that repeated the title („Edzés · beállítások",
// „Másik nap") left; the canon's sheet frame has none.

// MARK: - Mi van a termemben

extension GymSheet {
    var porcelainFace: some View {
        PCSheetPage("Mi van a termemben", scene: "terem", onClose: { dismissSheet() }) {
            if editor.failed {
                PAloldalRetry(text: "Nem sikerült elmenteni.") { Task { await editor.retry() } }
            }
            if editor.loaded || editor.loading {
                pSwitches
                pMissing
            } else if !editor.failed {
                PAloldalRetry(text: "Most nem érem el a termed beállításait.") { Task { await editor.retry() } }
                pGymNote
            }
            pRestEndDoor
        }
        .sheet(isPresented: $showRestEnd) {
            if let key = ReminderHub.userKey {
                RestEndSheet(hue: hue, userKey: key, onChanged: { Task { await ReminderHub.restEnd?.modeChanged() } })
                    .pcNarrow()
            }
        }
    }

    private var pSwitches: some View {
        VStack(alignment: .leading, spacing: 10) {
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(EquipmentKind.allCases.enumerated()), id: \.element) { i, kind in
                        if i > 0 { PCRule() }
                        PCSwitchRow(kind.label, isOn: Binding(get: { editor.isOn(kind) },
                                                              set: { on in Task { await editor.setKind(kind, on: on) } }))
                            .disabled(!editor.loaded || editor.loading)
                            .frameProbe("gym.\(kind.label)")
                    }
                }
            }
            pGymNote
        }
    }

    private var pGymNote: some View {
        PCSheetNote("Amíg nem szólsz, mindent elérhetőnek veszek. Amit kikapcsolsz, azt cserénél nem ajánlom, de a teljes listából továbbra is választhatod.")
    }

    private var pMissing: some View {
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("Ami konkrétan hiányzik")
            if gone.isEmpty {
                PCWell {
                    Text("Még semmi. Ha egy gép nincs meg nálatok, cserénél az „ehhez nincs eszközöm” gombbal jelezheted, és ide kerül.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(gone.enumerated()), id: \.element.id) { i, e in
                            if i > 0 { PCRule() }
                            HStack(spacing: 10) {
                                Text(e.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                PCRoundButton("arrow.uturn.backward", label: "\(e.name): mégis van", size: 36) {
                                    Task { await editor.restore(e.id) }
                                }
                                .frameProbe("gym.restore.\(e.name)")
                            }
                            .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 6)
                            .frame(minHeight: 56)
                        }
                    }
                }
            }
        }
    }

    /// „Pihenő vége" had no door in either look (its only one sat on the old area page): it lives with the room's other
    /// setting now.
    @ViewBuilder private var pRestEndDoor: some View {
        if ReminderHub.userKey != nil {
            PCTray {
                Button { showRestEnd = true } label: {
                    PCShelfRow(symbol: "timer", hue: PAloldal.hue, title: "Pihenő vége",
                               line: "Mi szóljon, ha lezárt telefonnál lejár a pihenő", opens: true)
                }
                .buttonStyle(PCPress())
                .frameProbe("gym.restEnd")
            }
        }
    }
}

// MARK: - Pihenő vége

extension RestEndSheet {
    var porcelainFace: some View {
        PCSheetPage("Pihenő vége", scene: "szunet", onClose: { dismissSheet() }) {
            Text("Mi szóljon, ha lezárt telefonnál lejár a pihenő?")
                .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            PCTray {
                VStack(spacing: 0) {
                    pChoice(.vibrate, "bell.fill", "Rezgés és rövid hang", "Alapból ez. Némított telefonon csak rezeg.")
                    PCRule(inset: 66)
                    pChoice(.alarm, "clock.fill", "Ébresztő", "Mint egy időzítő: egész képernyő, némításon is szól. Zsebben is észreveszed.")
                }
            }
            .sensoryFeedback(.selection, trigger: mode)
            if denied {
                Text("Az ébresztő nincs engedélyezve: a Beállításokban kapcsolhatod be.")
                    .font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
            PCSheetNote("Ha nyitva van az edzés a képernyőn, nem szól semmi: ott látod a számlálót.")
        }
    }

    private func pChoice(_ m: RestEndMode, _ symbol: String, _ title: String, _ line: String) -> some View {
        let on = mode == m
        return Button { choose(m) } label: {
            PCShelfRow(symbol: symbol, hue: PAloldal.hue, title: title, line: line) { PAloldalRadio(on: on) }
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .frameProbe("restend.\(title)")
    }
}

/// The chosen one of a few: a filled action-coloured tick, the others an empty well.
struct PAloldalRadio: View {
    let on: Bool
    var body: some View {
        ZStack {
            if on {
                Circle().fill(PC.action)
                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
            } else {
                PCPressed(radius: 13)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

// MARK: - Melyik napot csinálod ma?

extension OtherDaySheet {
    var porcelainFace: some View {
        PCSheetPage("Melyik napot csinálod ma?", scene: "naptar", onClose: { dismissSheet() }) {
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(choices.enumerated()), id: \.element.id) { i, c in
                        if i > 0 { PCRule(inset: 66) }
                        Button { onPick(c.id) } label: { pRow(c) }
                            .buttonStyle(PCPress())
                            .frameProbe("other.\(c.title)")
                    }
                }
            }
            PCSheetNote("A választott nap terve indul, a mai nap a héten nyitva marad: később ugyanitt megcsinálhatod.")
        }
        .environment(\.pcSkin, .edzes)
    }

    private func pRow(_ c: OtherDayChoice) -> some View {
        HStack(spacing: 12) {
            PCGlyphSeat("calendar", hue: PAloldal.hue, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(vkSentence(c.weekday)) · \(c.when == .missed ? "kimaradt" : "később")")
                    .font(PCFont.label).foregroundStyle(c.when == .missed ? PAloldal.hue.text : PC.ink3)
                Text(c.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if !c.muscle.isEmpty {
                    Text(c.muscle).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ma ezt a napot csinálod")
    }
}
