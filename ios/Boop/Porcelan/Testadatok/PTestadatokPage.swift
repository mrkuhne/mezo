import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — Testadatok és célok (experiment mezo-r36n9.438; synced with today's page in Átépítés 25,
// `mezo-r36n9.421.31`), the Porcelán face of `TestadatokPage`. The hero is the page's one coloured card (Test violet);
// Test's own data wears violet on its marks, food honey, movement rose.
// Same `TestadatokStore` / `SulyStore`, the same sheets, the same actions (wizard / Rutin, edit sheets, weigh-in log,
// adopt Health body fat, the weekly learning page); only the face changes. Text diet: values and icons, the words
// of every card go to VoiceOver.

/// Which sheet the page has open.
private enum PTDSheet: Identifiable {
    case edit(TDEditor), goal, diet, rhythm
    var id: String {
        switch self {
        case .edit(let e): "edit-\(e.rawValue)"
        case .goal: "goal"
        case .diet: "diet"
        case .rhythm: "rhythm"
        }
    }
}

/// The layer for the `.page` start: the page, the Heti tanulás page pushed over it, the wizard / Rutin as a cover.
struct PTestadatokRoot: View {
    let onClose: () -> Void
    @Environment(TestadatokStore.self) private var store: TestadatokStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @State private var heti = false
    @State private var wizard = false

    private func rutinLaunch(_ hub: RutinHub) -> RutinLaunch {
        if let season = evad?.overview?.season { return hub.modifyLaunch(season) }
        return hub.startLaunch()
    }

    var body: some View {
        Group {
            if let store {
                PTestadatokPage(store: store, suly: suly, onClose: onClose, onHeti: { heti = true }, onWizard: { wizard = true })
            } else {
                PCPage(tab: .test, lean: nil) { header } content: {
                    PCAtlasNote(title: "Az adataidat most nem érem el", text: "Lépj be újra, vagy próbáld később.")
                }
                .toolbar(.hidden, for: .navigationBar)
            }
        }
        .navigationDestination(isPresented: $heti) {
            if let store { HetiTanulasPage(store: store, suly: suly, onClose: { heti = false }).vkPage() }
        }
        .fullScreenCover(isPresented: $wizard) {
            if RutinFeature.enabled, let rutin {
                RutinWizardCover(launch: rutinLaunch(rutin), hub: rutin) { Task { await store?.load() } }
            } else if let store {
                TDWizard(store: store, suly: suly, first: 1, onClose: { wizard = false })
            }
        }
        .task {
            await store?.load()
            await suly?.load()
            if RutinFeature.enabled { await evad?.load() }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose)
            Spacer(minLength: 8)
            PCWordmark(compact: true)
        }
        .frame(height: 48)
    }
}

