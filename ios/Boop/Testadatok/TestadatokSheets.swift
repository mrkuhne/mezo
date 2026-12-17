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
        let p = store.profile
        male = p?.sex != "F"
        if let b = p?.birthDate.flatMap(tdDate) { birth = b }
        if let h = p?.heightCm { height = h.rounded() }
        if let f = p?.bodyFatPct { fat = f } else if let h = healthFat { fat = h.value }
        fatOn = p?.bodyFatPct != nil || editor == .bodyFat
        if let a = p?.activityLevel.flatMap(TDActivity.init(rawValue:)) { activity = a }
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
            var edit = TDProfileEdit()
            switch editor {
            case .sex: edit.sex = male ? "M" : "F"
            case .birth: edit.birthDate = tdDayString(birth)
            case .height: edit.heightCm = height
            case .bodyFat: if fatOn { edit.bodyFatPct = (fat * 10).rounded() / 10 } else { edit.clearBodyFat = true }
            case .activity: edit.activityLevel = activity.rawValue
            case .anchor: break
            }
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

// MARK: - The goal editor

/// The goal from the page: trajectory, target, tempo with the server's numbers per tempo, before → after, save.
struct TDGoalSheet: View {
    let store: TestadatokStore
    /// Today's weight (the trend), the ruler's anchor.
    let weight: Double?
    let onSaved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var trajectory: TDTrajectory = .cut
    @State private var target = 78.0
    @State private var tempo: TDTempo = .kozepes
    @State private var previews: [TDTempo: Result<EvadPreview, PlanFetchError>]?
    @State private var saving = false
    @State private var error: String?
    @State private var filled = false

    private var now: Double { weight ?? store.season?.weight.trendKg ?? 80 }

    var body: some View {
        VKSheetFrame(tone: .terheles, eyebrow: "Testadatok", title: "Cél", scene: "cel") {
            TDGoalPicker(trajectory: $trajectory, target: $target, weight: now)
            VKSectionTitle(trajectory == .maintain ? "Napi keret" : "Tempó")
            if trajectory != .maintain {
                TDTempoCards(trajectory: trajectory, previews: previews, tempo: $tempo)
            }
            if let p = chosen {
                TDBeforeAfter(before: p.before.trainDayKcal, after: p.after.trainDayKcal, unit: "kcal edzésnapon",
                              note: p.after.targetDate.map { "várható: \(tdDateText($0))" })
            } else if trajectory == .maintain, case .failure(let e)? = previews?[.kozepes] {
                TDErrorLine(text: evadErrorText(e))
            }
            if store.offline { TDOfflineLine(text: "Ehhez internet kell. Amint lesz net, itt menthetsz.") }
            if let error { TDErrorLine(text: error) }
            VKButton(saving ? "Mentem…" : "Mentés") { save() }
                .disabled(saving || store.offline || chosen == nil)
                .padding(.top, 8)
            Text("Csak a cél változik: az edzéseid és a recepteid maradnak.")
                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
        .task(id: "\(trajectory.rawValue)-\(target)") {
            if !filled { fill() }
            try? await Task.sleep(for: .milliseconds(350))
            if Task.isCancelled { return }
            previews = nil
            let r = await store.tempoPreviews(trajectory: trajectory.rawValue, targetKg: trajectory == .maintain ? nil : target)
            if !Task.isCancelled { previews = r }
        }
    }

    /// The preview the save would apply (nil while loading, or when it cannot be picked).
    private var chosen: EvadPreview? {
        let t: TDTempo = trajectory == .maintain ? .kozepes : tempo
        guard case .success(let p)? = previews?[t], p.after.paceVerdict != "aggressive" || trajectory == .maintain else { return nil }
        return p
    }

    private func fill() {
        guard !filled else { return }
        if let d = store.season?.season.draft {
            trajectory = TDTrajectory(rawValue: d.trajectory) ?? .cut
            if let t = d.targetWeightKg { target = t }
            tempo = tdTempo(of: d) ?? .kozepes
        }
        if trajectory == .cut && target >= now { target = (now - 3).rounded() }
        if trajectory == .bulk && target <= now { target = (now + 3).rounded() }
        filled = true
    }

    private func save() {
        error = nil
        saving = true
        Task {
            defer { saving = false }
            let (tj, tk, tp) = (trajectory.rawValue, trajectory == .maintain ? nil : target, trajectory == .maintain ? nil : tempo)
            do throws(TDGoalError) {
                try await store.applyGoal { tdGoalDraft(base: $0, trajectory: tj, targetKg: tk, tempo: tp, anchor: nil) }
                onSaved("Elmentettem a célodat. Újraszámoltam a napi keretedet.")
                dismiss()
            } catch {
                switch error {
                case .stale(let p):
                    previews?[trajectory == .maintain ? .kozepes : tempo] = .success(p)
                    self.error = "Közben változott valami, újraszámoltam. Nézd át az új számokat, és mentsd újra."
                case .failed(let e): self.error = evadErrorText(e)
                }
            }
        }
    }
}

// MARK: - Pickers shared with the guided setup

/// Fogyás · Tartás · Tömegnövelés, then the target weight on the ruler for a cut or a bulk.
struct TDGoalPicker: View {
    @Binding var trajectory: TDTrajectory
    @Binding var target: Double
    let weight: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ForEach(TDTrajectory.allCases) { t in
            TDChoiceCard(art: t.art, symbol: t.symbol, hue: VK.terheles2, title: t.title, line: t.line, on: trajectory == t) {
                withAnimation(reduceMotion ? nil : .smooth) {
                    trajectory = t
                    if t == .cut && target >= weight { target = max(40, (weight - 3).rounded()) }
                    if t == .bulk && target <= weight { target = min(200, (weight + 3).rounded()) }
                }
            }
        }
        if trajectory != .maintain {
            VStack(spacing: 8) {
                Text("Célsúly").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(tdKg(target)).font(.system(size: 52, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(value: target)).minimumScaleFactor(0.6).lineLimit(1)
                    Text("kiló").font(.body).foregroundStyle(VK.ink2)
                }
                .foregroundStyle(VK.ink)
                .accessibilityElement(children: .combine)
                TDRuler(value: $target, step: 0.5, range: range, major: 10, a11yLabel: "Célsúly kilóban") { "\(Int($0.rounded()))" }
                Text("\(trajectory == .cut ? "−" : "+")\(tdKg(abs(weight - target))) kg a mostanihoz képest")
                    .font(.footnote).foregroundStyle(VK.ink3)
            }
            .padding(.vertical, 20).padding(.horizontal, 8).frame(maxWidth: .infinity)
            .background { VKGlass() }
            .vkTint(VK.terheles2, strength: 0.14)
            .transition(.opacity)
        }
    }
    private var range: ClosedRange<Double> {
        trajectory == .cut ? 40...max(40.5, weight - 0.5) : min(199.5, weight + 0.5)...200
    }
}

