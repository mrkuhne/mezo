import SwiftUI
import BoopCore
import BoopDesign

// The Kaja page (mezo-r36n9.288.8, spec docs/superpowers/specs/2026-12-07-boop-kaja-design.md, approved spike v2/v3):
// the dial score with the week strip, Minőség · Vércukorhatás, one search door, Kaja-célok, Makrók, Nettó energia, the
// estimated glucose day line, every contributor and the whole day on an hour grid. One server read per day
// (`KajaStore`), cached; the deep screens (composer, meal detail) are the existing ones.

struct KajaRoot: View {
    let onClose: () -> Void
    /// Opened for the weekly menu or the shopping list (`mezo-r36n9.417`): that page follows at once.
    var start: Week?
    @Environment(\.foodClient) private var food
    @Environment(\.serverCache) private var cache
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var store: KajaStore?
    @State private var etel = EtelStore()
    @State private var undo = MealUndo()
    /// The meal moment after a save from here (mezo-r36n9.298): the reward sheet, as from the shell's „+".
    @State private var moment = MealMomentModel()
    @State private var sub: Sub?
    @State private var factor: KVFactor?
    @State private var lastFactor: KVFactor?
    /// Porcelán: a factor opened from a sub-page (why this quality, all factors) and a meal opened from that factor.
    @State private var subFactor: KVFactor?
    @State private var lastSubFactor: KVFactor?
    @State private var factorMeal: BoopCore.Meal?
    /// The factor page's 7 days (mezo-r36n9.298): oldest first, each day's factors (nil = could not load).
    @State private var factorDays: [String] = []
    @State private var factorWeek: [String: [KVFactor]] = [:]
    /// Each loaded day's meals, so a tapped day on the factor page can list what gave its points.
    @State private var factorMeals: [String: [KVMeal]] = [:]
    @State private var detailMeal: BoopCore.Meal?
    @State private var composer: MealStart?
    /// From the search page (mezo-r36n9.298): a recipe's own page and a pantry item's sheet, to read or edit them.
    @State private var recipePage: KajaRecipeRef?
    @State private var pantryPage: KajaPantryRef?
    /// The same three pages when a sub-page (search, score, a factor) opens them: back returns to that sub-page.
    @State private var subMeal: BoopCore.Meal?
    @State private var subRecipe: KajaRecipeRef?
    @State private var subPantry: KajaPantryRef?
    @State private var kamraSheet: KamraSheet?
    @State private var calendarOpen = false
    /// Porcelán (mezo-r36n9.421.5): the week reads behind the calendar's marks, by their Monday.
    @State private var markWeeks: [String: [KajaDay.WeekDay]] = [:]
    @State private var toast: String?
    /// Background meal analyses (mezo-r36n9.303): the cards on the page and the „Kész a naplózás" drawer.
    @State private var watcher = MealJobWatcher()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openCapture) private var openCapture
    // Porcelán (mezo-r36n9.438): the one day all five pages share, and whether this is a tab root (no back bar).
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    /// A day this page asked the shared day for, so its own change is not answered twice.
    @State private var asked: String?

    enum Sub: String, Identifiable { case score, search, goals, quality, glucose, factors, recipes, pantry; var id: String { rawValue } }
    /// The weekly menu and its shopping list, back with `mezo-r36n9.417`.
    enum Week: String, Identifiable, Hashable { case menu, list; var id: String { rawValue } }
    @State private var week: Week?
    /// Porcelán (row 14b): the way a recipe comes in that is open over the recipe list, and the list's „Menübe jöhet".
    @State private var recipeRoute: PRecipeSheets.Route?
    @State private var recipesMenuOnly = false
    @State private var started = false
    @Environment(EvadStore.self) private var evad: EvadStore?

    private var cal: Calendar { food?.calendar ?? .current }
    private var today: String { ymd(Date()) }
    private func ymd(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    private func date(_ ymd: String) -> Date {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date()
    }
    private var model: KVModel? {
        store?.day.map { KVModel($0, today: today, now: Date(), calendar: cal) }
    }
    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth }

    var body: some View {
        page
        .animation(reduceMotion ? nil : VKMotion.reveal, value: store?.day == nil)   // the skeleton fades into the day
        .background((PorcelanLook.on ? PC.ground : VK.ground).ignoresSafeArea())
        .navigationDestination(item: $sub) { which in
            if let model {
                Group {
                    switch which {
                    // Porcelán (row 12, mezo-r36n9.421.17): the switch picks at this door, so every way in lands on the new page
                    case .search:
                        if PorcelanLook.on {
                            PEtelSearchPage(onClose: { sub = nil }, onLog: { start in composer = start },
                                            onOpenRecipe: openSearchRecipe, onOpenPantry: { row in subPantry = KajaPantryRef(row: row) })
                        } else {
                            KajaSearchPage(onClose: { sub = nil },
                                           onLog: { start in composer = start },
                                           onOpenRecipe: openSearchRecipe,
                                           onOpenPantry: { row in subPantry = KajaPantryRef(row: row) })
                        }
                    case .goals:
                        if PorcelanLook.on { PEtelGoalsPage(model: model, onClose: { sub = nil }, onSet: setGoal) }
                        else { KajaGoalsPage(model: model, onClose: { sub = nil }, onSet: setGoal) }
                    case .score:
                        if PorcelanLook.on { PEtelScorePage(model: model, onClose: { sub = nil }, onMeal: openMeal, onFactor: openSubFactor) }
                        else { KajaScorePage(model: model, onClose: { sub = nil }, onMeal: openMeal) }
                    case .quality: PEtelQualityPage(model: model, onClose: { sub = nil }, onFactor: openSubFactor)
                    case .glucose: PEtelGlucosePage(model: model, onClose: { sub = nil }, onMeal: openMeal, onFactor: openSubFactor)
                    case .factors: PEtelFactorsPage(model: model, onClose: { sub = nil }, onFactor: openSubFactor)
                    case .recipes:
                        PRecipesPage(store: etel, menuOnly: $recipesMenuOnly,
                                     onImport: { recipeRoute = $0 == .photo ? .photo : $0 == .text ? .text : .link },
                                     onWorkshop: { recipeRoute = .workshop }, onCooked: { recipeRoute = .cooked(.input) },
                                     onOpen: { subRecipe = KajaRecipeRef(id: $0.id) },
                                     onRetry: { Task { if let food { await etel.loadRecipes(food: food) } } },
                                     onClose: { sub = nil })
                            .task { if let food { await etel.loadRecipes(food: food) } }
                    // Porcelán only (row 15, mezo-r36n9.421.64): the old look reaches the pantry through its search
                    case .pantry: PKamraPage(store: etel, onClose: { sub = nil }, onOpen: { subPantry = KajaPantryRef(row: $0) }, onToast: { toast = $0 })
                    }
                }
                .modifier(itemPages(meal: $subMeal, recipe: $subRecipe, pantry: $subPantry))
                .navigationDestination(isPresented: Binding(get: { subFactor != nil }, set: { if !$0 { subFactor = nil } })) {
                    if let f = subFactor ?? lastSubFactor {   // the closing page keeps its content
                        factorPage(f, model: model,
                                   onSwitch: { n in withAnimation(.smooth(duration: 0.25)) { subFactor = n; lastSubFactor = n } },
                                   onClose: { subFactor = nil })
                            .modifier(itemPages(meal: $factorMeal, recipe: .constant(nil), pantry: .constant(nil)))
                            .modifier(subPage)
                    }
                }
                .modifier(subPage)
            }
        }
        .navigationDestination(isPresented: Binding(get: { factor != nil }, set: { if !$0 { factor = nil } })) {
            if let factor = factor ?? lastFactor, let model {   // the closing page keeps its content
                factorPage(factor, model: model,
                           onSwitch: { f in withAnimation(.smooth(duration: 0.25)) { self.factor = f } },
                           onClose: { self.factor = nil })
                    .modifier(itemPages(meal: $subMeal, recipe: $subRecipe, pantry: $subPantry))
                    .modifier(subPage)
            }
        }
        .navigationDestination(item: $week) { w in
            Group {
                switch w {
                case .menu: EtelMenuPage(crumb: "Kaja", close: { week = nil }, openRecipes: {
                                             week = nil
                                             if PorcelanLook.on {
                                                 // choosing the first ones needs the whole list, not the empty filter
                                                 let w = evad?.menu.week
                                                 recipesMenuOnly = w?.status != "seeding" && (w?.allowedCount ?? 0) > 0
                                                 sub = .recipes
                                             } else { sub = .search }
                                         },
                                         picture: { etel.picture(of: $0) }, look: EtelLook.kaja)
                case .list: EtelListPage(crumb: "Kaja", close: { week = nil }, openMenu: { week = .menu })
                }
            }
            .environment(evad)
            .environment(\.nkRoomLook, EtelLook.kaja)
            .vkPage()
        }
        .task(id: evad == nil) {
            guard !HiddenAreas.isHidden(.menu), let evad else { return }
            if !started, let start {
                started = true
                try? await Task.sleep(for: .milliseconds(450))   // a second push waits for this page's own (mezo-r36n9.358)
                week = start
            }
            // the page he came from may be reading it, and leaving that page cancels its read
            while evad.loading, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
            await evad.load()
        }
        .task(id: evad?.overview == nil) {
            guard !HiddenAreas.isHidden(.menu), let evad, evad.overview != nil else { return }
            await evad.menu.loadMenu()
            await evad.menu.loadList()
        }
        .onChange(of: factor) { _, f in if let f { lastFactor = f } }
        .onChange(of: sub == nil && factor == nil) { _, closed in
            if closed { subMeal = nil; subRecipe = nil; subPantry = nil; subFactor = nil; factorMeal = nil }
        }
        .modifier(itemPages(meal: $detailMeal, recipe: $recipePage, pantry: $pantryPage))
        .sheet(item: $kamraSheet) { sheet in
            Group {
                switch sheet {
                case .item:
                    EmptyView()   // a pantry food opens as a full page (`pantryPage`)
                case .refine(let row, let route):
                    PantryAddSheet(route: route, profile: etel.profile, replacing: row) { saved in
                        etel.shelfReplaced(saved)
                        kamraSheet = nil
                        toast = "\(saved.name): a pontos adatok a kamrádban"
                    }
                case .add(let route):
                    PantryAddSheet(route: route, profile: etel.profile) { added in
                        etel.shelfAdded(added)
                        kamraSheet = nil
                    }
                }
            }
            .environment(\.nkRoomLook, EtelLook.kaja)
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .modifier(PRecipeSheets(route: $recipeRoute, store: etel, food: food, moment: moment,
                                onToast: { toast = $0 }, onReload: { await reload() }))
        .sheet(item: $composer, onDismiss: { moment.surfaceClosed(); Task { await reload() } }) { start in
            MealComposerSheet(start: start, look: EtelLook.kaja) { saved in
                let current = composer?.id == start.id
                moment.composerDone(saved, current: current)
                if current { composer = nil }
                Task { await reload() }
            }
            .onAppear { moment.opened() }
            .environment(\.nkRoomLook, EtelLook.kaja)
        }
        .mealMoment(moment)
        .sheet(isPresented: $calendarOpen) {
            if PorcelanLook.on {
                PCCalendarSheet(selected: date(store?.date ?? today), hue: .food, marks: calendarMarks, latest: Date()) { picked in
                    calendarOpen = false
                    pickDay(ymd(picked))
                }
                .pcSheetStyle()
            } else {
                VKCalendarSheet(selected: date(store?.date ?? today), hue: .kaja, latest: Date()) { picked in
                    calendarOpen = false
                    Task { await select(ymd(picked)) }
                }
                .vkSheetStyle()
            }
        }
        .task(id: calendarOpen) { if calendarOpen, PorcelanLook.on { await loadMarks() } }
        // over the recipe list and the pantry their own line says it: a covered page's would take it away at once (row 14b)
        .vkToast(sub == .recipes || sub == .pantry ? .constant(nil) : $toast, action: undo.action(for: toast)) { undo.undo() }
        .sheet(item: $watcher.offer) { card in
            let open: () -> Void = {
                watcher.offer = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); composer = MealStart(entrance: .pick, card: card) }
            }
            if PorcelanLook.on {
                PEtelReadyDrawer(card: card, onOpen: open, onLater: { watcher.offer = nil })
                    .pcSheetStyle([.height(340), .large])
            } else {
                KajaReadyDrawer(card: card, onOpen: open, onLater: { watcher.offer = nil })
                    .vkSheetStyle([.height(330)])
            }
        }
        .task { await watchJobs() }
        #if DEBUG
        // review stills: `-previewEtelSub score|quality|glucose|factors|goals|search|meal|recipe` opens that page, `factor` the
        // first factor's page; `pantry` the shelf (row 15), `calendar` the day picker with its marks, `ready` the drawer of a finished background
        // analysis (mezo-r36n9.421.5, .17). Once per launch: the page's task runs again whenever the Étel page comes
        // back, and it must not pull him back to the same page every time.
        .task {
            // `meal` and `recipe` also run with the switch off: the old pages are row 14's switch-off evidence
            guard !KajaPreviewOnce.done, let raw = UserDefaults.standard.string(forKey: "previewEtelSub"),
                  PorcelanLook.on || raw == "meal" || raw == "recipe" else { return }
            KajaPreviewOnce.done = true
            try? await Task.sleep(for: .seconds(1.5))
            if let s = Sub(rawValue: raw) {
                sub = s
                // row 14b: `-previewEtelSub recipes -previewRecipeSheet link|text|photo|workshop|cooked|cooked-filled|cooked-review`
                if s == .recipes, let r = UserDefaults.standard.string(forKey: "previewRecipeSheet") {
                    try? await Task.sleep(for: .seconds(1.2))
                    let all: [String: PRecipeSheets.Route] = ["link": .link, "text": .text, "photo": .photo, "workshop": .workshop,
                                                              "cooked": .cooked(.input), "cooked-filled": .cooked(.filled), "cooked-review": .cooked(.review)]
                    recipeRoute = all[r]
                }
            }
            else if raw == "factor", let f = model.flatMap({ KVFactor.all($0.factors).first }) { factor = f; await loadFactorWeek() }
            else if raw == "calendar" { calendarOpen = true }
            // row 14 (`mezo-r36n9.421.45`): `meal` the day's last meal, `recipe` the first saved recipe
            else if raw == "meal", let m = etel.day?.meals.last { detailMeal = m }
            else if raw == "recipe", let food {
                if etel.recipes.isEmpty { await etel.loadRecipes(food: food) }
                if let r = etel.recipes.first { recipePage = KajaRecipeRef(id: r.id) }
            }
            // row 15 (`mezo-r36n9.421.64`): the first shelf food (or the first estimated one), and one way of adding
            else if raw == "kamra-item" || raw == "kamra-estimated", let food {
                await etel.loadShelf(food: food)
                if let r = raw == "kamra-item" ? etel.shelf.first : etel.shelf.first(where: \.estimated) { pantryPage = KajaPantryRef(row: r) }
            }
            else if raw.hasPrefix("kamra-add-"), let r = PantryAddRoute(rawValue: String(raw.dropFirst(10))) { kamraSheet = .add(r) }
            else if raw == "ready" {
                let d = MealDraft(date: today, slot: "lunch", title: "Csirkés rizstál", items: [], barcode: nil, lookupSource: LookupSource.none)
                watcher.offer = PendingDraft(id: UUID(), capturedAt: Date(), date: today, text: nil, barcode: nil, photoRef: nil, state: .ready(d))
            }
        }
        #endif
        // Porcelán: another page picked a day — this one moves to it (its own picks are answered in `pickDay`)
        .onChange(of: chrome?.day) { _, shared in
            let target = shared.map(ymd) ?? today
            let mine = asked
            asked = nil
            guard target != mine, let store, store.date != target else { return }
            Task { await select(target) }
        }
        .onChange(of: scenePhase) { _, phase in
            guard let box = ritmus?.food else { return }
            switch phase {
            case .background: watcher.finishInBackground(box: box)
            case .active: Task { await box.flush(); await refreshJobs() }
            default: break
            }
        }
        .task {
            guard store == nil, let food else { return }
            undo.onToast = { toast = $0 }
            undo.onClear = { if toast == $0 { toast = nil } }
            undo.onCommitted = { await reload() }
            moment.hostStore = etel
            moment.onToast = { toast = $0 }
            moment.onClear = { if toast == $0 { toast = nil } }
            moment.onRefresh = { Task { await reload() } }
            let s = KajaStore(cache: cache) { try await food.kajaDay($0) }
            store = s
            // Porcelán: a page opened later starts on the day the whole app looks at
            let first = chrome?.day.map(ymd) ?? today
            await s.load(date: first)
            await etel.loadDay(food: food, now: first == today ? Date() : date(first))
            await etel.loadWords(food: food)   // Boop's written verdicts on the meal pages
        }
    }

    @ViewBuilder private var page: some View {
        if let model, !ReviewSwitch.holdLoading {
            if PorcelanLook.on {
                PEtelPage(model: model, stale: store?.stale ?? false, onClose: onClose,
                          onCalendar: { calendarOpen = true },
                          onOpen: { s in sub = s },
                          onMeal: openMeal,
                          onFactor: { f in
                              factor = f
                              Task { await loadFactorWeek() }
                          },
                          onAdd: { hour in composer = MealStart(entrance: .pick, at: at(hour)) },
                          pending: etel.pending, online: ritmus?.online ?? true, onCard: cardAction,
                          menu: HiddenAreas.isHidden(.menu) || evad?.overview == nil ? nil : evad?.menu, onWeek: { week = $0 },
                          onToday: { pickDay(today) },
                          onRecipes: { recipesMenuOnly = false; sub = .recipes }, onPantry: { sub = .pantry })
                    .refreshable { await reload() }
            } else {
                KajaPage(model: model, stale: store?.stale ?? false, onClose: onClose,
                         onPick: { d in Task { await select(d) } },
                         onCalendar: { calendarOpen = true },
                         onOpen: { s in sub = s },
                         onMeal: openMeal,
                         onFactor: { f in
                             factor = f
                             Task { await loadFactorWeek() }
                         },
                         onAdd: { hour in composer = MealStart(entrance: .pick, at: at(hour)) },
                         pending: etel.pending, online: ritmus?.online ?? true, onCard: cardAction,
                         menu: HiddenAreas.isHidden(.menu) || evad?.overview == nil ? nil : evad?.menu, onWeek: { week = $0 })
                    .refreshable { await reload() }
            }
        } else if PorcelanLook.on {
            let shown = store?.date ?? today
            PEtelStateFace(problem: store?.problem, loading: store?.loading ?? true, shown: date(shown), isToday: shown == today,
                           onClose: onClose,
                           onCalendar: { calendarOpen = true }, onToday: { pickDay(today) },
                           onRetry: { Task { await reload() } })
                .refreshable { await reload() }
        } else {
            KajaEmptyState(problem: store?.problem, loading: store?.loading ?? true, onClose: onClose) {
                Task { await reload() }
            }
        }
    }

    /// Porcelán: a day picked on this page (strip, „Ma" chip, calendar). A day after today means today (the shared day
    /// cannot lie in the future); the shared day follows, and this page reads the day at once.
    private func pickDay(_ d: String) {
        let capped = d > today ? today : d   // yyyy-MM-dd compares like dates
        let shared = chrome?.day.map(ymd) ?? today
        if let chrome {
            if capped != shared { asked = capped }
            chrome.pick(capped == today ? nil : date(capped))
        }
        Task { await select(capped) }
    }

    /// A „+" on an hour: today in the past hours, or any hour of a past day; a future hour opens as now.
    private func at(_ hour: Int) -> Date? {
        guard let d = store?.date, let t = cal.date(bySettingHour: hour, minute: 0, second: 0, of: date(d)) else { return nil }
        return t < Date() ? t : nil
    }

    private func select(_ d: String) async {
        await store?.select(date: d)
        if let food { await etel.loadDay(food: food, now: date(d)); await etel.loadWords(food: food) }
    }

    /// The days up to the shown day (two weeks first, more as the strip scrolls back, at most 9 weeks), each read
    /// without its own week strip, in parallel; the shown day comes from the store so it is never stale.
    private func loadFactorWeek(count: Int = 14) async {
        guard let food, let d = store?.date else { return }
        let end = date(d)
        let n = min(count, 63)
        let days = (0..<n).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: end) }.map(ymd)
        if factorDays.last != d { factorWeek = [:]; factorMeals = [:] }
        if factorDays == days || (factorDays.count >= n && factorDays.last == d) { return }
        factorDays = days
        var out = factorWeek
        var meals = factorMeals
        if let shown = model { out[d] = shown.factors; meals[d] = shown.meals }
        let missing = days.filter { out[$0] == nil }
        let (t, c) = (today, cal)
        await withTaskGroup(of: (String, KVModel?).self) { g in
            for s in missing {
                g.addTask { (s, (try? await food.kajaDay(s, week: false)).map { KVModel($0, today: t, now: Date(), calendar: c) }) }
            }
            for await (s, m) in g { out[s] = m?.factors ?? []; meals[s] = m?.meals ?? [] }
        }
        factorWeek = out
        factorMeals = meals
    }

    /// Porcelán: the scored days the calendar marks — the shown day's own week at once, the rest of its month as read.
    private var calendarMarks: Set<String> {
        // the shown day's week is the freshest read: it replaces the same days of an older week read
        let shown = store?.day?.week ?? []
        let fresh = Set(shown.map(\.date))
        return KajaCalendarMarks.scored(markWeeks.values.map { $0.filter { !fresh.contains($0.date) } } + [shown])
    }

    /// The weeks of the shown day's month, read in parallel; a past week is read once, the current one each time.
    private func loadMarks() async {
        guard let food else { return }
        let shown = store?.date ?? today
        let thisWeek = KajaCalendarMarks.weekReads(selected: today, today: today, calendar: cal).last
        let wanted = KajaCalendarMarks.weekReads(selected: shown, today: today, calendar: cal)
            .filter { markWeeks[$0] == nil || $0 == thisWeek }
        guard !wanted.isEmpty else { return }
        var got: [String: [KajaDay.WeekDay]] = [:]
        await withTaskGroup(of: (String, [KajaDay.WeekDay]?).self) { g in
            for monday in wanted { g.addTask { (monday, try? await food.kajaDay(monday).week) } }
            for await (monday, week) in g { if let week { got[monday] = week } }
        }
        markWeeks.merge(got) { _, new in new }
    }

    /// Keeps the job cards fresh while the page is open: every 2 s while Boop is still analysing, else every 15 s.
    private func watchJobs() async {
        while !Task.isCancelled {
            await refreshJobs()
            try? await Task.sleep(for: MealJobWatcher.anyWaiting(etel.pending) ? .seconds(2) : .seconds(15))
        }
    }

    private func refreshJobs() async {
        await etel.refreshPending(ritmus?.food)
        watcher.observe(etel.pending)
    }

    /// A tap on a job card (same routes as the Étel room's confirmation cards).
    private func cardAction(_ action: PendingCardAction, _ card: PendingDraft) {
        guard let box = ritmus?.food else { return }
        switch action {
        case .edit: composer = MealStart(entrance: .pick, card: card)
        case .retry: Task { await box.retry(card.id); await refreshJobs(); await box.flush(); await refreshJobs() }
        case .discard: Task { await box.discard(card.id); await refreshJobs() }
        case .save: Task {
            if case .saved(let saved) = await etel.saveCard(card, box: box) { moment.composerDone(saved, current: true) }
            await refreshJobs(); await reload()
        }
        case .retryPhoto: Task {
            if let food { toast = await box.retryPhoto(card.id, attacher: food) ? "A fotó felment" : "A fotót most nem tudom feltölteni" }
            await refreshJobs()
        }
        }
    }

    private func reload() async {
        markWeeks = [:]   // a saved or deleted meal can change a past day's score: the marks are read again
        await store?.refresh()
        if let food, let d = store?.date { await etel.loadDay(food: food, now: date(d)); await etel.loadWords(food: food) }
    }

    private func itemPages(meal: Binding<BoopCore.Meal?>, recipe: Binding<KajaRecipeRef?>, pantry: Binding<KajaPantryRef?>) -> KajaItemPages {
        KajaItemPages(meal: meal, recipe: recipe, pantry: pantry, etel: etel, undo: undo,
                      onChanged: { Task { await reload() } }, onToast: { toast = $0 },
                      onEat: { composer = MealStart(entrance: .serving, serving: $0) },
                      onRefine: { row, route in kamraSheet = .refine(row, route) })
    }

    /// What every sub-page keeps from the Kaja page under it: the toasts with „Visszavonás", the „+", the job watch.
    private var subPage: KajaSubPageChrome {
        KajaSubPageChrome(toast: $toast, undo: undo, onPlus: { openCapture() }, watch: { await watchJobs() })
    }

    /// One factor's page, in the look the switch picks (row 12, `mezo-r36n9.421.17`): both doors to it come here.
    @ViewBuilder private func factorPage(_ f: KVFactor, model: KVModel, onSwitch: @escaping (KVFactor) -> Void,
                                         onClose: @escaping () -> Void) -> some View {
        if PorcelanLook.on {
            PEtelFactorPage(factor: f, model: model, days: factorDays, week: factorWeek, dayMeals: factorMeals,
                            onSwitch: onSwitch, onMore: { Task { await loadFactorWeek(count: factorDays.count + 14) } },
                            onClose: onClose, onMeal: openMeal)
        } else {
            KajaFactorPage(factor: f, model: model, days: factorDays, week: factorWeek, dayMeals: factorMeals,
                           onSwitch: onSwitch, onMore: { Task { await loadFactorWeek(count: factorDays.count + 14) } },
                            onClose: onClose, onMeal: openMeal)
        }
    }

    /// The search's recipe row: the recipe page, once the recipes are read (both looks).
    private func openSearchRecipe(_ id: UUID) {
        Task {
            if let food, etel.recipes.first(where: { $0.id == id }) == nil { await etel.loadRecipes(food: food) }
            if sub == .search { subRecipe = KajaRecipeRef(id: id) }   // he may have gone back while it loaded
        }
    }

    private func openSubFactor(_ f: KVFactor) {
        lastSubFactor = f
        subFactor = f
        Task { await loadFactorWeek() }
    }

    private func openMeal(_ id: UUID) {
        if let m = etel.day?.meals.first(where: { $0.id == id }) {
            if subFactor != nil { factorMeal = m } else if sub != nil || factor != nil { subMeal = m } else { detailMeal = m }
        }
        else { toast = "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva." }
    }

    private func setGoal(_ key: String, _ value: Double?) async -> Bool {
        guard let food, let store else { return false }
        do {
            let g = try await food.setKajaGoal(key, value, date: store.date)
            await store.applied(g)
            return true
        } catch {
            toast = "Most nem sikerült elmenteni — próbáld újra."
            return false
        }
    }
}

