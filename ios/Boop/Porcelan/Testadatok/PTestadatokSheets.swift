import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Testadatok page's body-value editors (Átépítés 25, `mezo-r36n9.421.31`), the Porcelán face of
// `TDEditSheet` for Nem · Születési dátum · Magasság · Testzsír · Életmód. The same store call, the same starting values
// and the same payload (`TDEditDraft`), the same ranges and steps; only the face changes. The sleep-time editor and the
// goal editor are reached only with the Rutin off, so they keep today's sheets.

struct PTDEditSheet: View {
    let editor: TDEditor
    let store: TestadatokStore
    /// A recent Apple Health body-fat value, if any („Átveszem").
    let healthFat: (value: Double, date: Date)?
    let onSaved: (String) -> Void
    /// Opens the guided setup (an account without its basics is sent there instead of a refusal).
    var onWizard: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var draft = TDEditDraft()
    @State private var saving = false
    @State private var error: String?

    private var scene: String? {
        switch editor {
        case .sex: nil            // the two choices are the man and the woman themselves
        case .activity: "eletmod"
        default: "meres"
        }
    }

    var body: some View {
        PCSheetPage(editor.title, scene: scene, onClose: { dismiss() }) {
            content
            // one note per sheet (#292): Életmód says what the choice covers in the same sentence
            PCSheetNote(editor == .activity
                ? "Az edzés nélküli napod: az edzéseket külön számolom. A mentés után újraszámolom a napi keretedet."
                : "A mentés után újraszámolom a napi keretedet.")
        } foot: {
            PCSheetFoot("Mentem", busy: saving, disabled: store.offline,
                        problem: error ?? (store.offline ? "Ehhez internet kell. Amint lesz net, itt menthetsz." : nil)) { save() }
        }
        .onAppear { draft = TDEditDraft(profile: store.profile, healthFat: healthFat?.value, editor: editor) }
    }

    @ViewBuilder private var content: some View {
        switch editor {
        case .sex:
            PCChoiceTiles([true, false], selected: draft.male, name: { $0 ? "Férfi" : "Nő" },
                          onPick: { draft.male = $0 }) { male in
                if let n = PCFigure.name("meres", sex: male ? "M" : "F") {
                    Image(n, bundle: .main).resizable().scaledToFit().accessibilityHidden(true)
                } else {
                    PCSymbol(male ? "figure.stand" : "figure.stand.dress", size: 40).foregroundStyle(PC.ink2)
                }
            }
        case .birth:
            PCWell(padding: 10) {
                VStack(spacing: 4) {
                    DatePicker("Születési dátum", selection: $draft.birth, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.wheel).labelsHidden().environment(\.locale, Locale(identifier: "hu_HU"))
                        .frame(maxWidth: .infinity)
                    Text("\(tdAge(draft.birth)) éves").font(PCFont.number(20, .semibold, relativeTo: .title3))
                        .foregroundStyle(PCHue.lavender.text)
                        .padding(.bottom, 8)
                }
            }
        case .height:
            PCScale(label: "Magasság", value: draft.height, step: 1, range: 120...230, hue: .lavender,
                    format: { "\(Int($0)) cm" }, onChange: { draft.height = $0 })
        case .bodyFat:
            PCTray {
                PCSwitchRow("Megadom a testzsíromat", symbol: "percent", isOn: $draft.fatOn)
            }
            if draft.fatOn {
                PCScale(label: "Testzsír", value: draft.fat, step: 0.1, range: 4...50, hue: .lavender,
                        format: { "\(tdKg($0)) %" }, onChange: { draft.fat = $0 })
                if let h = healthFat { healthRow(h) }
            } else {
                PCSheetNote("Nem kötelező. Nélküle is pontos a számolás, vele egy kicsit pontosabb.")
            }
        case .activity:
            PCChoiceTiles(TDActivity.allCases, selected: draft.activity, name: \.title, hint: { $0.line },
                          onPick: { draft.activity = $0 }) { a in
                VStack(spacing: 8) {
                    TDLevelBars(level: a.level, hue: PCHue.lavender.strong)
                    PCSymbol(a.symbol, size: 34).foregroundStyle(PC.ink2)
                }
            }
            PCWell(padding: PC.tilePadding) {
                Text(draft.activity.line).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityLabel("\(draft.activity.title): \(draft.activity.line)")
        case .anchor:
            EmptyView()           // never opened here: `PTestadatokPage` keeps today's sheet for it
        }
    }

    /// A recent Health body fat, one tap to put it on the scale.
    private func healthRow(_ h: (value: Double, date: Date)) -> some View {
        HStack(spacing: 12) {
            PCGlyphSeat("heart.fill", hue: .load, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(tdKg(h.value)) %").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                Text(tdDateText(h.date, year: false)).font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            Spacer(minLength: 0)
            PCRoundButton("arrow.down", label: "Átveszem", size: 40) { draft.fat = h.value }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .environment(\.pcSeatLift, false)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Az Egészség appban: \(tdKg(h.value)) %, \(tdDateText(h.date, year: false)) mérés. Ha ezt használnád, állítsd erre.")
    }

    private func save() {
        error = nil
        saving = true
        Task {
            defer { saving = false }
            do throws(PlanFetchError) {
                try await store.saveProfile(draft.edit(for: editor))
                onSaved("Elmentettem. Újraszámoltam a napi keretedet.")
                dismiss()
            } catch {
                if error == .rejected(TestadatokStore.profileIncomplete) { dismiss(); onWizard(); return }
                self.error = tdErrorText(error)
            }
        }
    }
}