struct PTestadatokPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void
    let onHeti: () -> Void
    let onWizard: () -> Void
    @State private var sheet: PTDSheet?
    @State private var toast: String?
    @State private var usable28: Int?
    @State private var diet: DietSettings?
    @State private var fuel: FuelSettings?
    @State private var adopting = false
    @Environment(\.openPick) private var openPick
    @Environment(\.foodClient) private var food
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pcFigureSex) private var figureSex
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var profile: TDProfile { store.profile ?? TDProfile() }
    private var missing: [TDMissing] { tdMissing(profile: profile, hasGoal: store.hasGoal, sleep: store.sleep) }
    private var goal: TDGoalSummary? { TDGoalSummary(season: store.season) }
    private var weight: Double? {
        suly?.snapshot?.trend?.latestTrendKg ?? suly?.snapshot?.logs.last?.kg ?? store.season?.weight.trendKg
    }
    private var healthFat: (value: Double, date: Date)? {
        guard let s = suly?.snapshot?.fatPct.max(by: { $0.date < $1.date }),
              s.date > Date().addingTimeInterval(-30 * 86_400) else { return nil }
        let v = s.value <= 1 ? s.value * 100 : s.value
        return ((v * 10).rounded() / 10, s.date)
    }
    private var leads: Bool { PCFigure.shows("meres", sex: figureSex, typeSize: typeSize) }
    private var firstLoad: Bool { (store.profile == nil && store.problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        PCPage(tab: .test, lean: nil) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose)
                if !leads {
                    // no scene (no sex in the profile, accessibility sizes): the title moves up beside the back button
                    Text("Testadatok").font(PCFont.group).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 8)
                PCWordmark(compact: true)
            }
            .frame(height: 48)
        } content: {
            if store.offline {
                PTDLabel(store.ageText ?? "Nincs internet", symbol: "wifi.slash")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .accessibilityLabel("Nincs internet" + (store.ageText.map { ", \($0)" } ?? "") + ". Megnézni lehet, módosítani csak nettel.")
            }
            if firstLoad {
                PCWell(padding: 18, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 10) { PCBone(width: 160, height: 36); PCBone(height: 14); PCBone(height: 90, radius: 14) }
                }
                .accessibilityLabel("Betöltés")
            } else if let p = store.problem, store.profile == nil {
                problemCard(p)
            } else {
                if leads { PCPageLead("Testadatok", scene: "meres") }
                hero
                goalCard
                learnedCard
                bodyTray
                sleepCard
                kajaTray
                PCPrimaryButton(RutinFeature.enabled ? "Rutin" : "Beállítás", symbol: "arrow.triangle.2.circlepath", action: onWizard)
                    .accessibilityLabel(RutinFeature.enabled ? "Megnyitom a Rutint" : "Végigmegyek a beállításon")
                    .accessibilityHint(RutinFeature.enabled
                        ? "A célod, az alvásod, a napi étkezéseid és a kalóriád a Rutinból jön. Itt a testadataidat, a kaja beállításaidat és a koffein-stopot írod át."
                        : "Lépésről lépésre újra átnézed az adataidat és a célodat. Bármikor kiléphetsz.")
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: firstLoad)
        .sheet(item: $sheet) { s in sheetView(s) }
        .vkToast($toast)
        .task(id: store.history?.weeks.isEmpty ?? true) {
            if store.history?.weeks.isEmpty ?? true { usable28 = await store.usableLast28() }
        }
        .task { await loadFood() }
        #if DEBUG
        // Simulator review: `-tdSheet goal|sex|birth|height|bodyFat|activity|anchor|diet`.
        .task {
            guard let s = UserDefaults.standard.string(forKey: "tdSheet") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            switch s {
            case "goal": sheet = .goal
            case "diet": sheet = .diet
            default: if let e = TDEditor(rawValue: s) { sheet = .edit(e) }
            }
        }
        #endif
    }

    private func loadFood() async {
        guard let food else { return }
        async let d = try? food.dietSettings()
        async let f = try? food.fuelSettings()
        let (dd, ff) = await (d, f)
        diet = dd; fuel = ff
    }

    @ViewBuilder private func sheetView(_ s: PTDSheet) -> some View {
        switch s {
        case .edit(.anchor):
            // reached only with the Rutin off (it owns the sleep time): today's sheet
            TDEditSheet(editor: .anchor, store: store, healthFat: healthFat, onSaved: { toast = $0 }, onWizard: {
                Task { try? await Task.sleep(for: .milliseconds(500)); onWizard() }
            })
            .vkSheetStyle([.large])
        case .edit(let e):
            PTDEditSheet(editor: e, store: store, healthFat: healthFat, onSaved: { toast = $0 }, onWizard: {
                Task { try? await Task.sleep(for: .milliseconds(500)); onWizard() }
            })
            // a short editor opens at half height; the date wheel needs the room
            .pcSheetStyle(e == .birth || e == .activity ? [.large] : [.medium, .large])
        case .goal:
            TDGoalSheet(store: store, weight: weight) { toast = $0 }
                .vkSheetStyle([.large])
        case .diet:
            DietSettingsSheet(food: food) { text in toast = text; Task { await loadFood(); await store.load() } }
                .etelSheetStyle()
        case .rhythm:
            RhythmSheet(food: food) { text in toast = text; Task { await loadFood() } }
                .etelSheetStyle()
        }
    }

    private func problemCard(_ p: PlanFetchError) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCAtlasNote(title: "Az adataidat most nem érem el",
                        text: p == .offline ? "Nincs net, és még nincs elmentett adatom erről az oldalról." : tdErrorText(p))
            HStack { PCRoundButton("arrow.clockwise", label: "Újra próbálom") { Task { await store.load() } }; Spacer(minLength: 0) }
        }
    }

    // MARK: - Hero: today's budget — the base, how it is built

    @ViewBuilder private var hero: some View {
        if let e = store.energy {
            let movement = e.plannedMovementKcal + e.extraMovementKcal
            let learned = e.baseSource == "learned"
            let weeks = store.history.flatMap { $0.weeks.isEmpty ? nil : $0.weeks.count }
            let spoken = "Napi alapod \(tdKcal(e.baseKcal)) kalória. Ennyit éget a tested egy átlagos napon, edzés nélkül. A felírt evésedből és a súlyodból tanulom. "
                + (learned ? "\(tdConfidenceWord(e.baseConfidence ?? "low"))" + (e.baseSdKcal.map { ", plusz-mínusz \($0) kalória" } ?? "") + (weeks.map { ", \($0) hét adatából" } ?? "")
                   : "Képlet szerint, a tanuláshoz még gyűjtöm a napokat")
                + ". Mai keret \(tdKcal(e.targetKcal)) kalória: alap \(tdKcal(e.baseKcal)), mozgás \(tdKcal(movement)), cél \(tdSigned(e.balanceKcal))."
            PCTile(tint: .lavender, lead: true) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 10) {
                        PCObject("pc-ico-flame", fallback: "flame.fill", hue: .food, size: 34, plinth: false)
                        Text(tdKcal(e.baseKcal)).font(PCFont.number(52, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                        Text("kcal").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2)
                        Spacer(minLength: 0)
                        PCSymbol(learned ? "checkmark.seal.fill" : "function").font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(learned ? (e.baseConfidence == "high" ? PC.recovery : PC.ink2) : PC.ink3)
                    }
                    PTDBuildBar(base: e.baseKcal, movement: movement, balance: e.balanceKcal, target: e.targetKcal)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        } else {
            let words = missing.isEmpty ? "Minden adat megvan. A mai keretedet a következő frissítéskor mutatom."
                : "Még nem tudom kiszámolni. Ehhez kell még: \(tdMissingWords(missing))."
            PCTile(tint: .lavender, lead: true) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        PCObject("pc-ico-flame", fallback: "flame.fill", hue: .neutral, size: 34, plinth: false)
                        Text(missing.isEmpty ? "Hamarosan kiszámolom" : tdMissingWords(missing)).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !missing.isEmpty { PCPrimaryButton("Beállítom", symbol: "arrow.right", action: onWizard) }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(words)
        }
    }

    // MARK: - Cél

    /// The Rutin owns the goal and the sleep when it is on: the round button opens it; off, the same button edits.
    private func ownerButton(edit: PTDSheet, hint: String) -> some View {
        PCRoundButton(RutinFeature.enabled ? "arrow.right" : "pencil",
                      label: RutinFeature.enabled ? "A Rutinban módosítod" : hint) {
            if RutinFeature.enabled { onWizard() } else { sheet = edit }
        }
    }

    private var goalCard: some View {
        let g = goal
        var spoken = "Cél"
        if let g {
            spoken += ": \(g.trajectory.title)" + (g.targetKg.map { ", \(tdKg($0)) kilogramm" } ?? "")
            if g.trajectory == .maintain { spoken += ". A mostani súlyod körül tartjuk, nincs céldátum." }
            else {
                spoken += ", tempó: \(g.tempo?.name ?? "Saját")"
                if let k = g.kgPerWeek { spoken += ", hetente \(tdKg(abs(k), digits: 2)) kilogramm" }
                if let d = g.targetDate { spoken += ", várható: \(tdDateText(d))" }
            }
        } else {
            spoken += ": még nincs célod. " + (RutinFeature.enabled ? "A célodat a Rutinban állítod be, abból jön a napi kereted."
                                              : "Merre szeretnél menni a súlyoddal, és milyen tempóban? Ebből jön a napi kereted.")
        }
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    PCGlyphSeat(g?.trajectory.symbol ?? "target", hue: .lavender, size: 40)
                    if let g {
                        if let t = g.targetKg {
                            Text("\(tdKg(t))").font(PCFont.number(34, .semibold, relativeTo: .title))
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                        }
                    } else {
                        Text("Még nincs célod").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                    }
                    Spacer(minLength: 0)
                    ownerButton(edit: .goal, hint: g == nil ? "Cél beállítása" : "Cél szerkesztése")
                }
                if let g, g.trajectory != .maintain, let t = g.targetKg {
                    HStack(spacing: 14) {
                        PCStatusPill(g.tempo?.name ?? "Saját", hue: .lavender)
                        if let k = g.kgPerWeek {
                            PTDLabel(tdKg(abs(k), digits: 2), symbol: k < 0 ? "arrow.down.right" : "arrow.up.right")
                                .font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        }
                        if let d = g.targetDate {
                            PTDLabel(tdDateText(d, year: false), symbol: "calendar").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                        }
                        Spacer(minLength: 0)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    if let now = weight { PTDCourse(start: g.startKg ?? now, now: now, target: t) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(spoken)
    }

    // MARK: - Tanult alap

    private var learnedCard: some View {
        let latest = store.history?.weeks.last
        let series = (store.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let formula = latest.map { store.energy?.formulaBaseKcal ?? $0.formulaBaseKcal } ?? 0
        let learned = latest.map { store.energy?.baseSource == "learned" ? (store.energy?.baseKcal ?? $0.appliedBaseKcal) : $0.appliedBaseKcal } ?? 0
        var spoken = "Tanult alap, heti tanulás"
        if let w = latest {
            let head = "Múlt héten \(w.usableDays) jó nap és \(w.weighInDays) mérés"
            spoken += ": képlet szerint \(tdKcal(formula)), tanult alap \(tdKcal(learned)) kalória, \(learned - formula) a képlethez képest. "
                + tdStatusWord(w.status) + ". "
                + (w.stepKcal == 0 ? head + ": az alap maradt." : head + ": \(abs(w.stepKcal)) kcal-lal \(w.stepKcal < 0 ? "lejjebb" : "feljebb") vettem.")
        }
        return Button(action: onHeti) {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        PCGlyphSeat("chart.line.uptrend.xyaxis", hue: .lavender, size: 40)
                        Spacer(minLength: 0)
                        if let w = latest { PTDWeekStatus(status: w.status) }
                        Image(systemName: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    if latest != nil {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(tdKcal(formula)).font(PCFont.number(18, .medium, relativeTo: .body)).foregroundStyle(PC.ink3).strikethrough()
                            Text(tdKcal(learned)).font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 0)
                            let d = learned - formula
                            HStack(spacing: 3) {
                                PCSymbol(d > 0 ? "arrow.up.right" : (d < 0 ? "arrow.down.right" : "arrow.right")).font(.footnote.weight(.bold))
                                Text(tdSigned(d)).font(PCFont.number(17, .semibold, relativeTo: .body))
                            }
                            .foregroundStyle(PC.coolDeep)
                        }
                        if series.count > 1 { PCSpark(values: series.map { Optional($0) }, hue: .lavender).frame(height: 56) }
                    } else {
                        HStack(spacing: 5) {
                            ForEach(0..<10, id: \.self) { i in
                                Circle().fill(i < (usable28 ?? 0) ? PC.better : PC.ink3.opacity(0.25)).frame(width: 12, height: 12)
                            }
                            Spacer(minLength: 0)
                            Text("\(min(usable28 ?? 0, 10)) / 10").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink2)
                        }
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(latest == nil
            ? "Tanult alap: még gyűjtöm a napokat\(usable28.map { ": \(min($0, 10)) / 10" } ?? ""). Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Addig a képlet szerinti alapot használom."
            : spoken)
        .accessibilityHint("Megnyitja a heti tanulást")
    }

    // MARK: - Testem

    private var bodyTray: some View {
        let a = profile.activityLevel.flatMap(TDActivity.init(rawValue:))
        return PCTray {
            PTDRow(symbol: profile.sex == "F" ? "figure.stand.dress" : "figure.stand", label: "Nem",
                   value: profile.sex.map { $0 == "F" ? "Nő" : "Férfi" }) { sheet = .edit(.sex) }
            PCRule()
            PTDRow(symbol: "calendar", label: "Születési dátum",
                   value: profile.birthDate.flatMap(tdDate).map { "\(tdDateText($0)) · \(tdAge($0)) év" }) { sheet = .edit(.birth) }
            PCRule()
            PTDRow(symbol: "ruler", label: "Magasság", value: profile.heightCm.map { "\(Int($0.rounded())) cm" }) { sheet = .edit(.height) }
            PCRule()
            PTDRow(symbol: "scalemass.fill", label: "Súly", value: weight.map { "\(tdKg($0)) kg" },
                   hint: weight == nil ? nil : "A súlytrendből", control: {
                PCRoundButton("plus", label: "Mérés rögzítése", size: 40) { openPick(.quick(.weight)) }
            })
            PCRule()
            PTDRow(symbol: "percent", label: "Testzsír", value: profile.bodyFatPct.map { "\(tdKg($0)) %" }, hint: "nem kötelező") {
                sheet = .edit(.bodyFat)
            }
            if let h = healthFat, profile.bodyFatPct.map({ abs($0 - h.value) >= 0.1 }) ?? true {
                PCRule()
                HStack(spacing: 12) {
                    PCGlyphSeat("heart.fill", hue: .load, size: 38)
                    Text("\(tdKg(h.value)) %").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                    Text(tdDateText(h.date, year: false)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                    Spacer(minLength: 0)
                    PCRoundButton("checkmark", label: "Átveszem", filled: true, size: 40) { adopt(h) }
                        .disabled(adopting || store.offline)
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Az Egészség appban \(tdKg(h.value)) százalék, \(tdDateText(h.date, year: false))")
            }
            PCRule()
            Button { sheet = .edit(.activity) } label: {
                HStack(spacing: 12) {
                    PCGlyphSeat(a?.symbol ?? "figure.walk", hue: .lavender, size: 38)
                    Spacer(minLength: 8)
                    if let a { TDLevelBars(level: a.level, hue: PCHue.lavender.strong) }
                    Text(a?.title ?? "Életmód").font(a == nil ? PCFont.body : PCFont.bodyStrong).foregroundStyle(a == nil ? PC.ink3 : PC.ink)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
                .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 56).contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Életmód: \(a?.title ?? "Nincs megadva")" + (a.map { ". \($0.line)" } ?? ". Milyen egy átlagos napod edzés nélkül?"))
            .accessibilityAddTraits(.isButton)
        }
    }

    private func adopt(_ h: (value: Double, date: Date)) {
        adopting = true
        Task {
            defer { adopting = false }
            do throws(PlanFetchError) {
                try await store.saveProfile(TDProfileEdit(bodyFatPct: h.value))
                toast = "Átvettem: \(tdKg(h.value)) % testzsír."
            } catch {
                if error == .rejected(TestadatokStore.profileIncomplete) { onWizard() } else { toast = tdErrorText(error) }
            }
        }
    }

    // MARK: - Alvás

    private var sleepCard: some View {
        let need = store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin
        let sa = store.season?.season.draft.sleepAnchor
        let wake = (store.sleep?.anchor ?? sa?.anchor ?? "WAKE") != "BED"
        let anchor = tdClock(store.sleep?.anchorTime ?? sa?.time)
        let other = anchor.flatMap { a in need.flatMap { Calendar.current.date(byAdding: .minute, value: wake ? -$0 : $0, to: a) } }
        let bed = wake ? other : anchor
        let up = wake ? anchor : other
        let spoken = "Alvás. Alvásigény: \(need.map(tdNeedText) ?? "–") (\(RutinFeature.enabled ? "a Rutinodból" : "az edzésedből számolva")). "
            + "\(wake ? "Ébredés" : "Lefekvés")\(RutinFeature.enabled ? "" : ", te adod meg"): \(anchor.map(tdTime) ?? "nincs megadva")"
            + (other.map { ", \(wake ? "lefekvés" : "ébredés") \(tdTime($0))" } ?? "")
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    PCObject("pc-obj-sleep", fallback: "moon.fill", hue: .sleep, size: 34, plinth: false)
                    Text(need.map(tdNeedText) ?? "–").font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    ownerButton(edit: .edit(.anchor), hint: "Ébredési idő szerkesztése")
                }
                if let bed, let up {
                    HStack(spacing: 8) {
                        PTDLabel(tdTime(bed), symbol: "bed.double.fill")
                        Spacer(minLength: 0)
                        PTDLabel(tdTime(up), symbol: "sunrise.fill")
                    }
                    .font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PCHue.sleep.text)
                    PTDNightStrip(bed: bed, wake: up)
                } else if let anchor {
                    PTDLabel(tdTime(anchor), symbol: wake ? "sunrise.fill" : "bed.double.fill")
                        .font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PCHue.sleep.text)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(spoken)
    }

    // MARK: - Kaja beállítások

    private var dietLine: String {
        guard let d = diet else { return "–" }
        let split = dietPresets.first { $0.id == d.splitPreset }?.label ?? "Egyéni"
        let tier = dietTiers.first { $0.id == d.proteinTier }?.label.lowercased() ?? "mérsékelt"
        return "\(split) · \(tier)"
    }

    private var kajaTray: some View {
        PCTray {
            PTDRow(symbol: "fork.knife", hue: .food, label: "Kaja beállítások", value: dietLine,
                   spoken: "Kaja beállítások: " + (diet == nil ? "Makró-arány, fehérje-szint" : dietLine)) { sheet = .diet }
            PCRule()
            if RutinFeature.enabled {
                PTDRow(symbol: "mug.fill", hue: .food, label: "Koffein-stop", value: fuel.map { $0.caffeineCutoff },
                       spoken: fuel.map { "Koffein-stop: az utolsó koffein \($0.caffeineCutoff)-kor" } ?? "Koffein-stop: az utolsó koffein ideje") { sheet = .rhythm }
                PCRule()
                PTDRow(symbol: "clock", hue: .food, label: "Napi étkezések", value: fuel.map { rhythmSummary($0.mealsPerDay) },
                       hint: "A Rutinban módosítod", action: onWizard)
            } else {
                PTDRow(symbol: "clock", hue: .food, label: "Napi ritmus",
                       value: fuel.map { "\($0.mealsPerDay) · \($0.caffeineCutoff)" },
                       spoken: fuel.map { "Napi ritmus: napi \($0.mealsPerDay) étkezés, koffein \($0.caffeineCutoff)-ig" } ?? "Napi ritmus: étkezések száma, koffein-stop") { sheet = .rhythm }
            }
        }
    }
}

// MARK: - Pieces

/// A value with its symbol in front, through the icon set (the clay picture when the set knows the symbol).
private struct PTDLabel: View {
    let text: String
    let symbol: String
    init(_ text: String, symbol: String) { self.text = text; self.symbol = symbol }
    var body: some View {
        HStack(spacing: 5) {
            PCSymbol(symbol).accessibilityHidden(true)
            Text(text)
        }
    }
}

/// A Porcelán row of the Testem / Kaja trays: a glyph seat, the value (the label is spoken), a chevron or a trailing
/// control. A missing value reads „–".
private struct PTDRow<Trailing: View>: View {
    let symbol: String
    var hue: PCHue = .lavender
    let label: String
    let value: String?
    var hint: String? = nil
    var spoken: String? = nil
    var action: (() -> Void)? = nil
    let trailing: Trailing

    init(symbol: String, hue: PCHue = .lavender, label: String, value: String?, hint: String? = nil, spoken: String? = nil,
         action: (() -> Void)? = nil, @ViewBuilder control: () -> Trailing) {
        self.symbol = symbol; self.hue = hue; self.label = label; self.value = value; self.hint = hint
        self.spoken = spoken; self.action = action; self.trailing = control()
    }

    var body: some View {
        let row = HStack(spacing: 12) {
            PCGlyphSeat(symbol, hue: hue, size: 38)
            // an empty value names the row instead of a dash: he cannot tell an empty row by its icon alone
            Text(value ?? label).font(value == nil ? PCFont.body : PCFont.bodyStrong).foregroundStyle(value == nil ? PC.ink3 : PC.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            trailing
            if action != nil && Trailing.self == EmptyView.self {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 56).contentShape(Rectangle())
        let said = spoken ?? ("\(label): \(value ?? "nincs megadva")" + (hint.map { ", \($0)" } ?? ""))
        if let action, Trailing.self == EmptyView.self {
            Button(action: action) { row }
                .buttonStyle(PCPress(tick: false))
                .accessibilityElement(children: .ignore).accessibilityLabel(said).accessibilityAddTraits(.isButton)
        } else if let action {
            // a row with its own control: the row opens the editor, the control does its own thing
            row.accessibilityElement(children: .contain).accessibilityLabel(said)
                .onTapGesture(perform: action)
        } else {
            row.accessibilityElement(children: .contain).accessibilityLabel(said)
        }
    }
}

extension PTDRow where Trailing == EmptyView {
    fileprivate init(symbol: String, hue: PCHue = .lavender, label: String, value: String?, hint: String? = nil,
                     spoken: String? = nil, action: (() -> Void)? = nil) {
        self.init(symbol: symbol, hue: hue, label: label, value: value, hint: hint, spoken: spoken, action: action, control: { EmptyView() })
    }
}

/// The learning status of the last week as one tinted glyph (the word is spoken by the card).
private struct PTDWeekStatus: View {
    let status: String
    var body: some View {
        let (symbol, color): (String, Color) = switch status {
        case "updated": ("arrow.triangle.2.circlepath", PC.recovery)
        case "stable": ("checkmark.circle.fill", PC.recovery)
        case "holding": ("pause.circle.fill", PC.load)
        default: ("hourglass", PC.ink3)
        }
        return PCSymbol(symbol, size: 18).foregroundStyle(color)
    }
}

/// How today's target is built: base + movement ± the goal's share as one bar; three icon + number pairs under it.
private struct PTDBuildBar: View {
    let base: Int
    let movement: Int
    let balance: Int
    let target: Int

    var body: some View {
        let total = Double(max(base + movement + max(balance, 0), 1))
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let w = g.size.width
                let bw = w * Double(base) / total, mw = w * Double(max(movement, 0)) / total
                let cut = min(w, w * Double(abs(balance)) / total)
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        Capsule().fill(PCHue.lavender.strong).frame(width: max(bw - 2, 0))
                        if movement > 0 { Capsule().fill(PC.load).frame(width: max(mw, 0)) }
                        if balance > 0 { Capsule().fill(PC.better).frame(width: cut) }
                    }
                    if balance < 0 {
                        // the goal's cut, carved from the right end: an empty dashed capsule over what is not eaten
                        Capsule().strokeBorder(PC.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                            .frame(width: cut).offset(x: w - cut)
                    }
                }
            }
            .frame(height: 12)
            HStack(spacing: 16) {
                item("figure.stand", PCHue.lavender.strong, tdKcal(base))
                item("figure.walk", PC.load, "+\(tdKcal(movement))")
                if balance != 0 { item(balance < 0 ? "arrow.down" : "arrow.up", balance < 0 ? PC.ink3 : PC.better, tdSigned(balance)) }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Image(systemName: "equal").font(.caption.weight(.bold)).foregroundStyle(PC.ink3)
                    Text(tdKcal(target)).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private func item(_ symbol: String, _ c: Color, _ v: String) -> some View {
        HStack(spacing: 4) {
            PCSymbol(symbol).font(.caption.weight(.bold)).foregroundStyle(c)
            Text(v).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
        }
    }
}

/// The goal's course: where he started, where he is, where he is going — one bar and two numbers.
private struct PTDCourse: View {
    let start: Double
    let now: Double
    let target: Double

    var body: some View {
        let span = start - target
        let frac = abs(span) < 0.05 ? 1 : min(max((start - now) / span, 0), 1)
        VStack(spacing: 6) {
            PCBar(fraction: frac, hue: .lavender, height: 8)
            HStack {
                Text(tdKg(start)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                Spacer()
                Text(tdKg(now)).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                Spacer()
                Text(tdKg(target)).font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kezdés \(tdKg(start)), most \(tdKg(now)), cél \(tdKg(target)) kilogramm")
    }
}

/// The night as a lit span on an evening-to-morning axis (20:00 → 10:00), in the sleep hue.
private struct PTDNightStrip: View {
    let bed: Date
    let wake: Date

    var body: some View {
        let cal = Calendar.current
        func pos(_ d: Date) -> Double {
            let c = cal.dateComponents([.hour, .minute], from: d)
            var h = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
            if h < 12 { h += 24 }
            return min(1, max(0, (h - 20) / 14))
        }
        return GeometryReader { g in
            let a = pos(bed) * g.size.width, b = pos(wake) * g.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(PCSkin.test.well)
                Capsule().fill(PC.sleep).frame(width: max(b - a, 8)).offset(x: a)
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}