/// A meal, a recipe or a pantry item opened from a Kaja page, one level above the page that opened it.
private struct KajaItemPages: ViewModifier {
    @Binding var meal: BoopCore.Meal?
    @Binding var recipe: KajaRecipeRef?
    @Binding var pantry: KajaPantryRef?
    let etel: EtelStore
    let undo: MealUndo
    let onChanged: () -> Void
    let onToast: (String) -> Void
    let onEat: (LookupItem) -> Void
    let onRefine: (PantryRow, PantryAddRoute) -> Void
    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $meal) { m in
            MealDetailPage(store: etel, initial: m, label: etelSlotLabel(m.slot), onSaved: onChanged,
                           onDelete: { meal, title in undo.delete(meal, title: title, in: etel) },
                           onClose: { meal = nil })
                .environment(\.nkRoomLook, EtelLook.kaja)
                .vkPage()
        }
            .navigationDestination(item: $recipe) { ref in
            RecipeDetailPage(recipeId: ref.id, store: etel, onLogged: onChanged, onClose: { recipe = nil })
                .environment(\.nkRoomLook, EtelLook.kaja)
                .vkPage()
        }
            .navigationDestination(item: $pantry) { ref in
            PantryItemDetailSheet(row: ref.row, store: etel, onEat: { facts in
                pantry = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); onEat(facts) }
            }, onToast: onToast, onRefine: { route in
                pantry = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); onRefine(ref.row, route) }
            })
            .environment(\.nkRoomLook, EtelLook.kaja)
            .vkPage()
        }
    }
}

