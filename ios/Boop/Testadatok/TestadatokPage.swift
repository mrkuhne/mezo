import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`, spec §6.2): the page, top to bottom — the base and how today's target is
// built, the goal, the learned base, his body data, sleep, the Kaja settings, and the guided setup again.

/// Where the Testadatok layer opens: the page, or straight on the Heti tanulás page (Ma's Monday card).
enum TDLayerStart: String, Identifiable {
    case page, het, wizard
    var id: String { rawValue }
}

/// The Testadatok layer over the shell: the page, the Heti tanulás page sliding over it, the wizard as a cover.
struct TestadatokRoot: View {
    let start: TDLayerStart
    let onClose: () -> Void
    @Environment(TestadatokStore.self) private var store: TestadatokStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @State private var heti = false
    @State private var wizard = false
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// With the Rutin on, goal and sleep live in the Rutin (spec §7): the running one opens for modifying.
    private func rutinLaunch(_ hub: RutinHub) -> RutinLaunch {
        if let season = evad?.overview?.season { return hub.modifyLaunch(season) }
        return hub.startLaunch()
    }

    var body: some View {
        ZStack {
            if let store {
                if start != .het {
                    TestadatokPage(store: store, suly: suly, onClose: onClose,
                                   onHeti: { heti = true }, onWizard: { wizard = true })
                }
                if start == .het { HetiTanulasPage(store: store, suly: suly, onClose: onClose) }
            } else {
                VStack(spacing: 16) {
                    TDPageHead(title: "Testadatok és célok", eyebrow: "Test", onBack: onClose)
                    TDErrorLine(text: "Most nem érem el az adataidat. Lépj be újra, vagy próbáld később.")
                    Spacer()
                }
                .padding(16)
                .vkPageBar(onBack: onClose)
            }
        }
        .background(VK.ground.ignoresSafeArea())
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
        .onAppear { if start == .wizard { wizard = true } }
        .vkScheme()
    }
    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.3) }
}

/// Which sheet the page has open.
private enum TDSheet: Identifiable {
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

struct TestadatokPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void
    let onHeti: () -> Void
    let onWizard: () -> Void
    @State private var sheet: TDSheet?
    @State private var toast: String?
    @State private var usable28: Int?
    @State private var diet: DietSettings?
    @State private var fuel: FuelSettings?
    @State private var adopting = false
    @Environment(\.openPick) private var openPick
    @Environment(\.foodClient) private var food
    @Environment(\.dynamicTypeSize) private var typeSize

    private let hue = VKHue.regeneracio

    private var profile: TDProfile { store.profile ?? TDProfile() }
    private var missing: [TDMissing] { tdMissing(profile: profile, hasGoal: store.hasGoal, sleep: store.sleep) }
    private var goal: TDGoalSummary? { TDGoalSummary(season: store.season) }
    /// Today's weight: the trend, else the last weigh-in, else the season's.
    private var weight: Double? {
        suly?.snapshot?.trend?.latestTrendKg ?? suly?.snapshot?.logs.last?.kg ?? store.season?.weight.trendKg
    }
    /// A body-fat value from Apple Health in the last 30 days.
    private var healthFat: (value: Double, date: Date)? {
        guard let s = suly?.snapshot?.fatPct.max(by: { $0.date < $1.date }),
              s.date > Date().addingTimeInterval(-30 * 86_400) else { return nil }
        let v = s.value <= 1 ? s.value * 100 : s.value
        return ((v * 10).rounded() / 10, s.date)
    }
    private var firstLoad: Bool { (store.profile == nil && store.problem == nil) || ReviewSwitch.holdLoading }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    if store.offline { TDOfflineLine(text: "Nincs internet" + (store.ageText.map { " · \($0)" } ?? "") + ". Megnézni lehet, módosítani csak nettel.") }
                    if firstLoad {
                        TDSkeletonCard(height: 160); TDSkeletonCard(); TDSkeletonCard(height: 220)
                    } else if let p = store.problem, store.profile == nil {
                        problemCard(p)
                    } else {
                        goalCard
                        learnedCard
                        bodyCard.id("body")
                        sleepCard.id("sleep")
                        kajaCard.id("kaja")
                        VKButton(RutinFeature.enabled ? "Megnyitom a Rutint" : "Végigmegyek a beállításon", primary: false,
                                 icon: "arrow.triangle.2.circlepath", action: onWizard)
                            .padding(.top, 4)
                        Text(RutinFeature.enabled ? "A célod, az alvásod, a napi étkezéseid és a kalóriád a Rutinból jön. Itt a testadataidat, a kaja beállításaidat és a koffein-stopot írod át."
                             : "Lépésről lépésre újra átnézed az adataidat és a célodat. Bármikor kiléphetsz.")
                            .font(.footnote).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        #if DEBUG
        // Simulator review: `-tdScroll body|sleep|kaja`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "tdScroll") else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            proxy.scrollTo(to, anchor: .top)
        }
        #endif
        }
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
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

    @ViewBuilder private func sheetView(_ s: TDSheet) -> some View {
        switch s {
        case .edit(let e):
            TDEditSheet(editor: e, store: store, healthFat: healthFat, onSaved: { toast = $0 }, onWizard: {
                Task { try? await Task.sleep(for: .milliseconds(500)); onWizard() }
            })
                .presentationDetents([.large])
                .presentationBackground(VK.ground)
                .presentationCornerRadius(34)
        case .goal:
            TDGoalSheet(store: store, weight: weight) { toast = $0 }
                .presentationDetents([.large])
                .presentationBackground(VK.ground)
                .presentationCornerRadius(34)
        case .diet:
            DietSettingsSheet(food: food) { text in toast = text; Task { await loadFood(); await store.load() } }
                .etelSheetStyle()
        case .rhythm:
            RhythmSheet(food: food) { text in toast = text; Task { await loadFood() } }
                .etelSheetStyle()
        }
    }

    private func problemCard(_ p: PlanFetchError) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TDErrorLine(text: p == .offline ? "Most nincs internet, és még nincs elmentett adatom erről az oldalról."
                        : "Most nem érem el az adataidat. " + tdErrorText(p))
            VKButton("Újra próbálom", primary: false, icon: "arrow.clockwise") { Task { await store.load() } }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
    }

    // MARK: Hero — the base, its confidence, how today's target is built

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            TDPageHead(title: "Testadatok és célok", eyebrow: "Test", onBack: onClose)
            if let e = store.energy, !firstLoad {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Napi alapod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tdKcal(e.baseKcal)).font(.system(size: 56, weight: .semibold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(VK.ink).contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
                        Text("kcal").font(.title3).foregroundStyle(VK.ink2)
                    }
                    .accessibilityElement(children: .combine)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { confidence(e) }
                        VStack(alignment: .leading, spacing: 6) { confidence(e) }
                    }
                    Text("Ennyit éget a tested egy átlagos napon, edzés nélkül. A felírt evésedből és a súlyodból tanulom.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                TDBuildBar(base: e.baseKcal, movement: e.plannedMovementKcal + e.extraMovementKcal, balance: e.balanceKcal,
                           target: e.targetKcal)
            } else if !firstLoad {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Napi alapod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(missing.isEmpty ? "Hamarosan kiszámolom" : "Még nem tudom kiszámolni")
                        .font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Text(missing.isEmpty ? "Minden adat megvan. A mai keretedet a következő frissítéskor mutatom."
                         : "Ehhez kell még: \(tdMissingWords(missing)). Pár perc az egész.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    if !missing.isEmpty {
                        VKButton("Beállítom lépésről lépésre", icon: "arrow.right", action: onWizard).padding(.top, 6)
                    }
                }
            } else {
                VKSkeleton("Betöltés") { VStack(alignment: .leading, spacing: 14) { VKBone(90); VKBone(190, height: 46); VKBone(150, height: 26); VKBone(height: 12); VKBone(220, height: 12) }.frame(maxWidth: .infinity, alignment: .leading).vkShimmer() }
            }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: .regeneracio) }
    }

    @ViewBuilder private func confidence(_ e: TDDayEnergy) -> some View {
        if e.baseSource == "learned" {
            TDPill(text: tdConfidenceWord(e.baseConfidence ?? "low"), color: hue.strong, icon: "checkmark.seal.fill")
            Text([e.baseSdKcal.map { "± \($0) kcal" }, store.history.flatMap { $0.weeks.isEmpty ? nil : "\($0.weeks.count) hét adatából" }]
                .compactMap { $0 }.joined(separator: " · "))
                .font(.footnote).foregroundStyle(VK.ink2)
        } else {
            TDPill(text: "Képlet szerint", color: VK.ink3, icon: "function")
            Text("a tanuláshoz még gyűjtöm a napokat").font(.footnote).foregroundStyle(VK.ink2)
        }
    }

    // MARK: Cél

    private var goalCard: some View {
        TDRutinOwned(rutin: RutinFeature.enabled, tint: VK.terheles2, tintStrength: 0.2,
                     editHint: goal == nil ? "Megnyitja a cél beállítását" : "Megnyitja a cél szerkesztését",
                     onEdit: { sheet = .goal }, onRutin: onWizard) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlossCardHead(symbol: "target", art: "ikon-target", hue: VK.terheles2, title: "Cél", arrow: !RutinFeature.enabled)
                if let g = goal {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        TDPill(text: g.trajectory.title, color: VK.terheles, icon: g.trajectory.symbol)
                        if let t = g.targetKg {
                            Text("\(tdKg(t)) kg").font(.system(.title, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        }
                        Spacer(minLength: 0)
                    }
                    if g.trajectory != .maintain, let t = g.targetKg {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 14) { goalFacts(g) }
                            VStack(alignment: .leading, spacing: 6) { goalFacts(g) }
                        }
                        if let now = weight {
                            TDCourse(start: g.startKg ?? now, now: now, target: t, hue: VK.terheles2)
                        }
                    } else {
                        Text("A mostani súlyod körül tartjuk, nincs céldátum.").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                } else {
                    Text("Még nincs célod").font(.headline).foregroundStyle(VK.ink)
                    Text(RutinFeature.enabled ? "A célodat a Rutinban állítod be, abból jön a napi kereted."
                         : "Merre szeretnél menni a súlyoddal, és milyen tempóban? Ebből jön a napi kereted.")
                        .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private func goalFacts(_ g: TDGoalSummary) -> some View {
        fact("Tempó", g.tempo?.name ?? "Saját")
        if let k = g.kgPerWeek { fact("Hetente", "\(tdKg(abs(k), digits: 2)) kg") }
        if let d = g.targetDate { fact("Várható", tdDateText(d)) }
    }

    private func fact(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(k).font(.caption).foregroundStyle(VK.ink3)
            Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Tanult alap

    private var learnedCard: some View {
        let latest = store.history?.weeks.last
        return Button(action: onHeti) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlossCardHead(symbol: "chart.line.uptrend.xyaxis", art: "ikon-trend", hue: hue.strong, title: "Tanult alap",
                                trailing: typeSize.isAccessibilitySize ? nil : "Heti tanulás")
                if let w = latest {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 10) { learnedNumbers(w) }
                        VStack(alignment: .leading, spacing: 8) { learnedNumbers(w) }
                    }
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                        : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))
                    layout {
                        VStack(alignment: .leading, spacing: 6) {
                            TDPill(text: tdStatusWord(w.status), color: tdStatusColor(w.status), icon: "arrow.triangle.2.circlepath")
                            Text(weekLine(w)).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        let series = (store.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
                        if series.count > 1 { TDSpark(values: series, hue: hue.strong).frame(width: 120, height: 54) }
                    }
                } else {
                    TDCollecting(have: usable28)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(hue.strong, strength: 0.2)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a heti tanulást")
    }

    private func weekLine(_ w: TDWeek) -> String {
        let head = "Múlt héten \(w.usableDays) jó nap és \(w.weighInDays) mérés"
        if w.stepKcal == 0 { return head + ": az alap maradt." }
        return head + ": \(abs(w.stepKcal)) kcal-lal \(w.stepKcal < 0 ? "lejjebb" : "feljebb") vettem."
    }

    @ViewBuilder private func learnedNumbers(_ w: TDWeek) -> some View {
        let formula = store.energy?.formulaBaseKcal ?? w.formulaBaseKcal
        let learned = store.energy?.baseSource == "learned" ? (store.energy?.baseKcal ?? w.appliedBaseKcal) : w.appliedBaseKcal
        VStack(alignment: .leading, spacing: 2) {
            Text("Képlet szerint").font(.caption).foregroundStyle(VK.ink3)
            Text(tdKcal(formula)).font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink2).strikethrough(color: VK.ink3)
        }
        Image(systemName: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
            Text("Tanult alap").font(.caption).foregroundStyle(VK.ink3)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(tdKcal(learned)).font(.system(.title, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                Text("kcal").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        Spacer(minLength: 0)
        Text(tdSigned(learned - formula)).font(.subheadline.weight(.bold)).foregroundStyle(hue.text)
            .padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(hue.strong.opacity(0.16)))
            .accessibilityLabel("\(learned - formula) kilokalória a képlethez képest")
    }

    // MARK: Testem

    private var bodyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            VKGlossCardHead(symbol: "figure.stand", art: "ikon-body-fat", hue: VK.regen2, title: "Testem", arrow: false)
                .padding(.bottom, 4)
            TDRow(label: "Nem", value: profile.sex.map { $0 == "F" ? "Nő" : "Férfi" } ?? "Nincs megadva") { sheet = .edit(.sex) }
            Divider().overlay(VK.hairline)
            TDRow(label: "Születési dátum", value: profile.birthDate.flatMap(tdDate).map { "\(tdDateText($0)) · \(tdAge($0)) év" } ?? "Nincs megadva") {
                sheet = .edit(.birth)
            }
            Divider().overlay(VK.hairline)
            TDRow(label: "Magasság", value: profile.heightCm.map { "\(Int($0.rounded())) cm" } ?? "Nincs megadva") { sheet = .edit(.height) }
            Divider().overlay(VK.hairline)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) { weightRow; weighButton }
                VStack(alignment: .leading, spacing: 4) { weightRow; weighButton }
            }
            Divider().overlay(VK.hairline)
            TDRow(label: "Testzsír", value: profile.bodyFatPct.map { "\(tdKg($0)) %" } ?? "Nincs megadva", note: "nem kötelező") {
                sheet = .edit(.bodyFat)
            }
            if let h = healthFat, profile.bodyFatPct.map({ abs($0 - h.value) >= 0.1 }) ?? true {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { healthFatLine(h); Spacer(minLength: 4); adoptButton(h) }
                    VStack(alignment: .leading, spacing: 8) { healthFatLine(h); adoptButton(h) }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.fg.opacity(0.05)))
            }
            Divider().overlay(VK.hairline)
            activityRow
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(VK.regen2, strength: 0.16)
    }

    private var weightRow: some View {
        TDRow(label: "Súly", value: weight.map { "\(tdKg($0)) kg" } ?? "Még nincs mérés",
              note: weight == nil ? nil : "A súlytrendből", chevron: false)
    }

    private var weighButton: some View {
        Button("Mérés rögzítése") { openPick(.quick(.weight)) }
            .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.16))))
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a súlymérés rögzítését")
    }

    private func healthFatLine(_ h: (value: Double, date: Date)) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "heart.fill").font(.caption).foregroundStyle(VK.worse).accessibilityHidden(true)
            Text("Az Egészség appban: \(tdKg(h.value)) % (\(tdDateText(h.date, year: false)))").font(.footnote).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func adoptButton(_ h: (value: Double, date: Date)) -> some View {
        Button(adopting ? "Mentem…" : "Átveszem") {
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
        .font(.footnote.weight(.semibold)).foregroundStyle(VK.ground)
        .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg))
        .buttonStyle(.plain)
        .disabled(adopting || store.offline)
        .accessibilityHint("Az Egészség app értékét menti testzsírként")
    }

    private var activityRow: some View {
        let a = profile.activityLevel.flatMap(TDActivity.init(rawValue:))
        return Button { sheet = .edit(.activity) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Életmód").font(.subheadline).foregroundStyle(VK.ink2)
                    Text(a?.line ?? "Milyen egy átlagos napod edzés nélkül?").font(.caption).foregroundStyle(VK.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if let a { TDLevelBars(level: a.level, hue: hue.strong) }
                Text(a?.title ?? "Nincs megadva").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            .padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: Alvás

    private var sleepCard: some View {
        let need = store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin
        let sa = store.season?.season.draft.sleepAnchor
        let wake = (store.sleep?.anchor ?? sa?.anchor ?? "WAKE") != "BED"
        let anchor = tdClock(store.sleep?.anchorTime ?? sa?.time)
        let other = anchor.flatMap { a in need.flatMap { Calendar.current.date(byAdding: .minute, value: wake ? -$0 : $0, to: a) } }
        return TDRutinOwned(rutin: RutinFeature.enabled, tint: VK.alvas, tintStrength: 0.22,
                            editHint: "Megnyitja az ébredési idő beállítását",
                            onEdit: { sheet = .edit(.anchor) }, onRutin: onWizard) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlossCardHead(symbol: "moon.fill", art: "ikon-sleep-time", hue: VK.alvas, title: "Alvás", arrow: !RutinFeature.enabled)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { sleepNeed(need); Spacer(minLength: 0); sleepAnchor(wake, anchor, other, trailing: true) }
                    VStack(alignment: .leading, spacing: 12) { sleepNeed(need); sleepAnchor(wake, anchor, other, trailing: false) }
                }
                if let anchor, let other {
                    TDNightBar(bed: wake ? other : anchor, wake: wake ? anchor : other)
                }
            }
        }
    }

    private func sleepNeed(_ need: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Alvásigény").font(.caption).foregroundStyle(VK.ink3)
            Text(need.map(tdNeedText) ?? "–").font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
            Text(RutinFeature.enabled ? "a Rutinodból" : "az edzésedből számolva").font(.caption).foregroundStyle(VK.ink3)
        }
    }

    private func sleepAnchor(_ wake: Bool, _ anchor: Date?, _ other: Date?, trailing: Bool) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
            Text(RutinFeature.enabled ? (wake ? "Ébredés" : "Lefekvés") : (wake ? "Ébredés (te adod meg)" : "Lefekvés (te adod meg)")).font(.caption).foregroundStyle(VK.ink3)
            Text(anchor.map(tdTime) ?? "Nincs megadva").font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VKHue.alvas.text)
            if let other { Text("\(wake ? "lefekvés" : "ébredés") \(tdTime(other))").font(.caption).foregroundStyle(VK.ink3) }
        }
    }

    // MARK: Kaja beállítások

    private var kajaCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            kajaRow(icon: "fork.knife", art: "macro-balance", title: "Kaja beállítások", line: dietLine) { sheet = .diet }
            Divider().overlay(VK.hairline).padding(.vertical, 6)
            if RutinFeature.enabled {
                // meals per day belongs to the Rutin (spec §7); only the caffeine cutoff is edited here
                kajaRow(icon: "mug.fill", art: "meal-drink", title: "Koffein-stop",
                        line: fuel.map { "Az utolsó koffein \($0.caffeineCutoff)-kor" } ?? "Az utolsó koffein ideje") { sheet = .rhythm }
                Divider().overlay(VK.hairline).padding(.vertical, 6)
                mealsRow
            } else {
                kajaRow(icon: "clock", art: "edzes-calendar", title: "Napi ritmus",
                        line: fuel.map { "Napi \($0.mealsPerDay) étkezés · koffein \($0.caffeineCutoff)-ig" } ?? "Étkezések száma, koffein-stop") { sheet = .rhythm }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass(radius: 20) }
        .vkTint(VKHue.kaja.strong, at: .leading, strength: 0.14, radius: 20)
    }

    /// Rutin on: meals per day, read-only, with the way to the Rutin.
    private var mealsRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                VKGlossIcon(symbol: "fork.knife", hue: VKHue.kaja.strong, size: 18, art: "meal-main").frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Napi étkezések").font(.headline).foregroundStyle(VK.ink)
                    Text(fuel.map { rhythmSummary($0.mealsPerDay) } ?? "Még nincs megadva").font(.footnote).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            TDRutinLink(action: onWizard).padding(.leading, 52)
        }
    }

    private var dietLine: String {
        guard let d = diet else { return "Makró-arány, fehérje-szint" }
        let split = dietPresets.first { $0.id == d.splitPreset }?.label ?? "Egyéni"
        let tier = dietTiers.first { $0.id == d.proteinTier }?.label.lowercased() ?? "mérsékelt"
        return "\(split) makrók · \(tier) fehérje"
    }

    private func kajaRow(icon: String, art: String, title: String, line: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VKGlossIcon(symbol: icon, hue: VKHue.kaja.strong, size: 18, art: art).frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.right").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// The new learner's state: „még gyűjtöm a napokat: X / 10" with ten dots.
struct TDCollecting: View {
    let have: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(have.map { "Még gyűjtöm a napokat: \(min($0, 10)) / 10" } ?? "Még gyűjtöm a napokat")
                .font(.headline).foregroundStyle(VK.ink)
            HStack(spacing: 5) {
                ForEach(0..<10, id: \.self) { i in
                    Circle().fill(i < (have ?? 0) ? VK.better : VK.track).frame(width: 12, height: 12)
                }
            }
            .accessibilityHidden(true)
            Text("Az első tanuláshoz 4 hét alatt 10 jól felírt nap kell. Addig a képlet szerinti alapot használom.")
                .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// How today's target is built: Alap + Mozgás, minus (or plus) the goal's share, as one bar with a legend.
struct TDBuildBar: View {
    let base: Int
    let movement: Int
    let balance: Int
    let target: Int
    var body: some View {
        let total = Double(max(base + movement + max(balance, 0), 1))
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Mai keret").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Spacer()
                HStack(spacing: 4) {
                    VKGlossIcon(symbol: "flame.fill", hue: VK.terheles, size: 10, art: "macro-kcal").frame(width: 20, height: 20)
                    Text("\(tdKcal(target)) kcal").font(.headline).foregroundStyle(VK.ink)
                }
            }
            GeometryReader { g in
                let w = g.size.width
                let bw = w * Double(base) / total, mw = w * Double(max(movement, 0)) / total
                let cut = min(w, w * Double(abs(balance)) / total)
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 6).fill(VK.regen).frame(width: max(bw - 2, 0))
                        if movement > 0 { RoundedRectangle(cornerRadius: 6).fill(VK.terheles2).frame(width: max(mw, 0)) }
                        if balance > 0 { RoundedRectangle(cornerRadius: 6).fill(VK.better).frame(width: cut) }
                    }
                    if balance < 0 {
                        // the goal's cut, carved from the right end: hatched over what is not eaten
                        RoundedRectangle(cornerRadius: 6).fill(VK.ground.opacity(0.55))
                            .overlay(Hatch().stroke(VK.fg.opacity(0.35), lineWidth: 1.2).clipShape(RoundedRectangle(cornerRadius: 6)))
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(VK.fg.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                            .frame(width: cut).offset(x: w - cut)
                    }
                }
            }
            .frame(height: 14)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { legend }
                VStack(alignment: .leading, spacing: 6) { legend }
            }
        }
        .padding(14)
        .background { VKGlass(radius: 18) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mai keret \(target) kilokalória: alap \(base), mozgás \(movement), cél \(balance)")
    }
    @ViewBuilder private var legend: some View {
        item(VK.regen, "Alap", tdKcal(base))
        item(VK.terheles2, "Mozgás", "+\(tdKcal(movement))")
        if balance != 0 { item(balance < 0 ? VK.fg.opacity(0.5) : VK.better, "Cél", tdSigned(balance)) }
    }
    private func item(_ c: Color, _ k: String, _ v: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(k).font(.caption).foregroundStyle(VK.ink2)
            Text(v).font(.caption.weight(.semibold)).foregroundStyle(VK.ink).monospacedDigit()
        }
    }
    private struct Hatch: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            var x = r.minX - r.height
            while x < r.maxX { p.move(to: CGPoint(x: x, y: r.maxY)); p.addLine(to: CGPoint(x: x + r.height, y: r.minY)); x += 5 }
            return p
        }
    }
}

/// A card whose content the Rutin owns (spec §7). Rutin on: plain display, no tap-to-edit look, with a
/// „A Rutinban módosítod" link under it. Rutin off: the whole card is the button to its own editor, as before.
struct TDRutinOwned<Content: View>: View {
    let rutin: Bool
    let tint: Color
    let tintStrength: Double
    let editHint: String
    let onEdit: () -> Void
    let onRutin: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if rutin {
                VStack(alignment: .leading, spacing: 14) {
                    content().accessibilityElement(children: .combine)
                    TDRutinLink(action: onRutin)
                }
            } else {
                Button(action: onEdit) { content().contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(editHint)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(tint, strength: tintStrength)
    }
}

/// The small way to the Rutin under a read-only value: „A Rutinban módosítod →".
struct TDRutinLink: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text("A Rutinban módosítod").font(.footnote.weight(.semibold)).multilineTextAlignment(.leading)
                Image(systemName: "arrow.right").font(.caption.weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(VK.ink2)
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(Capsule().fill(VK.fg.opacity(0.06)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.14))))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a Rutint")
    }
}
