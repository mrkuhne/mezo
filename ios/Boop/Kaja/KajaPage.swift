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
    /// How many changes of the day had been told when the page last read: what it already holds is not read again.
    @State private var readAt = -1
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

    var body: some View {
        page
        .animation(reduceMotion ? nil : VKMotion.reveal, value: store?.day == nil)   // the skeleton fades into the day
        .background(PC.ground.ignoresSafeArea())
        .navigationDestination(item: $sub) { which in
            if let model {
                Group {
                    switch which {
                    // Row 12 (mezo-r36n9.421.17): every way in comes through this door
                    case .search:
                        PEtelSearchPage(onClose: { sub = nil }, onLog: { start in composer = start },
                                        onOpenRecipe: openSearchRecipe, onOpenPantry: { row in subPantry = KajaPantryRef(row: row) })
                    case .goals:
                        PEtelGoalsPage(model: model, onClose: { sub = nil }, onSet: setGoal)
                    case .score:
                        PEtelScorePage(model: model, onClose: { sub = nil }, onMeal: openMeal, onFactor: openSubFactor)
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
                    // Row 15 (mezo-r36n9.421.64): the pantry's own page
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
                                             // choosing the first ones needs the whole list, not the empty filter
                                             let w = evad?.menu.week
                                             recipesMenuOnly = w?.status != "seeding" && (w?.allowedCount ?? 0) > 0
                                             sub = .recipes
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
            PCCalendarSheet(selected: date(store?.date ?? today), hue: .food, marks: calendarMarks, latest: Date()) { picked in
                calendarOpen = false
                pickDay(ymd(picked))
            }
            .pcSheetStyle()
        }
        .task(id: calendarOpen) { if calendarOpen { await loadMarks() } }
        // over the recipe list and the pantry their own line says it: a covered page's would take it away at once (row 14b)
        .vkToast(sub == .recipes || sub == .pantry ? .constant(nil) : $toast, action: undo.action(for: toast)) { undo.undo() }
        .sheet(item: $watcher.offer) { card in
            let open: () -> Void = {
                watcher.offer = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); composer = MealStart(entrance: .pick, card: card) }
            }
            PEtelReadyDrawer(card: card, onOpen: open, onLater: { watcher.offer = nil })
                .pcSheetStyle([.height(340), .large])
        }
        .task { await watchJobs() }
        #if DEBUG
        // review stills: `-previewEtelSub score|quality|glucose|factors|goals|search|meal|recipe` opens that page, `factor` the
        // first factor's page; `pantry` the shelf (row 15), `calendar` the day picker with its marks, `ready` the drawer of a finished background
        // analysis (mezo-r36n9.421.5, .17). Once per launch: the page's task runs again whenever the Étel page comes
        // back, and it must not pull him back to the same page every time.
        .task {
            guard !KajaPreviewOnce.done, let raw = UserDefaults.standard.string(forKey: "previewEtelSub") else { return }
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
        // a meal from the „+", a chat card or another page, a sport that raised the day's goal (`mezo-r36n9.585`)
        .onDayChange(store?.date, readAt: { readAt }) { await reload() }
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
            // the note waits for a failed read: a cached day being refreshed is not „no net"
            PEtelPage(model: model, stale: ReviewSwitch.stale || (store.map { $0.stale && !$0.loading } ?? false), onClose: onClose,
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
            let shown = store?.date ?? today
            PEtelStateFace(problem: store?.problem, loading: store?.loading ?? true, shown: date(shown), isToday: shown == today,
                           onClose: onClose,
                           onCalendar: { calendarOpen = true }, onToday: { pickDay(today) },
                           onRetry: { Task { await reload() } })
                .refreshable { await reload() }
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
        readAt = ritmus?.days.reports ?? 0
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

    /// One factor's page (row 12, `mezo-r36n9.421.17`): both doors to it come here.
    @ViewBuilder private func factorPage(_ f: KVFactor, model: KVModel, onSwitch: @escaping (KVFactor) -> Void,
                                         onClose: @escaping () -> Void) -> some View {
        PEtelFactorPage(factor: f, model: model, days: factorDays, week: factorWeek, dayMeals: factorMeals,
                        onSwitch: onSwitch, onMore: { Task { await loadFactorWeek(count: factorDays.count + 14) } },
                        onClose: onClose, onMeal: openMeal)
    }

    /// The search's recipe row: the recipe page, once the recipes are read.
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
            .vkToast($toast, action: undo.action(for: toast)) { undo.undo() }
            .task { await watch() }
            .vkPage()
    }
}

// MARK: - Minőségi tényezők — all on the page, each its own colour, tap → detail sheet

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