/// Before the first read lands: a quiet loader, or why there is nothing (no network and no cache).
private struct KajaSubPageChrome: ViewModifier {
    @Binding var toast: String?
    let undo: MealUndo
    let onPlus: () -> Void
    let watch: () async -> Void
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) { if !PorcelanLook.on { VKFloatingPlus(raised: true, action: onPlus) } }   // Porcelán: the bar has the „+"
            .vkToast($toast, action: undo.action(for: toast)) { undo.undo() }
            .task { await watch() }
            .vkPage()
    }
}

struct KajaEmptyState: View {
    let problem: FoodFetchError?
    let loading: Bool
    let onClose: () -> Void
    let onRetry: () -> Void
    private var waiting: Bool { (loading && problem == nil) || ReviewSwitch.holdLoading }
    var body: some View {
        ScrollView {
            if waiting { skeleton } else {
                VStack(spacing: 12) {
                    VKPageHead("Kaja").padding(.top, 6)
                    PCSymbol(problem == .offline ? "wifi.slash" : "exclamationmark.triangle")
                        .font(.title).foregroundStyle(VK.ink3).padding(.top, 140)
                    Text(problem == .offline ? "Nincs net, és ez a nap még nincs elmentve." : "Most nem tudom betölteni a napot.")
                        .font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                    VKButton("Újra", primary: false, action: onRetry).frame(width: 160)
                }
                .padding(.horizontal, 16)
            }
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose)
    }

