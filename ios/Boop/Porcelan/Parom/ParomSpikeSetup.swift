#if DEBUG
import SwiftUI
import BoopDesign

// ATLAS · Párom — THROWAWAY look spike (mezo-r36n9.607.1): the door on the account sheet and the setup, step by step.

/// The account sheet with the one new row. In the build this is one row in `PAccountSheet`; here a stand-in with the
/// sheet's own parts, so the still shows where the door is.
struct PSAccountSheetStill: View {
    /// Opens the setup at once on this step (stills); nil = the sheet itself.
    let step: Int?
    /// The sheet's X: back to where it was opened from.
    var onClose: () -> Void = {}
    var onDone: () -> Void = {}
    @State private var setup = false
    @State private var movement = true

    var body: some View {
        PCSheetPage("A fiókod", scene: "profil", onClose: onClose) {
            PCWell(padding: PC.tilePadding) {
                HStack(spacing: 14) {
                    Text("M").font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .frame(width: 54, height: 54).background { PCRaised(radius: 27) }.accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Minta Márk").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("mark@pelda.hu").font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            PCTray {
                Button {} label: {
                    PCShelfRow(symbol: "brain", title: "Mit tud rólam Atlas", line: "Amit megjegyeztem rólad, és hol használom", opens: true)
                }
                .buttonStyle(PCPress())
            }
            PCTray {
                Button { setup = true } label: {
                    PCShelfRow(symbol: "heart.circle.fill", title: "Párom", line: "Naponta egy ötlet, a párod ciklusához igazítva", opens: true)
                }
                .buttonStyle(PCPress())
            }
            PCTray {
                PCSwitchRow("Mozgás észlelése", line: "Rákérdezek arra a mozgásodra, amit nem rögzítettél, értesítésben is.",
                            symbol: "figure.walk", isOn: $movement)
            }
        }
        .fullScreenCover(isPresented: $setup) {
            PSSetup(start: step ?? 0, onClose: { setup = false }, onDone: { setup = false; onDone() })
        }
        .onAppear { if step != nil { setup = true } }
    }
}

/// The setup (spec §4): who · the partner knows · the last start day · regular or not · what this is not.
/// One question a page, back on every page (`kanon.md` §10, step run).
struct PSSetup: View {
    let start: Int
    let onClose: () -> Void
    let onDone: () -> Void
    @State private var step = 0
    @State private var existing = true
    @State private var name = ""
    @State private var knows = false
    @State private var day = Date()
    /// 0 today · 1 yesterday · 2 another day; nil = nothing picked yet, so nothing is saved by tapping through.
    @State private var dayPick: Int? = nil
    @State private var regular: Bool? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    private var who: String { existing ? PSFix.name : (name.isEmpty ? "a párod" : name) }
    private func mark(_ i: Int) -> PCStepMark { PCStepMark(chapter: i, of: 5, fraction: 1, name: "Párom beállítása") }
    private func back() { if step == 0 { onClose() } else if step == 4 && regular == false { step = 2 } else { step -= 1 } }

    var body: some View {
        Group {
            switch step {
            case 0: whoStep
            case 1: knowsStep
            case 2: regularStep
            case 3: dayStep
            default: noteStep
            }
        }
        .environment(\.pcStepClose, PCStepClose(onClose))
        .environment(\.pcSkin, .parom)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)   // above it the control leaves the first screen on the SE
        .onAppear { step = start; if start > 1 { knows = true }; if start > 2 { regular = true } }
    }

    private var whoStep: some View {
        PCStepPage("Ki a párod?", mark: mark(0), onBack: back) {
            PCTray {
                choice(PSFix.name, line: "Ő már a párodként szerepel nálam", picked: existing) { existing = true }
                PCRule()
                choice("Valaki más", line: nil, picked: !existing) { existing = false }
            }
            if !existing {
                PCFieldTray { PCField("Hogy hívják?", text: $name, kind: .name, last: true) }
            }
        } foot: {
            PCStepFoot("Tovább", disabled: !existing && name.trimmingCharacters(in: .whitespaces).isEmpty) { step = 1 }
        }
    }