/// Kíméletes · Közepes · Gyors, each with the server's kg/hét, kcal and date; a refused or too-aggressive one shows the
/// server's words and cannot be picked.
struct TDTempoCards: View {
    let trajectory: TDTrajectory
    let previews: [TDTempo: Result<EvadPreview, PlanFetchError>]?
    @Binding var tempo: TDTempo

    var body: some View {
        ForEach(TDTempo.allCases, id: \.self) { t in card(t) }
            .onChange(of: previews) { fix() }
    }

    private func blocked(_ t: TDTempo) -> String? {
        switch previews?[t] {
        case .failure(let e)?: return evadErrorText(e)
        case .success(let p)? where p.after.paceVerdict == "aggressive":
            return p.warnings.first?.text ?? "Ez a tempó túl gyors ehhez a célhoz: izmot is vinne, és nehéz tartani. Válassz lassabbat."
        default: return nil
        }
    }

    private func fix() {
        guard previews != nil, blocked(tempo) != nil else { return }
        if let ok = ([.kozepes, .kimelet, .gyors] as [TDTempo]).first(where: { blocked($0) == nil && previews?[$0] != nil }) { tempo = ok }
    }

    private func card(_ t: TDTempo) -> some View {
        let warning = blocked(t)
        let preview: EvadPreview? = if case .success(let p)? = previews?[t] { p } else { nil }
        let on = tempo == t && warning == nil
        let hue = warning == nil ? VK.terheles2 : VK.worse
        return Button { if warning == nil, preview != nil { tempo = t } } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(t.name).font(.headline).foregroundStyle(VK.ink)
                    if t == .kozepes { TDPill(text: "Ajánlott", color: VK.better) }
                    Spacer()
                    Image(systemName: warning != nil ? "exclamationmark.triangle.fill" : (on ? "checkmark.circle.fill" : "circle"))
                        .font(.title2).foregroundStyle(warning != nil ? VK.worse : (on ? VK.terheles2 : VK.ink3)).accessibilityHidden(true)
                }
                if let warning {
                    Text(warning).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                } else if let p = preview {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 0) { figures(p, spaced: true) }
                        VStack(alignment: .leading, spacing: 6) { figures(p, spaced: false) }
                    }
                } else {
                    Text("Számolom…").font(.subheadline).foregroundStyle(VK.ink3)
                        .redacted(reason: .placeholder)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass(radius: 20) }
            .vkTint(hue, at: .leading, strength: on ? 0.26 : 0.1, radius: 20)
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(on ? VK.terheles2 : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .disabled(warning != nil || preview == nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private func figures(_ p: EvadPreview, spaced: Bool) -> some View {
        fig(p.after.kgPerWeek.map { "\(tdKg(abs($0), digits: 2)) kg" } ?? "–", "hetente")
        if spaced { Spacer(minLength: 8) }
        fig(tdKcal(p.after.trainDayKcal), "kcal edzésnapon")
        if spaced { Spacer(minLength: 8) }
        fig(p.after.targetDate.map { tdDateText($0, year: false) } ?? "–", "céldátum")
    }
    private func fig(_ v: String, _ k: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(v).font(.system(.headline, design: .rounded)).foregroundStyle(VK.ink).monospacedDigit()
            Text(k).font(.caption).foregroundStyle(VK.ink3)
        }
    }
}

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