    /// The Kaja page's own shape: the week, the dial, the two small cards, the search row, the goals.
    private var skeleton: some View {
        VStack(spacing: VK.gap) {
            VStack(spacing: 18) {
                VKPageHead("Kaja", line: "Töltöm a napot").padding(.top, 6)
                VKSkeleton("Töltöm a napot") {
                    VStack(spacing: 32) {
                        HStack { ForEach(0..<7, id: \.self) { _ in VStack(spacing: 10) { VKBone(16, height: 10); VKBone(26, height: 26) }.frame(maxWidth: .infinity) } }
                        VKBone(168, height: 168, radius: 84)
                        VKBone(230, height: 12)
                    }
                    .vkShimmer()
                }
                .padding(.vertical, 10)
            }
            .padding(.horizontal, 16).padding(.bottom, 22)
            .background { VKHeroPanel(tone: .kaja) }
            VKSkeleton("") {
                VStack(spacing: VK.gap) {
                    HStack(spacing: VK.gap) {
                        ForEach(0..<2, id: \.self) { _ in
                            VKSkeletonCard { VStack(alignment: .leading, spacing: 12) { VKBone(80); VKBone(50); VKBone(height: 18) } }
                        }
                    }
                    VKSkeletonCard { VStack(alignment: .leading, spacing: 8) { VKBone(190, height: 16); VKBone(230, height: 11) } }
                    VKSkeletonCard {
                        VStack(alignment: .leading, spacing: 18) {
                            VKBone(110)
                            ForEach(0..<4, id: \.self) { _ in
                                VStack(spacing: 8) { HStack { VKBone(90); Spacer(); VKBone(100) }; VKBone(height: 5) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .accessibilityHidden(true)
        }
    }
}

struct KajaPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    /// nil = no running Rutin, so there is no weekly menu.
    var menu: EvadMenuStore?
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    @State private var grams = true

    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                KVHero(model: model, stale: stale, onClose: onClose, onPick: onPick, onCalendar: onCalendar,
                       onScore: { onOpen(.score) })
                VStack(spacing: VK.gap) {
                    if !pending.isEmpty { KajaJobCards(cards: pending, online: online, onAction: onCard) }
                    KVSmallCards(model: model)
                    KVSearchButton(onOpen: { onOpen(.search) })
                    if let menu { KVWeekCard(menu: menu, onOpen: onWeek) }
                    KVGoalsCard(model: model, onOpen: { onOpen(.goals) }).vkTint(VKHue.kaja.strong, at: .topTrailing, strength: 0.16)
                    KVMacroCard(model: model, grams: $grams).vkTint(VK.fat, at: .topLeading, strength: 0.16).vkTint(VK.protein, at: .bottomTrailing, strength: 0.14)
                    KVNetEnergyCard(model: model).vkTint(VK.terheles, at: .bottomLeading, strength: 0.16).vkTint(VK.alvas, at: .topTrailing, strength: 0.14)
                    if !model.meals.isEmpty {
                        KVGlucoseCard(model: model, onMeal: onMeal).vkTint(VK.terheles2, at: .top, strength: 0.14)
                    }
                    VKSectionTitle("Minőségi tényezők")
                    KVFactorList(factors: KVFactor.all(model.factors), onTap: onFactor)
                    VKSectionTitle("Idővonal")
                    if model.meals.isEmpty {
                        Text(model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." : "Erre a napra nincs rögzített étkezés.")
                            .font(.subheadline).foregroundStyle(VK.ink3).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    KVDayGrid(model: model, onMeal: onMeal, onAdd: onAdd)
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: onClose) { VKCalendarButton(action: onCalendar) }
    }
}

// MARK: - Hero: back, title + date, calendar, week strip, the dial

private struct KVHero: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void
    let onCalendar: () -> Void
    let onScore: () -> Void

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    private var dateLine: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: model.date) else { return model.date }
        f.dateFormat = "MMMM d., EEEE"
        return (model.isToday ? "Ma · " : "") + f.string(from: d)
    }

    private var days: [VKWeekDay] {
        model.week.enumerated().map { i, d in
            let number = String(Int(d.date.suffix(2)) ?? 0)
            let mark: VKWeekDay.Mark = d.score.map { .ring(Double($0) / 100) } ?? .none
            let spoken = d.score.map { "pontszám \($0)" } ?? (d.locked ? "zárva" : "nincs pontszám")
            return VKWeekDay(date: d.date, letter: Self.letters[i % 7], number: number, isToday: d.date == todayKey,
                             isSelected: d.date == model.date, mark: mark, accessibility: "\(Self.letters[i % 7]) \(number), \(spoken)")
        }
    }
    private var todayKey: String { model.isToday ? model.date : "" }

    var body: some View {
        VStack(spacing: 18) {
            VKPageHead("Kaja", line: dateLine).padding(.top, 6)
            if !days.isEmpty { VKWeekStrip(days: days, hue: .kaja, onPick: onPick) }
            if stale {
                Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")
                    .font(.caption).foregroundStyle(VK.ink3)
            }
            HStack(spacing: 26) {
                KVFork()
                VKDialRing(value: model.score.map(Double.init), word: model.dayWord, hue: .kaja,
                           state: model.locked ? .locked : (model.score == nil ? .nodata : .normal), size: 168,
                           accessibilityName: "Kaja-pontszám")
                KVKnife()
            }
            .padding(.top, 14)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
            .onTapGesture(perform: onScore)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Megnyitja, miből áll a pontszám")
            Group {
                if model.locked {
                    if model.isToday {
                        (Text("Rögzíts még ") + Text("\(model.kcalToUnlock) kcal").bold().foregroundStyle(VK.ink)
                         + Text("-t a mai pontszámhoz."))
                    } else {
                        Text("Kevés rögzítés ezen a napon.")
                    }
                } else if model.score != nil {
                    Text(model.summary)
                } else {
                    Text(model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzítés.")
                }
            }
            .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center).padding(.horizontal, 24)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 26)
        .background { VKHeroPanel(tone: .kaja) }
    }
}

// MARK: - Small cards: Minőség · Vércukorhatás

private struct KVSmallCards: View {
    let model: KVModel
    var body: some View {
        HStack(spacing: VK.gap) {
            small(icon: "rosette", title: "Minőség", value: model.locked ? nil : model.qualityWord.map(kajaSentence),
                  sub: "\(model.factors.filter { $0.points > 0 }.count) pozitív tényező", fraction: model.qualityFraction)
            small(icon: "waveform.path.ecg", title: "Vércukorhatás", value: model.locked ? nil : model.glucoseWord.map(kajaSentence),
                  sub: model.spikes == 0 ? "nem volt nagy kiugrás" : "\(model.spikes) várható kiugrás",
                  fraction: max(0.05, 1 - Double(model.spikes) / 3))
        }
    }
    private func small(icon: String, title: String, value: String?, sub: String, fraction: Double) -> some View {
        VKGlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VKCardHead(icon: icon, title: title, arrow: false)
                if let value {
                    Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    VKTickBar(fraction: fraction, hue: VKHue.kaja.strong, count: 22)
                    Text(sub).font(.footnote).foregroundStyle(VK.ink3)
                } else {
                    Text("–").font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink3)
                    Text(model.locked ? "zárva" : "nincs adat").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One search door: Receptek · Ételek · Kamra

private struct KVSearchButton: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(VKHue.kaja.text)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Receptek, ételek, kamra").font(.headline).foregroundStyle(VK.ink)
                    Text("Keress, és egy érintéssel rögzítsd").font(.footnote).foregroundStyle(VK.ink3)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(16)
            .background { VKGlass(radius: 22) }
            .vkTint(VKHue.kaja.strong, at: .leading, strength: 0.18)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a kereső oldalt")
    }
}

// MARK: - The week: menu and shopping list

private struct KVWeekCard: View {
    let menu: EvadMenuStore
    let onOpen: (KajaRoot.Week) -> Void

    var body: some View {
        VStack(spacing: 0) {
            door("kaja-edzes-calendar", "Heti menü", menuLine) { onOpen(.menu) }
            if let l = menu.list {
                let live = l.items.filter { !$0.removed }
                Rectangle().fill(VK.track).frame(height: 1).padding(.leading, 62)
                door("kaja-veg-fruit", "Bevásárlólista", live.isEmpty ? "Még üres" : "\(live.count(where: \.checked)) / \(live.count) a kosárban") { onOpen(.list) }
            }
        }
        .background { VKGlass(radius: 22) }
        .vkTint(VKHue.kaja.strong, at: .trailing, strength: 0.14)
    }

    private var menuLine: String {
        guard let w = menu.week else { return menu.menuProblem == nil ? "Töltöm" : "Most nem tudom betölteni" }
        let when = menu.showsNextWeek ? "Jövő hét" : "E hét"
        return switch w.status {
        case "seeding": "Válaszd ki a recepteket hozzá"
        case "none": when + " · még nincs menü"
        case "proposed": when + " · jóváhagyásra vár"
        default: when + " · jóváhagyva"
        }
    }

    private func door(_ art: String, _ title: String, _ line: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(art).resizable().scaledToFit().frame(width: 34, height: 34).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.footnote).foregroundStyle(VK.ink2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).padding(.vertical, 13).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine)
    }
}

// MARK: - Kaja-célok

private struct KVGoalsCard: View {
    let model: KVModel
    let onOpen: () -> Void
    var body: some View {
        let (met, of) = model.goalsMet
        Button(action: onOpen) {
            VKGlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "target", title: "Kaja-célok", trailing: "\(met) / \(of) teljesült")
                    group("Energia és makrók", model.goalsEnergy)
                    group("Érd el", Array(model.goalsTarget.prefix(3)), more: model.goalsTarget.count - 3)
                    group("Ne lépd túl", model.goalsLimit)
                }
            }
        }
        .buttonStyle(.plain)
    }
    private func group(_ title: String, _ goals: [KVGoal], more: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased()).font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(VK.ink3)
                Spacer()
                if more > 0 { Text("+\(more) további cél").font(.caption2).foregroundStyle(VK.ink3) }
            }
            ForEach(goals) { g in KVGoalBar(goal: g, compact: true) }
        }
    }
}