    private func choice(_ title: String, line: String?, picked: Bool, _ pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            PCShelfRow(title: title, line: line) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(picked ? PC.action : PC.ink3).accessibilityHidden(true)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private var knowsStep: some View {
        PCStepPage("Tud róla \(who)?",
                   why: "A kezdőnapokat te írod be helyette, ezért csak akkor kezdem el, ha tud róla.",
                   mark: mark(1), onBack: back) {
            PCTray { PCSwitchRow("Tud róla, és rendben van vele", isOn: $knows) }
        } foot: {
            PCStepFoot("Tovább", disabled: !knows) { step = 2 }
        }
    }

    private var dayStep: some View {
        PCStepPage("Mikor jött meg neki legutóbb?",
                   why: "Elég a kezdőnap. Korábbiakat később is beírhatsz.",
                   mark: mark(3), onBack: back) {
            PSDayChips(pick: $dayPick)
            if dayPick == 2 {
                PCWell(padding: 8) {
                    DatePicker("Kezdőnap", selection: $day.haptic(), in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical).tint(PC.action).labelsHidden()
                }
            }
        } foot: {
            PCStepFoot("Tovább", disabled: dayPick == nil, quiet: "Nem tudom", onQuiet: { step = 4 }) { step = 4 }
        }
    }

    private var regularStep: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return PCStepPage("Rendszeres a ciklusa?",
                          why: "Ha nem, szakasz és becslés nélkül adok ötleteket.",
                          mark: mark(2), onBack: back) {
            row {
                gate("Igen, nagyjából", symbol: "checkmark", picked: regular == true) { regular = true }
                gate("Nem rendszeres", symbol: "xmark", picked: regular == false) { regular = false }
            }
        } foot: {
            PCStepFoot("Tovább", disabled: regular == nil) { step = regular == true ? 3 : 4 }
        }
    }

    /// A yes/no gate: two big raised tiles, the picked one pressed in.
    private func gate(_ title: String, symbol: String, picked: Bool, _ pick: @escaping () -> Void) -> some View {
        let big = typeSize.isAccessibilitySize
        let stack = big ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 12))
        return Button(action: pick) {
            stack {
                Image(systemName: symbol).font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(picked ? PC.onAction : PC.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(picked ? PC.action : Color.white.opacity(0.10)))
                    .accessibilityHidden(true)
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: big ? 64 : 124, alignment: big ? .leading : .center)
            .padding(.horizontal, big ? 16 : 10).padding(.vertical, 14)
            .background { if picked { PCPressed(radius: PC.tileRadius) } else { PCRaised() } }
        }
        .buttonStyle(PCPress())
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private var noteStep: some View {
        PCStepPage("Mielőtt elkezdjük", mark: mark(4), onBack: back) {
            PCWell(padding: 0, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 0) {
                    note("Amit mutatok, az becslés: néhány napos időszakot mondok, nem egy napot.")
                    PCRule()
                    note("Nem orvosi tanács.")
                    PCRule()
                    note("Fogamzásgátlásra nem alkalmas.")
                }
            }
        } foot: {
            PCStepFoot("Értem, kezdjük", action: onDone)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 14)
    }
}

/// The card on Ma, alone on the ground. The still on the real Ma page is taken on the landscapes branch (see the plan).
struct PSMaStill: View {
    var onBack: () -> Void = {}
    var onOpen: () -> Void = {}
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                PSHead(title: "A kártya a Ma oldalon", onBack: onBack)
                PSMaCard(onOpen: onOpen)
            }
            .padding(.horizontal, PC.margin).padding(.top, 12)
        }
        .background { PCGround(lean: .balanced) }
        .environment(\.pcSkin, .ma)
    }
}

/// **The Párom card on Ma** (spec §3a): the Ma card head (clay icon, name, the stage as the short coloured state), under
/// it today's idea as the card's one sentence. The whole card is the door to the Párom page. No day number.
struct PSMaCard: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 16) {
                    PCCardHead(fallback: "heart.circle.fill", hue: .blush, name: "Párom",
                               status: "Valószínűleg a menstruáció előtti napok")
                    Text(PSTips.today.text).font(PCCalm.says).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Párom. Valószínűleg a menstruáció előtti napok. Mai ötlet: \(PSTips.today.text)")
        .accessibilityHint("Megnyitja a Párom oldalt")
        .accessibilityAddTraits(.isButton)
    }
}
#endif
