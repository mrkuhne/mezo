import SwiftUI
import BoopCore
import BoopDesign

/// **Étel** in the Menta look — „Hogyan táplálkozom, és hogyan illik ez az életembe?". The Kaja page is this tab now:
/// the same stores and the same server day (`KajaStore` / `EtelStore`), the same composer, the same sub-pages — only
/// the face is new. Top to bottom: the day's verdict and energy (hero), the background analyses, three numbers, the
/// capture doors, the day's meals, what Atlas says about the latest one, energy and macros, the folds (goals, glucose,
/// quality factors), the doors to the rest of the food world and the settings.
struct MentaEtelPage: View {
    @Environment(MentaDay.self) private var day
    @Environment(\.mtShell) private var shell
    @Environment(\.foodClient) private var food
    @Environment(\.serverCache) private var cache
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(\.openMeal) private var composeMeal
    @Environment(\.openPick) private var openPick
    @Environment(\.scenePhase) private var scenePhase

    @State private var m = MentaEtelModel()
    @State private var grams = true
    @State private var sheet: MentaEtelSheet?
    @State private var discarding: PendingDraft?
    @State private var previewed = false

    var body: some View {
        MTPage(tab: .etel, marks: marks, onRefresh: { [m] in await m.reload() }) {
            content
        }
        .navigationDestination(for: EtelRoute.self) { route in
            MentaEtelRouteHost(route: route, m: m, onRefine: { row, r in sheet = .refine(row, r) })
        }
        .sheet(item: $sheet) { which in sheetBody(which) }
        .sheet(item: Bindable(m.watcher).offer) { card in
            KajaReadyDrawer(card: card, onOpen: {
                m.watcher.offer = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); composeMeal(MealStart(entrance: .pick, card: card)) }
            }, onLater: { m.watcher.offer = nil })
            .vkSheetStyle([.height(330)])
        }
        .confirmationDialog("Biztosan elveted?", isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) {
                if let c = discarding { m.cardAction(.discard, c, edit: { _ in }) }
                discarding = nil
            }
            Button("Mégsem", role: .cancel) { discarding = nil }
        } message: { Text("Az étkezés nem kerül be a naplóba.") }
        .mealMoment(m.moment)
        .vkToast(Bindable(m).toast, action: m.undo.action(for: m.toast)) { m.undo.undo() }
        .task(id: day.key) { await m.show(key: day.key, food: food, cache: cache, ritmus: ritmus); preview() }
        .task { await m.watchJobs() }
        .task(id: ritmus?.mealDraftsTick) { await m.refreshJobs() }
        .onChange(of: ritmus?.shellMealTick) { Task { await m.reload() } }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: m.finishInBackground()
            case .active:
                Task {
                    await m.flushOutbox()
                    await m.show(key: day.key, food: food, cache: cache, ritmus: ritmus)   // a new day may have begun
                }
            default: break
            }
        }
    }

    // MARK: blocks

    private var marks: [String: MTInk] {
        var out: [String: MTInk] = [:]
        for d in m.kv?.week ?? [] where d.score != nil { out[d.date] = .leaf }
        return out
    }

    @ViewBuilder private var content: some View {
        if let kv = m.kv, !ReviewSwitch.holdLoading {
            if m.store?.stale == true {
                MTProblem(kind: .offline, text: "Nincs net — a legutóbb mentett állapot látszik.", actionTitle: "Újra") {
                    Task { await m.reload() }
                }
                .mtMargin().mtAppear(0)
            }
            hero(kv).mtMargin().mtAppear(0)
            if !m.etel.pending.isEmpty { jobCards.mtMargin().mtAppear(1) }
            metrics(kv).mtMargin().mtAppear(1)
            capture.mtMargin().mtAppear(2)
            mealsBlock(kv).mtAppear(3)
            atlasNote(kv)
            energyAndMacros(kv).mtMargin().mtAppear(4)
            folds(kv).mtMargin().mtAppear(5)
            doors.mtMargin().mtAppear(6)
            settings.mtMargin().mtAppear(7)
        } else if let problem = m.store?.problem, m.store?.loading != true, !ReviewSwitch.holdLoading {
            MTProblem(kind: problem == .offline ? .offline : .error,
                      text: problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.",
                      actionTitle: "Újra") { Task { await m.reload() } }
                .mtMargin()
            MTEmpty(object: "basket-empty", title: "Nincs mit mutatnom",
                    text: "Amint van kapcsolat, itt lesz a nap étele.").mtMargin()
        } else {
            MTSkeletonSlab(lines: 2, tall: true).mtMargin()
            HStack(spacing: MT.s3) { MTSkeletonSlab(lines: 1); MTSkeletonSlab(lines: 1) }.mtMargin()
            MTSkeletonSlab(lines: 3).mtMargin()
        }
    }

    // MARK: hero

    private func hero(_ kv: KVModel) -> some View {
        let said = verdict(kv)
        let hasData = !kv.meals.isEmpty || kv.eaten > 0
        return MTHero(lead: said.lead, title: said.title, text: said.text, object: kv.meals.isEmpty ? "basket" : "bowl") {
            VStack(alignment: .leading, spacing: MT.s4) {
                MTPriceTag(value: hasData ? huInt(kv.eaten) : nil, unit: "kcal",
                           was: kv.kcalGoal > 0 ? huInt(kv.kcalGoal) : nil, delta: hasData ? delta(kv) : nil)
                MTPill(title: day.isToday ? "Étkezés rögzítése" : "Étkezés rögzítése erre a napra", symbol: "plus") {
                    composeMeal(start(.pick))
                }
            }
        }
    }

    /// The server's day word and its own sentence — the app never computes the score.
    private func verdict(_ kv: KVModel) -> (lead: String, title: String, text: String) {
        if kv.locked {
            return ("Még zárva,", "nincs pontszám.",
                    kv.isToday ? "Rögzíts még \(huInt(kv.kcalToUnlock)) kcal-t a mai pontszámhoz." : "Kevés rögzítés ezen a napon.")
        }
        if let score = kv.score, let word = kv.dayWord { return (kajaSentence(word) + ",", "\(score) pont.", kv.summary) }
        return ("Még nincs pontszám,", "nincs rögzítés.", kv.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
    }

    private func delta(_ kv: KVModel) -> MTDelta? {
        guard kv.kcalGoal > 0 else { return nil }
        let left = kv.kcalGoal - kv.eaten
        return left >= 0 ? MTDelta(text: "még \(huInt(left))", way: .flat, ink: .leaf)
                         : MTDelta(text: "\(huInt(-left)) fölött", way: .up, ink: .berry)
    }

    /// A meal started from this page: a past day logs at noon of that day, not "now".
    private func start(_ entrance: MealStart.Entrance) -> MealStart {
        MealStart(entrance: entrance, at: day.isToday ? nil : m.date(day.key))
    }

    // MARK: glance

    private var jobCards: some View {
        VStack(spacing: MT.s3) {
            ForEach(m.etel.pending) { card in
                MentaEtelJobCard(card: card, online: ritmus?.online ?? true) { action, c in
                    if action == .discard { discarding = c }
                    else { m.cardAction(action, c, edit: { composeMeal(MealStart(entrance: .pick, card: $0)) }) }
                }
            }
        }
    }

    private func metrics(_ kv: KVModel) -> some View {
        HStack(alignment: .top, spacing: MT.s3) {
            MTMetricTile(label: "Pontszám", value: kv.locked ? nil : kv.score.map(String.init), unit: kv.score == nil || kv.locked ? nil : "/100",
                         object: "medal", ink: .leaf, action: { shell.push(EtelRoute.score) }) {
                Text(kv.locked ? "zárva" : kv.dayWord ?? "nincs adat").font(MT.caption).foregroundStyle(MT.ink3).lineLimit(1)
            }
            .vkZoomSource(EtelRoute.score, radius: 24)
            MTMetricTile(label: "Minőség", value: kv.locked ? nil : kv.qualityWord.map(kajaSentence), object: "sprout", ink: .leaf) {
                Text(kv.locked ? "zárva" : kv.qualityWord == nil ? "nincs adat" : "\(kv.factors.filter { $0.points > 0 }.count) pozitív tényező")
                    .font(MT.caption).foregroundStyle(MT.ink3).lineLimit(2)
            }
            MTMetricTile(label: "Vércukor", value: kv.locked ? nil : kv.glucoseWord.map(kajaSentence), object: "peach", ink: .sun) {
                Text(kv.locked ? "zárva" : kv.glucoseWord == nil ? "nincs adat" : (kv.spikes == 0 ? "nem volt nagy kiugrás" : "\(kv.spikes) várható kiugrás"))
                    .font(MT.caption).foregroundStyle(MT.ink3).lineLimit(2)
            }
        }
    }

    // MARK: capture

    private var capture: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            MTSectionHead(title: "Rögzítés", line: day.isToday ? nil : "Erre a napra kerül")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MT.s3), count: 4), spacing: MT.s3) {
                MTTile(object: "camera", title: "Fotó") { composeMeal(start(.photo)) }
                MTTile(object: "notepad", title: "Szöveg") { composeMeal(start(.text)) }
                MTTile(object: "box", title: "Vonalkód") { composeMeal(start(.barcode)) }
                MTTile(object: "cookbook", title: "Recept") { composeMeal(start(.recipe)) }
                MTTile(object: "jars", title: "Kamra") { composeMeal(start(.pantry)) }
                MTTile(object: "heart", title: "Szokásos") { composeMeal(start(.usual)) }
                MTTile(object: "glass", title: "Ital") { composeMeal(start(.drink)) }
                MTTile(object: "bottle", title: "Víz") { openPick(.quick(.water)) }
            }
        }
    }

    // MARK: meals

    private func mealsBlock(_ kv: KVModel) -> some View {
        let meals = m.meals
        let times = Dictionary(uniqueKeysWithValues: kv.meals.map { ($0.id, KVModel.time($0.hour)) })
        return VStack(alignment: .leading, spacing: MT.s2) {
            MTSectionHead(title: day.isToday ? "Mai étkezések" : "Étkezések",
                          line: meals.isEmpty ? nil : "\(meals.count) rögzítve · \(huInt(meals.reduce(0) { $0 + $1.kcal })) kcal")
                .mtMargin()
            if meals.isEmpty {
                MTEmpty(object: "basket-empty",
                        title: day.isToday ? "Még nem rögzítettél ma" : "Erre a napra nincs rögzített étkezés",
                        text: "Fotóval, szöveggel vagy vonalkóddal rögzítheted.",
                        actionTitle: "Étkezés rögzítése") { composeMeal(start(.pick)) }
                    .mtMargin()
            } else {
                MTRail {
                    ForEach(meals) { meal in
                        MentaEtelMealCard(meal: meal, time: times[meal.id] ?? "–",
                                          photo: m.meal(meal.id).flatMap { m.etel.picture(of: $0) }) {
                            if m.meal(meal.id) != nil { shell.push(EtelRoute.meal(meal.id)) } else { m.toast = MentaEtelModel.notYet }
                        }
                        .vkZoomSource(EtelRoute.meal(meal.id), radius: 24)
                    }
                }
            }
        }
    }

    /// What Atlas wrote about the latest meal that has a verdict (the coach's words the store already holds).
    @ViewBuilder private func atlasNote(_ kv: KVModel) -> some View {
        if let meal = m.meals.last(where: { (m.etel.coach[$0.id]?.summary ?? m.etel.coach[$0.id]?.tagline) != nil }),
           let c = m.etel.coach[meal.id], let text = c.summary ?? c.tagline {
            MTAtlasNote(eyebrow: "ATLAS · \(meal.name.uppercased())", text: text, moreTitle: "Az étkezés oldala") {
                shell.push(EtelRoute.meal(meal.id))
            }
            .mtMargin().mtAppear(3)
        }
    }

    // MARK: energy and macros

    private func energyAndMacros(_ kv: KVModel) -> some View {
        let hasData = !kv.meals.isEmpty || kv.eaten > 0
        let kcalTotal = kv.fat * 9 + kv.carbs * 4 + kv.protein * 4
        func share(_ g: Double, _ per: Double) -> Double? { kcalTotal > 0 ? g * per / kcalTotal : nil }
        return VStack(alignment: .leading, spacing: MT.s4) {
            Button { MTHaptic.tick(); shell.push(EtelRoute.ledger) } label: {
                HStack(alignment: .center, spacing: MT.s2) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(kv.net != nil ? "Nettó energia" : (kv.burned == nil ? "Evett energia" : "Energia"))
                            .font(MT.label).foregroundStyle(MT.ink2)
                        MTPriceTag(value: hasData ? huInt(kv.net ?? kv.eaten) : nil, unit: "kcal", small: true)
                        if kv.burned == nil, hasData {
                            Text("nincs mozgásadat").font(MT.caption).foregroundStyle(MT.ink3)
                        } else if let b = kv.burned {
                            Text("\(huInt(kv.eaten)) evett · \(huInt(b)) égetett").font(MT.caption).foregroundStyle(MT.ink3)
                        }
                    }
                    Spacer(minLength: 0)
                    MTObject(name: "scale", size: 44, grounded: false)
                    MTChevron()
                }
                .padding(MT.s3)
                .frame(minHeight: 56).contentShape(.rect)
            }
            .mtPressable()
            .accessibilityHint("Megnyitja a napi energia részleteit")
            .vkZoomSource(EtelRoute.ledger, radius: MT.s4)
            MTRule()
            HStack {
                Text("Makrók").font(MT.sub).foregroundStyle(MT.ink)
                Spacer()
                MTSegment(options: [(value: true, title: "g"), (value: false, title: "%")], selection: $grams)
                    .frame(width: 120)
            }
            macroBar("Fehérje", kv.protein, kv.proteinGoal, 4, .berry, share(kv.protein, 4))
            macroBar("Szénhidrát", kv.carbs, kv.carbsGoal, 4, .sun, share(kv.carbs, 4))
            macroBar("Zsír", kv.fat, kv.fatGoal, 9, .sky, share(kv.fat, 9))
        }
        .padding(MT.s5).frame(maxWidth: .infinity, alignment: .leading).mtMilk()
    }

    private func macroBar(_ name: String, _ v: Double, _ goal: Double, _ per: Double, _ ink: MTInk, _ share: Double?) -> some View {
        MTBar(label: name,
              value: grams ? "\(Int(v.rounded())) g" : (share.map { "\(Int(($0 * 100).rounded())) %" } ?? "–"),
              fraction: grams ? (goal > 0 ? min(v / goal, 1) : nil) : share,
              ink: ink,
              line: goal > 0 ? "cél \(Int(goal.rounded())) g" : nil)
    }

    // MARK: folds

    private func folds(_ kv: KVModel) -> some View {
        let open = Self.foldsOpen
        let all = KVFactor.all(kv.factors)
        let (met, known) = kv.goalsMet
        return VStack(spacing: MT.s4) {
            MTFold(title: "Kaja-célok", line: known == 0 ? "nincs adat" : "\(met) / \(known) teljesült", startsOpen: open) {
                VStack(alignment: .leading, spacing: MT.s4) {
                    goalGroup("Energia és makrók", kv.goalsEnergy)
                    goalGroup("Érd el", kv.goalsTarget)
                    goalGroup("Ne lépd túl", kv.goalsLimit)
                    MTPill(title: "Célok megnyitása", kind: .soft, symbol: "arrow.right") { shell.push(EtelRoute.goals) }
                }
            }
            if !kv.meals.isEmpty {
                MTFold(title: "Vércukorhatás ma", line: "becsült" + (kv.glucoseWord.map { " · \($0)" } ?? ""), startsOpen: open) {
                    glucose(kv)
                }
            }
            MTFold(title: "Minőségi tényezők", line: "\(all.filter(\.hasData).count) tényező ma", startsOpen: open) {
                VStack(spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.element.key) { i, f in
                        if i > 0 { MTRule() }
                        MentaEtelFactorRow(factor: f) { shell.push(EtelRoute.factor(f.key)) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func goalGroup(_ title: String, _ goals: [KVGoal]) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: MT.s3) {
                Text(title.uppercased()).font(MT.over).tracking(1.4).foregroundStyle(MT.ink3)
                ForEach(goals) { MentaEtelGoalBar(goal: $0) }
            }
        }
    }

    private func glucose(_ kv: KVModel) -> some View {
        let curve = glucoseDayCurve(meals: kv.meals.map { (at: $0.hour, band: $0.glucose) }, from: 6, to: 23, step: 0.25)
        return VStack(alignment: .leading, spacing: MT.s3) {
            MTSpark(values: curve.map { $0.map { $0 } }, ink: .sun, height: 64)
            HStack {
                Text("06:00").font(MT.caption).foregroundStyle(MT.ink3)
                Spacer()
                Text("becsült görbe, nem mérés").font(MT.caption).foregroundStyle(MT.ink3)
                Spacer()
                Text("23:00").font(MT.caption).foregroundStyle(MT.ink3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Becsült vércukorgörbe a mai étkezésekből")
    }

    // MARK: doors

    private var menuVisible: Bool { !HiddenAreas.isHidden(.menu) && evad?.overview != nil }

    private var doors: some View {
        VStack(alignment: .leading, spacing: MT.s2) {
            MTSectionHead(title: "Még az ételről")
            VStack(spacing: 0) {
                MTRow(symbol: "magnifyingglass", title: "Keresés", line: "Receptek, ételek, kamra — egy érintéssel rögzítheted") {
                    shell.push(EtelRoute.search)
                }
                MTRule()
                MTRow(object: "cookbook", title: "Receptek", line: "Keress receptet, nézd meg, rögzítsd") { shell.push(EtelRoute.search) }
                MTRule()
                MTRow(object: "jars", title: "Kamra", line: "Az itthoni ételeid és a pontos adataik") { shell.push(EtelRoute.search) }
                if menuVisible {
                    MTRule()
                    MTRow(object: "calendar", title: "Heti menü", line: menuLine) {
                        shell.push(ShellPage.room(RoomEntry(.fuel, sub: "menu")))
                    }
                    MTRule()
                    MTRow(object: "basket", title: "Bevásárlólista", line: listLine) {
                        shell.push(ShellPage.room(RoomEntry(.fuel, sub: "list")))
                    }
                }
                MTRule()
                MTRow(symbol: "sparkles", title: "Kérdezd Atlast az ételről", line: "Mit egyek, mi hiányzik a mai napból?") {
                    shell.chat(false)
                }
            }
            .padding(.horizontal, MT.s4).padding(.vertical, MT.s2)
            .mtMilk()
        }
    }

    private var menuLine: String {
        guard let menu = evad?.menu else { return "" }
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }

    private var listLine: String {
        guard let l = evad?.menu.list else { return "Mit vegyél a héten" }
        let live = l.items.filter { !$0.removed }
        return live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban"
    }

    // MARK: settings

    private var settings: some View {
        MTFold(title: "Beállítások", line: "Étrend, ritmus, érzékenységek, kamra", startsOpen: Self.foldsOpen) {
            VStack(spacing: 0) {
                MTRow(symbol: "slider.horizontal.3", title: "Étrend", line: "Étkezések felosztása, előbeállítás") { sheet = .diet }
                MTRule()
                MTRow(symbol: "clock", title: "Napi ritmus", line: "Mikor eszel általában") { sheet = .rhythm }
                MTRule()
                MTRow(symbol: "exclamationmark.shield", ink: .peach, title: "Érzékenységek", line: "Allergének, amiket figyelek") { sheet = .sensitivity }
                MTRule()
                MTRow(symbol: "leaf", ink: .sky, title: "Kímélő mód", line: "Betegség, utazás, sérülés idejére") { sheet = .kimelo }
                MTRule()
                MTRow(symbol: "pills", ink: .plum, title: "Étrend-kiegészítők", line: "A lista szerkesztése") { sheet = .supplements }
                MTRule()
                MTRow(symbol: "barcode.viewfinder", title: "Étel a kamrába — vonalkóddal") { sheet = .add(.barcode) }
                MTRule()
                MTRow(symbol: "text.viewfinder", title: "Étel a kamrába — címkefotóval") { sheet = .add(.label) }
                MTRule()
                MTRow(symbol: "link", title: "Étel a kamrába — linkből") { sheet = .add(.link) }
                MTRule()
                MTRow(symbol: "square.and.pencil", title: "Étel a kamrába — kézzel") { sheet = .add(.manual) }
            }
        }
    }

    @ViewBuilder private func sheetBody(_ which: MentaEtelSheet) -> some View {
        switch which {
        case .diet:
            DietSettingsSheet(food: food) { text in m.toast = text; Task { await m.reload() } }.etelSheetStyle()
        case .rhythm:
            RhythmSheet(food: food) { text in m.toast = text; Task { await m.reload() } }.etelSheetStyle()
        case .sensitivity:
            SensitivitySheet(food: food) { profile, text in m.etel.profileSaved(profile); m.toast = text; Task { await m.reload() } }
                .etelSheetStyle()
        case .kimelo:
            SkipSheet(window: nil, store: m.etel, food: food) { text in m.toast = text }.etelSheetStyle()
        case .supplements:
            SupplementEditSheet(store: m.etel).etelSheetStyle()
        case .add(let route):
            PantryAddSheet(route: route, profile: m.etel.profile) { added in
                m.etel.shelfAdded(added)
                sheet = nil
            }
            .pantryLook()
        case .refine(let row, let route):
            PantryAddSheet(route: route, profile: m.etel.profile, replacing: row) { saved in
                m.etel.shelfReplaced(saved)
                sheet = nil
                m.toast = "\(saved.name): a pontos adatok a kamrádban"
            }
            .pantryLook()
        }
    }

    // MARK: simulator preview

    private static var foldsOpen: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "etelFolds")
        #else
        false
        #endif
    }

    /// `-etelOpen ledger|score|goals|search|meal|factor|diet` opens that page / sheet once the day is loaded.
    private func preview() {
        #if DEBUG
        guard !previewed, m.kv != nil, let what = UserDefaults.standard.string(forKey: "etelOpen") else { return }
        previewed = true
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            switch what {
            case "ledger": shell.push(EtelRoute.ledger)
            case "score": shell.push(EtelRoute.score)
            case "goals": shell.push(EtelRoute.goals)
            case "search": shell.push(EtelRoute.search)
            case "meal": if let first = m.meals.first { shell.push(EtelRoute.meal(first.id)) }
            case "factor": shell.push(EtelRoute.factor("fiber"))
            case "diet": sheet = .diet
            default: break
            }
        }
        #endif
    }
}

/// The sheets the Étel page presents at its root.
enum MentaEtelSheet: Identifiable {
    case diet, rhythm, sensitivity, kimelo, supplements
    case add(PantryAddRoute)
    case refine(PantryRow, PantryAddRoute)

    var id: String {
        switch self {
        case .diet: "diet"
        case .rhythm: "rhythm"
        case .sensitivity: "sensitivity"
        case .kimelo: "kimelo"
        case .supplements: "supplements"
        case .add(let r): "add-\(r.rawValue)"
        case .refine(let row, let r): "refine-\(row.rowKey)-\(r.rawValue)"
        }
    }
}

private extension View {
    /// The pantry sheets keep the Étel look (as `KajaRoot` presents them).
    func pantryLook() -> some View {
        environment(\.nkRoomLook, EtelLook.kaja)
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
    }
}