struct KVGoalBar: View {
    let goal: KVGoal
    var compact = false
    var body: some View {
        let over = goal.kind == .limit && (goal.value ?? 0) > goal.goal
        let fraction = goal.goal > 0 ? min((goal.value ?? 0) / goal.goal, 1) : 0
        let color: Color = goal.kind == .limit ? (over ? VK.worse : VK.ink2) : VKHue.kaja.strong
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center) {
                Image(goal.art).resizable().scaledToFit().frame(width: compact ? 18 : 22, height: compact ? 18 : 22).accessibilityHidden(true)
                Text(goal.name).font(compact ? .footnote.weight(.medium) : .subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                if goal.own { Text("saját cél").font(.caption2.weight(.semibold)).foregroundStyle(VKHue.kaja.text) }
                Spacer()
                if let v = goal.value {
                    Text("\(fmt(v)) / \(fmt(goal.goal)) \(goal.unit)").font(.footnote).monospacedDigit()
                        .foregroundStyle(over ? VK.worse : VK.ink2)
                } else {
                    Text("nincs adat").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    if goal.value != nil {
                        Capsule().fill(color).frame(width: max(geo.size.width * fraction, 4))
                            .shadow(color: color.opacity(0.5), radius: 4)
                    }
                    if goal.kind == .limit {
                        Rectangle().fill(VK.fg.opacity(0.5)).frame(width: 1.5).offset(x: geo.size.width - 1.5)
                    }
                }
            }
            .frame(height: compact ? 5 : 7)
        }
        .accessibilityElement(children: .combine)
    }
    private func fmt(_ v: Double) -> String {
        v < 10 && v != floor(v) ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded()))
    }
}

