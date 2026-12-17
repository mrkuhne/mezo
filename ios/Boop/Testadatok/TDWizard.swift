import SwiftUI
import BoopCore
import BoopDesign

// The guided setup (Vezetett beállítás, `mezo-r36n9.288.29`, spec §6.3): one step per screen, progress dots, back
// always possible, every step pre-filled (server → the weight trend / Apple Health body fat → a sane default).
// Steps 2–4 save at their own „Tovább" (quitting halfway keeps them); goal, tempo and sleep anchor are one season
// change, saved together by step 8's „Mentés" (quitting before it keeps the old goal). Tartás skips Tempó.
// A new user comes here from onboarding at step 4 — onboarding already asked for steps 2–3.

struct TDWizard: View {
    let store: TestadatokStore
    let suly: SulyStore?
    /// 1 from the page / the Test tab, 4 after onboarding.
    let first: Int
    let onClose: () -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Int
    @State private var filled = false
    @State private var loadFailed = false
    @State private var closing = false
    @State private var male = true
    @State private var birth = Calendar.current.date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    @State private var height = 175.0
    @State private var weight = 75.0
    @State private var startWeight: Double?
    @State private var fat = 18.0
    @State private var fatOn = false
    @State private var activity: TDActivity = .mixed
    @State private var trajectory: TDTrajectory = .cut
    @State private var target = 72.0
    @State private var tempo: TDTempo = .kozepes
    @State private var wake = true
    @State private var anchor = tdClock("07:00") ?? Date()
    @State private var previews: [TDTempo: Result<EvadPreview, PlanFetchError>]?
    @State private var previewKey: String?
    @State private var busy = false
    @State private var error: String?
    @State private var saved = false

    init(store: TestadatokStore, suly: SulyStore?, first: Int, onClose: @escaping () -> Void) {
        self.store = store; self.suly = suly; self.first = first; self.onClose = onClose
        _step = State(initialValue: first)
    }

    /// One close only (the cover must not be dismissed twice, e.g. the saved overlay's timer after the X).
    private func close() {
        guard !closing else { return }
        closing = true
        onClose()
    }

    private var path: TDWizardPath { TDWizardPath(first: first, maintain: trajectory == .maintain) }
    private var profile: TDProfile { store.profile ?? TDProfile() }
    private var needMin: Int? { store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin }
    private var healthFat: Double? {
        guard let s = suly?.snapshot?.fatPct.max(by: { $0.date < $1.date }), s.date > Date().addingTimeInterval(-30 * 86_400) else { return nil }
        return (s.value * 10).rounded() / 10
    }

