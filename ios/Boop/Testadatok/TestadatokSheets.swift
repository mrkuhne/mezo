import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`): the small editor sheets of the page, the goal editor, and the goal /
// tempo / sleep pickers the guided setup shares. Writes need the net and never half-apply: a failed save keeps the
// sheet open with the reason, and the page keeps showing the last values.

enum TDEditor: String, Identifiable {
    case sex, birth, height, bodyFat, activity, anchor
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sex: "Nem"
        case .birth: "Születési dátum"
        case .height: "Magasság"
        case .bodyFat: "Testzsír"
        case .activity: "Életmód"
        case .anchor: "Alvás"
        }
    }
}

/// One body value (or the sleep anchor) at a time.
struct TDEditSheet: View {
    let editor: TDEditor
    let store: TestadatokStore
    /// A recent Apple Health body-fat value, if any („Átveszem").
    let healthFat: (value: Double, date: Date)?
    let onSaved: (String) -> Void
    /// Opens the guided setup (an account without its basics is sent there instead of a refusal).
    var onWizard: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var male = true
    @State private var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    @State private var height = 175.0
    @State private var fat = 18.0
    @State private var fatOn = true
    @State private var activity: TDActivity = .mixed
    @State private var wake = true
    @State private var anchor = tdClock("07:00") ?? Date()
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        VKSheetFrame(tone: editor == .anchor ? .alvas : .regeneracio, eyebrow: "Testadatok", title: editor.title, scene: editor == .anchor ? "ebredes" : "meres") {
            content
            if store.offline { TDOfflineLine(text: "Ehhez internet kell. Amint lesz net, itt menthetsz.") }
            if let error { TDErrorLine(text: error) }
            VKButton(saving ? "Mentem…" : "Mentés") { save() }
                .disabled(saving || store.offline || (editor == .anchor && !store.hasGoal))
                .padding(.top, 8)
            Text(editor == .anchor ? "Az alvásigényed az edzésedből jön, az időpontot te adod meg."
                 : "A mentés után újraszámolom a napi keretedet.")
                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .onAppear(perform: fill)
    }

    private func fill() {
        let d = TDEditDraft(profile: store.profile, healthFat: healthFat?.value, editor: editor)
        male = d.male; birth = d.birth; height = d.height; fat = d.fat; fatOn = d.fatOn; activity = d.activity
        let sa = store.season?.season.draft.sleepAnchor
        wake = (store.sleep?.anchor ?? sa?.anchor ?? "WAKE") != "BED"
        if let t = tdClock(store.sleep?.anchorTime ?? sa?.time) { anchor = t }
    }

    private var needMin: Int? { store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin }

    @ViewBuilder private var content: some View {
        switch editor {
        case .sex:
            HStack(spacing: 8) {
                TDSexChoice(title: "Férfi", on: male) { male = true }
                TDSexChoice(title: "Nő", on: !male) { male = false }
            }
        case .birth:
            DatePicker("Születési dátum", selection: $birth, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.wheel).labelsHidden().environment(\.locale, Locale(identifier: "hu_HU"))
                .frame(maxWidth: .infinity)
            Text("\(tdAge(birth)) éves").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
        case .height:
            TDBigNumber(value: "\(Int(height))", unit: "centi")
            TDRuler(value: $height, step: 1, range: 120...230, major: 10, a11yLabel: "Magasság centiméterben") { "\(Int($0))" }
        case .bodyFat:
            Toggle("Megadom a testzsíromat", isOn: $fatOn).tint(VK.regen).foregroundStyle(VK.ink)
            if fatOn {
                TDBigNumber(value: tdKg(fat), unit: "%")
                TDRuler(value: $fat, step: 0.1, range: 4...50, major: 10, a11yLabel: "Testzsír százalékban") { "\(Int($0.rounded()))" }
                if let h = healthFat {
                    VKNote(icon: "heart.fill", title: "Az Egészség appban: \(tdKg(h.value)) %",
                           line: "\(tdDateText(h.date, year: false)) mérés. Ha ezt használnád, állítsd erre.")
                    VKButton("Átveszem", primary: false, icon: "arrow.down.circle") { fat = h.value }
                }
            } else {
                Text("Nem kötelező. Nélküle is pontos a számolás, vele egy kicsit pontosabb.")
                    .font(.subheadline).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
            }
        case .activity:
            Text("Az edzés nélküli napod. Az edzéseket külön számolom.").font(.subheadline).foregroundStyle(VK.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(TDActivity.allCases) { a in
                TDChoiceCard(art: a.art, symbol: a.symbol, hue: VK.regen, title: a.title, line: a.line, on: activity == a) { activity = a }
            }
        case .anchor:
            if store.hasGoal {
                TDAnchorPicker(wake: $wake, time: $anchor, needMin: needMin)
            } else {
                VKNote(icon: "moon.fill", title: "Előbb egy cél kell",
                       line: "Az alvásigényt a célodhoz tartozó tervből számolom. Állítsd be a célt, utána itt igazíthatod az ébredést.")
            }
        }
    }

    private func save() {
        error = nil
        saving = true
        Task {
            defer { saving = false }
            if editor == .anchor {
                await saveAnchor()
                return
            }
            var draft = TDEditDraft()
            draft.male = male; draft.birth = birth; draft.height = height; draft.fat = fat; draft.fatOn = fatOn
            draft.activity = activity
            let edit = draft.edit(for: editor)
            do throws(PlanFetchError) {
                try await store.saveProfile(edit)
                onSaved("Elmentettem. Újraszámoltam a napi keretedet.")
                dismiss()
            } catch {
                if error == .rejected(TestadatokStore.profileIncomplete) { dismiss(); onWizard(); return }
                self.error = tdErrorText(error)
            }
        }
    }

    /// The anchor lives in the season's draft: only it changes, the goal and the training ride along untouched.
    private func saveAnchor() async {
        let new = EvadSleepAnchor(anchor: wake ? "WAKE" : "BED", time: tdClockString(anchor))
        do throws(TDGoalError) {
            try await store.applyGoal { var d = $0; d.sleepAnchor = new; return d }
            onSaved("Elmentettem az alvásod időpontját.")
            dismiss()
        } catch {
            switch error {
            case .stale: self.error = "Közben változott valami, újraszámoltam. Nyomd meg újra a Mentést."
            case .failed(let e): self.error = evadErrorText(e)
            }
        }
    }
}

/// Férfi / Nő as two wide capsules; the picked one inverted.
struct TDSexChoice: View {
    let title: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(minHeight: 46)
                .foregroundStyle(on ? VK.ground : VK.ink)
                .background(Capsule().fill(on ? VK.fg : VK.fg.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Pickers shared with the guided setup

/// Wake-up or bedtime anchor, its time, and the derived need with the other end.
struct TDAnchorPicker: View {
    @Binding var wake: Bool
    @Binding var time: Date
    let needMin: Int?
    var body: some View {
        let other = needMin.flatMap { Calendar.current.date(byAdding: .minute, value: wake ? -$0 : $0, to: time) }
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(alignment: .leading, spacing: 8) { chips }
            }
            DatePicker(wake ? "Ébredés" : "Lefekvés", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel).labelsHidden().environment(\.locale, Locale(identifier: "hu_HU"))
                .frame(maxWidth: .infinity).frame(height: 150).clipped()
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VKGlossIcon(symbol: "moon.fill", hue: VK.alvas, size: 16, art: "ikon-sleep-time").frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(needMin.map { "Alvásigény: \(tdNeedText($0))" } ?? "Alvásigény: a cél mentése után számolom")
                        .font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text("az edzéseid terheléséből számolva").font(.caption).foregroundStyle(VK.ink3)
                }
            }
            if let other {
                Text(wake ? "Így \(tdTime(other))-kor érdemes lefeküdnöd." : "Így \(tdTime(other)) körül ébredsz kipihenten.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                TDNightBar(bed: wake ? other : time, wake: wake ? time : other)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }.vkTint(VK.alvas, strength: 0.22)
    }
    @ViewBuilder private var chips: some View {
        VKChip("Ébredéshez igazodom", on: wake) { wake = true }
        VKChip("Lefekvéshez", on: !wake) { wake = false }
    }
}