// MARK: - Makrók

private struct KVMacroCard: View {
    let model: KVModel
    @Binding var grams: Bool
    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Makrók").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    Spacer()
                    HStack(spacing: 0) {
                        seg("g", grams) { grams = true }
                        seg("%", !grams) { grams = false }
                    }
                    .padding(3).background(Capsule().fill(VK.fg.opacity(0.08)))
                }
                HStack(alignment: .top, spacing: 14) {
                    col(model.fat, model.fatGoal, .fat, kcalPer: 9)
                    col(model.carbs, model.carbsGoal, .carbs, kcalPer: 4)
                    col(model.protein, model.proteinGoal, .protein, kcalPer: 4)
                }
            }
        }
    }
    private func seg(_ t: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? VK.ink : VK.ink3)
                .frame(width: 40, height: 30).background(Capsule().fill(on ? VK.fg.opacity(0.16) : .clear))
        }.buttonStyle(.plain)
    }
    private func col(_ v: Double, _ goal: Double, _ macro: DayMacro, kcalPer: Double) -> some View {
        let hue = macro.hue
        let total = model.fat * 9 + model.carbs * 4 + model.protein * 4
        return VStack(alignment: .leading, spacing: 10) {
            VKDots(fraction: v / goal, hue: hue, cols: 8, rows: 6)
            Text(grams ? "\(Int(v)) g" : "\(Int((v * kcalPer / max(total, 1) * 100).rounded())) %")
                .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
            HStack(spacing: 5) {
                VKMacroIcon(macro: macro, size: 18)
                Text(macro.word.prefix(1).uppercased() + macro.word.dropFirst()).font(.subheadline.weight(.medium)).foregroundStyle(hue)
            }
            Text("cél \(Int(goal)) g").font(.caption).foregroundStyle(VK.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Nettó energia

private struct KVNetEnergyCard: View {
    let model: KVModel
    var body: some View {
        let net = model.net ?? model.eaten - (model.burned ?? 0)
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        VKNumber("\(net)", unit: "kcal")
                        Text(model.burned == nil ? "Evett energia (nincs mozgásadat)" : "Nettó energia").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer()
                    HStack(spacing: 14) {
                        label(burnedEnergyArt, model.burned.map(String.init) ?? "–", "égetett")
                        label(DayMacro.kcal.art, "\(model.eaten)", "evett")
                    }
                }
                // The scale shows as soon as either side has a number: a morning with no movement yet still
                // places what was eaten on it, and a day with only movement places the burn (owner 2026-12-08).
                if model.burned != nil || model.eaten > 0 { KVNetScale(net: Double(net)) }
            }
        }
    }
    /// Burned is the bolt, eaten the kcal flame: the same drawn icons as everywhere else (owner 2026-12-08).
    private func label(_ art: String, _ v: String, _ t: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Image(art).resizable().scaledToFit().frame(width: 18, height: 18).accessibilityHidden(true)
                Text(v).font(.headline).monospacedDigit().foregroundStyle(VK.ink)
            }
            Text(t).font(.caption).foregroundStyle(VK.ink3)
        }
    }
}