    var body: some View {
        ZStack {
            Group {
                switch step {
                case 1: welcome
                case 2: basics
                case 3: weightStep
                case 4: lifestyle
                case 5: goal
                case 6: tempoStep
                case 7: sleep
                default: summary
                }
            }
            .id(step)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                              removal: .opacity))
            if saved { savedOverlay.transition(.opacity).zIndex(3) }
        }
        .overlay(alignment: .topTrailing) {
            if !saved && !busy && !closing { VKCloseButton(label: "Kilépek", action: close).padding(.top, 8).padding(.trailing, 16) }
        }
        .background(VK.ground.ignoresSafeArea())
        .vkScheme()
        .task { await prepare() }
    }

    // MARK: Pre-fill

    /// Fills from what the server knows BEFORE anything can be saved (the buttons stay off until `filled`), so a
    /// placeholder default can never overwrite real body data. The weight trend may arrive a little later.
    private func prepare() async {
        guard !filled else { return }
        loadFailed = false
        if store.profile == nil { await store.load() }
        guard store.profile != nil else { loadFailed = true; return }   // no answer: never save defaults over unseen data
        let p = profile
        male = p.sex != "F"
        if let b = p.birthDate.flatMap(tdDate) { birth = b }
        if let h = p.heightCm { height = h.rounded() }
        if let w = store.season?.weight.trendKg { weight = (w * 10).rounded() / 10; startWeight = weight }
        if let f = p.bodyFatPct { fat = f; fatOn = true } else if let h = healthFat { fat = h }
        if let a = p.activityLevel.flatMap(TDActivity.init(rawValue:)) { activity = a }
        if let d = store.season?.season.draft {
            trajectory = TDTrajectory(rawValue: d.trajectory) ?? .cut
            if let t = d.targetWeightKg { target = t }
            tempo = tdTempo(of: d) ?? .kozepes
        }
        let sa = store.season?.season.draft.sleepAnchor
        wake = (store.sleep?.anchor ?? sa?.anchor ?? "WAKE") != "BED"
        if let t = tdClock(store.sleep?.anchorTime ?? sa?.time) { anchor = t }
        fitTarget()
        filled = true
        if suly?.snapshot == nil {
            let before = weight
            await suly?.load()
            // the measured weight wins, unless he already moved the ruler meanwhile
            if weight == before, let w = suly?.snapshot?.trend?.latestTrendKg ?? suly?.snapshot?.logs.last?.kg {
                weight = (w * 10).rounded() / 10
                startWeight = weight
                fitTarget()
            }
            if !fatOn, let h = healthFat { fat = h }
        } else if let w = suly?.snapshot?.trend?.latestTrendKg ?? suly?.snapshot?.logs.last?.kg {
            weight = (w * 10).rounded() / 10
            startWeight = weight
            fitTarget()
        }
        #if DEBUG
        let d = UserDefaults.standard
        if let t = d.string(forKey: "tdTarget").flatMap(Double.init) { target = t }
        if let s = d.string(forKey: "tdStep").flatMap(Int.init) { step = path.landing(min(max(s, first), 8)) }
        #endif
        if step == 6 || step == 8 { await loadPreviews() }
    }

    private func fitTarget() {
        if trajectory == .cut && target >= weight { target = max(40, (weight - 3).rounded()) }
        if trajectory == .bulk && target <= weight { target = (weight + 3).rounded() }
    }

    // MARK: Navigation

    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35) }
    private func go(_ to: Int) {
        error = nil
        withAnimation(anim) { step = path.landing(to) }
        if step == 6 || step == 8 { Task { await loadPreviews() } }
    }
    private func next() { if let n = path.next(after: step) { go(n) } }

    private var key: String { "\(trajectory.rawValue)-\(target)" }
    private func loadPreviews() async {
        guard previewKey != key || previews == nil else { return }
        let k = key
        previewKey = k
        previews = nil
        let r = await store.tempoPreviews(trajectory: trajectory.rawValue, targetKg: trajectory == .maintain ? nil : target)
        if previewKey == k { previews = r }
    }

    /// One step's frame: the lit head with its crumb, the progress dots, the content, the button.
    private func frame<C: View>(tone: VKHeroTone, eyebrow: String, title: String, sub: String, button: String = "Tovább",
                                enabled: Bool = true, scene: String? = nil, action: (() -> Void)? = nil, @ViewBuilder content: () -> C) -> some View {
        let back = path.back(from: step)
        let pos = path.position(of: step)
        return VKFlowFrame(tone: tone, crumb: "Beállítás · \(pos.index) / \(pos.count)", eyebrow: eyebrow, title: title, sub: sub,
                           onBack: back.map { b in { go(b) } }, scene: scene) {
            TDProgressDots(index: pos.index, count: pos.count).padding(.bottom, 4)
            content()
            if loadFailed {
                TDErrorLine(text: "Most nem tudtam betölteni az adataidat. Próbáld újra, amint van net.").padding(.top, 4)
                VKButton("Újra", primary: false, icon: "arrow.clockwise") { Task { await prepare() } }.padding(.top, 6)
            }
            if let error { TDErrorLine(text: error).padding(.top, 4) }
            VKButton(busy ? "Mentem…" : button, action: action ?? { next() }).disabled(!enabled || busy || !filled).padding(.top, 6)
        }
    }

    // MARK: 1 Üdv

    private var welcome: some View {
        frame(tone: .regeneracio, eyebrow: "Vezetett beállítás", title: "Állítsuk be együtt",
              sub: "Pár perc, és pontos lesz a napi kereted.", button: "Kezdjük", scene: "tervez") {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    VKBoopDot(size: 34)
                    Text("Megkérdezem, hogy nézel ki most, mennyit mozogsz, és hova szeretnél eljutni. Ebből számolom, mennyit egyél naponta, és hetente a valóságból pontosítom.")
                        .font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
                Divider().overlay(VK.hairline)
                welcomeRow("ikon-body-fat", "figure.stand", VK.regen2, "Rólad", "nem, születési dátum, magasság, súly")
                welcomeRow("ikon-steps", "figure.walk", VK.regen, "Életmód", "milyen egy átlagos napod edzés nélkül")
                welcomeRow("ikon-target", "target", VK.terheles2, "Cél és tempó", "merre, mennyit, milyen gyorsan")
                welcomeRow("ikon-sleep-time", "moon.fill", VK.alvas, "Alvás", "mikor kelsz, és mennyi alvás kell")
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }
            .vkTint(VK.regen, strength: 0.16)
        }
    }

    private func welcomeRow(_ art: String, _ symbol: String, _ hue: Color, _ title: String, _ line: String) -> some View {
        HStack(spacing: 12) {
            VKGlossIcon(symbol: symbol, hue: hue, size: 16, art: art).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 2 Alapadatok

    private var basics: some View {
        let known = profile.sex != nil && profile.heightCm != nil && profile.birthDate != nil
        return frame(tone: .regeneracio, eyebrow: "Rólad", title: "Alapadatok",
                     sub: known ? "A meglévő adataidat töltöttem ki. Javítsd, ha nem stimmel." : "Ebből számolom, mennyit éget a tested.",
                     scene: "profil", action: saveBasics) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(spacing: 8) {
                        TDSexChoice(title: "Férfi", on: male) { male = true }
                        TDSexChoice(title: "Nő", on: !male) { male = false }
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack { birthLabel; Spacer(); birthPicker }
                    VStack(alignment: .leading, spacing: 6) { birthLabel; birthPicker }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Magasság").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(Int(height))").font(.system(size: 52, weight: .semibold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText(value: height))
                        Text("centi").font(.body).foregroundStyle(VK.ink2)
                    }
                    .foregroundStyle(VK.ink)
                    .accessibilityElement(children: .combine)
                    TDRuler(value: $height, step: 1, range: 120...230, major: 10, a11yLabel: "Magasság centiméterben") { "\(Int($0))" }
                }
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
        }
    }

    private var birthLabel: some View {
        Text("Születési dátum").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
    }
    private var birthPicker: some View {
        DatePicker("Születési dátum", selection: $birth, in: ...Date(), displayedComponents: .date)
            .labelsHidden().environment(\.locale, Locale(identifier: "hu_HU"))
    }

    private func saveBasics() {
        let p = profile
        var edit = TDProfileEdit()
        let sex = male ? "M" : "F"
        if p.sex != sex { edit.sex = sex }
        if p.heightCm.map({ abs($0 - height) >= 0.5 }) ?? true { edit.heightCm = height }
        let b = tdDayString(birth)
        if p.birthDate != b { edit.birthDate = b }
        saveProfile(edit)
    }

    private func saveProfile(_ edit: TDProfileEdit) {
        guard edit != TDProfileEdit() else { next(); return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do throws(PlanFetchError) {
                try await store.saveProfile(edit)
                next()
            } catch {
                self.error = tdErrorText(error)
            }
        }
    }

    // MARK: 3 Mai súly és testzsír

    private var weightChanged: Bool { startWeight.map { abs(weight - $0) > 0.05 } ?? true }

    private var weightStep: some View {
        frame(tone: .terheles, eyebrow: "Mérlegelés", title: "Mai súly és testzsír",
              sub: startWeight == nil ? "Még nincs mérésed. Állítsd be a mai súlyodat." : "A legutóbbi méréseddel töltöttem ki.",
              button: weightChanged ? "Rögzítem és tovább" : "Ez a mai, tovább", scene: "merleg", action: saveWeight) {
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(tdKg(weight)).font(.system(size: 60, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(value: weight)).minimumScaleFactor(0.6).lineLimit(1)
                    Text("kiló").font(.body).foregroundStyle(VK.ink2)
                }
                .foregroundStyle(VK.ink)
                .accessibilityElement(children: .combine)
                TDRuler(value: $weight, step: 0.1, range: 30...250, major: 10, a11yLabel: "Mai súly kilóban") { "\(Int($0.rounded()))" }
                Text(weightChanged ? "Új mérésként rögzítem" : "Legutóbbi mérés · húzd oldalra, ha más")
                    .font(.footnote).foregroundStyle(weightChanged ? VKHue.terheles.text : VK.ink3)
            }
            .padding(.vertical, 22).padding(.horizontal, 8).frame(maxWidth: .infinity).background { VKGlass() }
            .vkTint(VK.terheles2, strength: 0.16)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VKGlossIcon(symbol: "ruler", hue: VK.regen2, size: 15, art: "ikon-body-fat").frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Testzsír").font(.headline).foregroundStyle(VK.ink)
                        Text("nem kötelező").font(.caption).foregroundStyle(VK.ink3)
                    }
                    Spacer()
                    Toggle("Testzsír megadása", isOn: $fatOn).labelsHidden().tint(VK.regen)
                }
                if fatOn {
                    VKStepper(label: "Testzsír", value: "\(tdKg(fat)) %", onDown: { fat = max(4, fat - 0.5) }, onUp: { fat = min(50, fat + 0.5) })
                    if let h = healthFat {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) { healthLine(h); Spacer(); adopt(h) }
                            VStack(alignment: .leading, spacing: 8) { healthLine(h); adopt(h) }
                        }
                    }
                }
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
        }
    }

    private func healthLine(_ h: Double) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "heart.fill").font(.caption).foregroundStyle(VK.worse).accessibilityHidden(true)
            Text("Egészség app: \(tdKg(h)) %").font(.footnote).foregroundStyle(VK.ink2)
        }
    }
    private func adopt(_ h: Double) -> some View {
        Button("Átveszem") { fat = h }
            .font(.footnote.weight(.semibold)).foregroundStyle(VK.ground)
            .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg))
            .buttonStyle(.plain).disabled(fat == h).opacity(fat == h ? 0.4 : 1)
            .accessibilityHint("Az Egészség app értékét veszi át")
    }

    private func saveWeight() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            if weightChanged {
                guard let ritmus else { self.error = "A mérést most nem tudom rögzíteni. Próbáld újra egy kicsit később."; return }
                do { try await ritmus.captureWeight(kg: weight, at: Date()); startWeight = weight }
                catch { self.error = "A mérést most nem tudtam eltenni. Próbáld újra."; return }
            }
            var edit = TDProfileEdit()
            if fatOn {
                let v = (fat * 10).rounded() / 10
                if profile.bodyFatPct.map({ abs($0 - v) >= 0.05 }) ?? true { edit.bodyFatPct = v }
            } else if profile.bodyFatPct != nil {
                edit.clearBodyFat = true
            }
            if edit == TDProfileEdit() { next(); return }
            do throws(PlanFetchError) {
                try await store.saveProfile(edit)
                next()
            } catch {
                self.error = tdErrorText(error)
            }
        }
    }

    // MARK: 4 Életmód

    private var lifestyle: some View {
        frame(tone: .regeneracio, eyebrow: "Életmód", title: "Milyen egy átlagos napod?",
              sub: "Edzés nélkül értem: munka, közlekedés, otthon. Az edzéseket külön számolom.", scene: "eletmod",
              action: { saveProfile(profile.activityLevel == activity.rawValue ? TDProfileEdit() : TDProfileEdit(activityLevel: activity.rawValue)) }) {
            ForEach(TDActivity.allCases) { a in
                TDChoiceCard(art: a.art, symbol: a.symbol, hue: VK.regen, title: a.title, line: a.line, on: activity == a) {
                    activity = a
                } extra: {
                    TDLevelBars(level: a.level, hue: VK.regen).padding(.top, 4)
                }
            }
        }
    }

    // MARK: 5 Cél

    private var goal: some View {
        frame(tone: .terheles, eyebrow: "Cél", title: "Merre tartasz?", sub: "Ezt bármikor átírhatod a Testadatok oldalon.", scene: "cel") {
            TDGoalPicker(trajectory: $trajectory, target: $target, weight: weight)
        }
    }

    // MARK: 6 Tempó

    private var tempoStep: some View {
        let ok: Bool = if case .success(let p)? = previews?[tempo] { p.after.paceVerdict != "aggressive" } else { false }
        return frame(tone: .terheles, eyebrow: "Tempó", title: "Milyen gyorsan?",
                     sub: "\(tdKg(weight)) → \(tdKg(target)) kg. A Közepes a legtöbbeknek jól tartható.", enabled: ok, scene: "futas") {
            TDTempoCards(trajectory: trajectory, previews: previews, tempo: $tempo)
        }
    }

    // MARK: 7 Alvás

    private var sleep: some View {
        frame(tone: .alvas, eyebrow: "Alvás", title: wake ? "Mikor kelsz?" : "Mikor fekszel le?",
              sub: "Az alvásigényt az edzéseidből számolom, az időpontot te adod meg.", scene: wake ? "ebredes" : "alvas") {
            TDAnchorPicker(wake: $wake, time: $anchor, needMin: needMin)
        }
    }

    // MARK: 8 Összegzés

    private var chosen: EvadPreview? {
        let t: TDTempo = trajectory == .maintain ? .kozepes : tempo
        if case .success(let p)? = previews?[t] { return p }
        return nil
    }

    private var summary: some View {
        frame(tone: .regeneracio, eyebrow: "Összegzés", title: "Így állítom be",
              sub: "Nézd át, és mentsd. A cél csak most változik.", button: "Mentés", enabled: chosen != nil, scene: "siker", action: save) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Új napi keret").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                if let p = chosen {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        VKGlossIcon(symbol: "flame.fill", hue: VK.terheles, size: 18, art: "macro-kcal").frame(width: 36, height: 36)
                        Text(tdKcal(p.after.trainDayKcal)).font(.system(size: 48, weight: .semibold, design: .rounded)).foregroundStyle(VK.ink)
                            .minimumScaleFactor(0.6).lineLimit(1)
                        Text("kcal").font(.title3).foregroundStyle(VK.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    Text(p.after.restDayKcal.map { "egy edzésnapon · pihenőnapon \(tdKcal($0)) kcal" } ?? "egy edzésnapon")
                        .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                    if trajectory != .maintain, let d = p.after.targetDate {
                        HStack(spacing: 8) {
                            VKGlossIcon(symbol: "calendar", hue: VK.terheles2, size: 13, art: "edzes-calendar").frame(width: 26, height: 26)
                            Text("\(tdKg(target)) kg várhatóan: \(tdDateText(d))").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 4)
                    }
                } else if case .failure(let e)? = previews?[trajectory == .maintain ? .kozepes : tempo] {
                    TDErrorLine(text: evadErrorText(e))
                } else {
                    Text("Számolom…").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3).redacted(reason: .placeholder)
                }
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }.vkTint(VK.regen, strength: 0.22)
            VStack(spacing: 0) {
                if first <= 2 {
                    TDRow(label: "Rólad", value: "\(male ? "Férfi" : "Nő") · \(Int(height)) cm") { go(2) }
                    Divider().overlay(VK.hairline)
                }
                if first <= 3 {
                    TDRow(label: "Mai súly", value: "\(tdKg(weight)) kg" + (fatOn ? " · \(tdKg(fat)) %" : "")) { go(3) }
                    Divider().overlay(VK.hairline)
                }
                TDRow(label: "Életmód", value: activity.title) { go(4) }
                Divider().overlay(VK.hairline)
                TDRow(label: "Cél", value: trajectory == .maintain ? "Tartás" : "\(trajectory.title) · \(tdKg(target)) kg") { go(5) }
                if trajectory != .maintain {
                    Divider().overlay(VK.hairline)
                    TDRow(label: "Tempó", value: tempo.name + (chosen?.after.kgPerWeek.map { " · \(tdKg(abs($0), digits: 2)) kg/hét" } ?? "")) { go(6) }
                }
                Divider().overlay(VK.hairline)
                TDRow(label: wake ? "Ébredés" : "Lefekvés", value: tdTime(anchor) + (needMin.map { " · igény \(tdNeedText($0))" } ?? "")) { go(7) }
            }
            .padding(.horizontal, 18).padding(.vertical, 8)
            .background { VKGlass() }
        }
    }

    private func save() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            let (tj, tk, tp) = (trajectory.rawValue, trajectory == .maintain ? nil : target, trajectory == .maintain ? nil : tempo)
            let sleepAnchor = EvadSleepAnchor(anchor: wake ? "WAKE" : "BED", time: tdClockString(anchor))
            do throws(TDGoalError) {
                try await store.applyGoal { tdGoalDraft(base: $0, trajectory: tj, targetKg: tk, tempo: tp, anchor: sleepAnchor) }
                withAnimation(anim) { saved = true }
                try? await Task.sleep(for: .seconds(2.2))
                close()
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

    private var savedOverlay: some View {
        VStack(spacing: 18) {
            VKBoopDot(size: 64)
            Text("Megvan!").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            Text((chosen.map { "Holnaptól \(tdKcal($0.after.trainDayKcal)) kcal a kereted egy edzésnapon. " } ?? "")
                 + "Hétfőnként megnézem, mit tanultam a hetedből, és szólok, ha igazítok.")
                .font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ZStack { VK.ground; VKHeroPanel(tone: .regeneracio).opacity(0.7) }.ignoresSafeArea() }
        .accessibilityElement(children: .combine)
    }
}