private struct KVNetScale: View {
    let net: Double
    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let w = geo.size.width
                let x = (min(max(net, -1500), 1500) + 1500) / 3000 * w
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [VK.worse, VK.terheles, VK.terheles2, .white.opacity(0.85), VK.fat, VK.alvas],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(height: 10)
                        .shadow(color: VK.fat.opacity(0.4), radius: 6)
                    Circle().fill(VK.ground).frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                        .offset(x: x - 10)
                }
                .frame(height: 20)
            }
            .frame(height: 20)
            HStack {
                ForEach(["−1500", "−750", "0", "+750", "+1500"], id: \.self) { t in
                    Text(t).font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                    if t != "+1500" { Spacer() }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Vércukorhatás day curve (estimated)

private struct KVGlucoseCard: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VKCardHead(icon: "waveform.path.ecg", title: "Vércukorhatás ma", arrow: false)
                    Text("becsült").font(.caption2.weight(.bold)).foregroundStyle(VK.ink3)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().strokeBorder(VK.ink3, lineWidth: 1))
                }
                KVGlucoseCurve(meals: model.meals, from: 6, to: 23, now: model.nowHour ?? 23, onMeal: onMeal)
                    .frame(height: 120)
                HStack(spacing: 14) {
                    legend(VKHue.kaja.strong, "szépen simít")
                    legend(VK.terheles2, "szelídebb domb")
                    legend(VK.terheles, "megdobja")
                }
            }
        }
    }
    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 7, height: 7); Text(t).font(.caption2).foregroundStyle(VK.ink3) }
    }
}

struct KVGlucoseCurve: View {
    let meals: [KVMeal]
    let from: Double
    let to: Double
    let now: Double
    var hourLabels = true
    var onMeal: (UUID) -> Void = { _ in }

    private func color(_ level: GlucoseLevel) -> Color {
        switch level { case .low: VKHue.kaja.strong; case .mid: VK.terheles2; case .high: VK.terheles }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 22
            let end = max(from, min(now, to))
            let values = glucoseDayCurve(meals: meals.map { (at: $0.hour, band: $0.glucose) }, from: from, to: end, step: 0.05)
            // a gap (unknown band) breaks the line: each run of known points is drawn on its own
            let pts: [CGPoint?] = values.enumerated().map { i, v in
                v.map { CGPoint(x: ((from + Double(i) * 0.05 - from) / (to - from)) * w, y: h - CGFloat($0) / 1.1 * (h - 8) - 4) }
            }
            let runs: [[CGPoint]] = pts.reduce(into: [[]]) { acc, p in
                if let p { acc[acc.count - 1].append(p) } else if !(acc.last?.isEmpty ?? true) { acc.append([]) }
            }.filter { $0.count > 1 }
            ZStack(alignment: .topLeading) {
                // baseline
                Path { p in p.move(to: CGPoint(x: 0, y: h - 4)); p.addLine(to: CGPoint(x: w, y: h - 4)) }
                    .stroke(VK.hairline, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                // area + line
                Path { p in
                    for run in runs {
                        guard let first = run.first, let last = run.last else { continue }
                        p.move(to: CGPoint(x: first.x, y: h - 4))
                        run.forEach { p.addLine(to: $0) }
                        p.addLine(to: CGPoint(x: last.x, y: h - 4)); p.closeSubpath()
                    }
                }
                .fill(LinearGradient(colors: [VK.terheles.opacity(0.35), VKHue.kaja.strong.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                Path { p in
                    for run in runs {
                        guard let first = run.first else { continue }
                        p.move(to: first); run.dropFirst().forEach { p.addLine(to: $0) }
                    }
                }
                .stroke(LinearGradient(colors: [VK.terheles, VK.terheles2, VKHue.kaja.light], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .shadow(color: VK.terheles.opacity(0.5), radius: 6)
                // meal markers on the time axis
                ForEach(meals) { m in
                    let x = ((m.hour - from) / (to - from)) * w
                    Button { onMeal(m.id) } label: {
                        Circle().fill(m.glucose.map(color) ?? VK.ink3).frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(VK.ground, lineWidth: 2))
                            .frame(width: 30, height: 30).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(m.name), \(KVModel.time(m.hour)), vércukorhatás: \(m.glucose?.word ?? "nincs adat")")
                    .position(x: x, y: h - 4)
                }
                // now line
                let nx = ((min(now, to) - from) / (to - from)) * w
                if now < to { Rectangle().fill(VK.fg.opacity(0.35)).frame(width: 1, height: h).position(x: nx, y: h / 2) }
                // hour labels
                ForEach(hourLabels ? [6, 10, 14, 18, 22] : [], id: \.self) { hr in
                    Text("\(hr):00").font(.caption2).monospacedDigit().foregroundStyle(VK.ink3)
                        .position(x: min(max((Double(hr) - from) / (to - from) * w, 16), w - 16), y: h + 13)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Becsült vércukorhatás a nap során, étkezésenként")
    }
}

// MARK: - Minőségi tényezők — all on the page, each its own colour, tap → detail sheet

struct KVFactorList: View {
    let factors: [KVFactor]
    let onTap: (KVFactor) -> Void
    var body: some View {
        VStack(spacing: 8) {
            ForEach(factors) { f in
                Button { onTap(f) } label: { KVFactorRow(factor: f) }.buttonStyle(.plain)
            }
        }
    }
}

struct KVFactorRow: View {
    let factor: KVFactor
    var body: some View {
        HStack(spacing: 12) {
            VKGlossIcon(symbol: factor.icon, hue: factor.hue, size: 19, art: factor.key).frame(width: 34, height: 34)
                .opacity(factor.hasData ? 1 : 0.5)
            Text(factor.name).font(.body.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 6)
            KVFactorBar(points: factor.points, max: factor.max, limit: factor.isLimit, hue: factor.hue).frame(width: 70, height: 12)
                .opacity(factor.hasData ? 1 : 0.35)
            Text(factor.hasData ? rounded : "–").accessibilityLabel(factor.hasData ? rounded : "nincs adat").font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(factor.points > 0 ? VK.better : (factor.points < 0 ? VK.worse : VK.ink3))
                .frame(minWidth: 36, alignment: .trailing)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background { VKGlass(radius: 18) }
        .vkTint(factor.hue, at: .leading, strength: 0.12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    /// The list shows whole points; the detail page keeps the decimal.
    var rounded: String {
        let v = factor.points.rounded()
        return v > 0 ? "+\(Int(v))" : (v < 0 ? "−\(Int(abs(v)))" : "0")
    }
    var signed: String {
        let v = factor.points
        let s = v == floor(v) ? String(Int(abs(v))) : String(format: "%.1f", abs(v)).replacingOccurrences(of: ".", with: ",")
        return v > 0 ? "+\(s)" : (factor.isLimit ? "−\(s)" : s)
    }
}

/// Positive: a fill from the left in the factor's colour; a limit: a tick at its threshold, red past it.
struct KVFactorBar: View {
    let points: Double
    let max: Double
    let limit: Bool
    let hue: Color
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let f = max > 0 ? Swift.min(abs(points) / max, 1) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track).frame(height: 6)
                if limit {
                    Rectangle().fill(VK.fg.opacity(0.45)).frame(width: 1.5, height: 12).offset(x: w * 0.35)
                    if f > 0 { Capsule().fill(VK.worse).frame(width: w * 0.65 * f, height: 6).offset(x: w * 0.35) }
                    Circle().fill(.white).frame(width: 11, height: 11).offset(x: w * 0.35 + w * 0.65 * f - 5.5)
                } else {
                    Capsule().fill(LinearGradient(colors: [hue.opacity(0.55), hue], startPoint: .leading, endPoint: .trailing))
                        .frame(width: Swift.max(w * f, 6), height: 6)
                    Circle().fill(.white).frame(width: 11, height: 11).offset(x: Swift.max(w * f - 5.5, 0))
                        .shadow(color: hue, radius: 4)
                }
            }
            .frame(height: 12)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Idővonal — the full day on the page: hour grid, „+" on every hour, meals as small cards

struct KVDayGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    private let hourHeight: CGFloat = 58
    private let from = 6, to = 23

    var body: some View {
        VKGlassCard(padding: 12) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(from..<to, id: \.self) { h in
                        HStack(spacing: 8) {
                            Text(String(format: "%02d:00", h)).font(.caption).monospacedDigit()
                                .foregroundStyle(VK.ink3).frame(width: 40, alignment: .leading)
                            Button { onAdd(h) } label: {
                                Image(systemName: "plus").font(.caption2.weight(.bold)).foregroundStyle(VK.ink3)
                                    .frame(width: 24, height: 24).background(Circle().fill(VK.fg.opacity(0.06)))
                                    .frame(width: 34, height: 34).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Étkezés rögzítése \(h) órára")
                            Rectangle().fill(VK.hairline).frame(height: 1)
                        }
                        .frame(height: hourHeight, alignment: .top)
                    }
                }
                if let now = model.nowHour, now >= Double(from), now < Double(to) {
                    Rectangle().fill(KajaHue.water).frame(height: 1.5)
                        .offset(y: y(now) + 11).padding(.leading, 40)
                        .accessibilityHidden(true)
                }
                ForEach(model.meals) { m in
                    Button { onMeal(m.id) } label: { mealCard(m) }.buttonStyle(.plain)
                        .padding(.leading, 74).offset(y: y(m.hour) + 2)
                }
            }
        }
    }

    private func y(_ hour: Double) -> CGFloat { CGFloat(min(max(hour, Double(from)), Double(to) - 0.5) - Double(from)) * hourHeight }

    private func mealCard(_ m: KVMeal) -> some View {
        HStack(spacing: 10) {
            VKGlossIcon(symbol: m.icon, hue: VKHue.kaja.light, size: 17).frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 7) {
                    VKMacroChip(macro: .kcal, amount: Double(m.kcal), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .protein, amount: Double(m.p), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .carbs, amount: Double(m.c), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                    VKMacroChip(macro: .fat, amount: Double(m.f), iconSize: 12, font: .caption2.weight(.semibold), capsule: false)
                }
            }
            Spacer(minLength: 4)
            VKMiniScore(score: m.score)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background { VKGlass(radius: 16) }
        .vkTint(VKHue.kaja.strong, at: .leading, strength: 0.14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
    }
}

/// A recipe opened from the Kaja search (its own page, full screen).
struct KajaRecipeRef: Identifiable, Hashable { let id: UUID }

/// A pantry food opened from Kaja's search as a full page.
struct KajaPantryRef: Identifiable, Hashable {
    let row: PantryRow; var id: String { row.rowKey }
    static func == (a: KajaPantryRef, b: KajaPantryRef) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

#if DEBUG
/// `-previewEtelSub` opens its page once per launch (`KajaRoot`'s review hook).
@MainActor enum KajaPreviewOnce { static var done = false }
#endif
