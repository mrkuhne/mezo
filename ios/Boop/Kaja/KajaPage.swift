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
    @State private var toast: String?
    /// Background meal analyses (mezo-r36n9.303): the cards on the page and the „Kész a naplózás" drawer.
    @State private var watcher = MealJobWatcher()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openCapture) private var openCapture
    @Environment(\.atlasTabRoot) private var tabRoot
    @Environment(AtlasDay.self) private var atlasDay: AtlasDay?

    enum Sub: String, Identifiable { case score, search, goals; var id: String { rawValue } }
    /// The weekly menu and its shopping list, back with `mezo-r36n9.417`.
    enum Week: String, Identifiable, Hashable { case menu, list; var id: String { rawValue } }
    @State private var week: Week?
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
        // the shared day of the five places (mezo-r36n9.429): follow another page's pick, and a meal saved from the
        // shell's global „+" shows without a refresh (the old Étel room did the same, `mezo-r36n9.239`)
        .onChange(of: atlasDay?.picked, initial: true) { _, picked in adopt(picked) }
        .onChange(of: ritmus?.shellMealTick) { Task { await reload() } }
        .navigationDestination(item: $sub) { which in
            if let model {
                Group {
                    switch which {
                    case .search: KajaSearchPage(onClose: { sub = nil },
                                                 onLog: { start in composer = start },
                                                 onOpenRecipe: { id in Task {
                                                     if let food, etel.recipes.first(where: { $0.id == id }) == nil { await etel.loadRecipes(food: food) }
                                                     if sub == .search { subRecipe = KajaRecipeRef(id: id) }   // he may have gone back while it loaded
                                                 } },
                                                 onOpenPantry: { row in subPantry = KajaPantryRef(row: row) })
                    case .goals: KajaGoalsPage(model: model, onClose: { sub = nil },
                                               onSet: setGoal)
                    case .score: KajaScorePage(model: model, onClose: { sub = nil },
                                               onMeal: openMeal)
                    }
                }
                .modifier(itemPages(meal: $subMeal, recipe: $subRecipe, pantry: $subPantry))
                .modifier(subPage)
            }
        }
        .navigationDestination(isPresented: Binding(get: { factor != nil }, set: { if !$0 { factor = nil } })) {
            if let factor = factor ?? lastFactor, let model {   // the closing page keeps its content
                KajaFactorPage(factor: factor, model: model, days: factorDays, week: factorWeek, dayMeals: factorMeals,
                               onSwitch: { f in withAnimation(.smooth(duration: 0.25)) { self.factor = f } },
                               onMore: { Task { await loadFactorWeek(count: factorDays.count + 14) } },
                               onClose: { self.factor = nil },
                               onMeal: openMeal)
                    .modifier(itemPages(meal: $subMeal, recipe: $subRecipe, pantry: $subPantry))
                    .modifier(subPage)
            }
        }
        .navigationDestination(item: $week) { w in
            Group {
                switch w {
                case .menu: EtelMenuPage(crumb: "Étel", close: { week = nil }, openRecipes: { week = nil; sub = .search },
                                         picture: { etel.picture(of: $0) }, look: EtelLook.kaja)
                case .list: EtelListPage(crumb: "Étel", close: { week = nil }, openMenu: { week = .menu })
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
            if closed { subMeal = nil; subRecipe = nil; subPantry = nil }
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
            VKCalendarSheet(selected: date(store?.date ?? today), hue: .kaja, latest: Date()) { picked in
                calendarOpen = false
                Task { await select(ymd(picked)) }
            }
            .vkSheetStyle()
        }
        .vkToast($toast, action: undo.action(for: toast)) { undo.undo() }
        .sheet(item: $watcher.offer) { card in
            KajaReadyDrawer(card: card, onOpen: {
                watcher.offer = nil
                Task { try? await Task.sleep(for: .milliseconds(450)); composer = MealStart(entrance: .pick, card: card) }
            }, onLater: { watcher.offer = nil })
            .vkSheetStyle([.height(330)])
        }
        .task { await watchJobs() }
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
            let first = atlasDay?.picked.flatMap { $0 <= today ? $0 : nil } ?? today   // a day another page picked
            await s.load(date: first)
            await etel.loadDay(food: food, now: date(first))
            await etel.loadWords(food: food)   // Boop's written verdicts on the meal pages
        }
    }

    @ViewBuilder private var page: some View {
        if let model, !ReviewSwitch.holdLoading {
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
                     menu: HiddenAreas.isHidden(.menu) || evad?.overview == nil ? nil : evad?.menu, onWeek: { week = $0 },
                     onToday: { Task { await select(today) } },
                     onRefresh: { await reload() })
        } else {
            KajaEmptyState(problem: store?.problem, loading: store?.loading ?? true, onClose: onClose,
                           onRetry: { Task { await reload() } }, date: store?.date,
                           onCalendar: { calendarOpen = true })
        }
    }

    /// A „+" on an hour: today in the past hours, or any hour of a past day; a future hour opens as now.
    private func at(_ hour: Int) -> Date? {
        guard let d = store?.date, let t = cal.date(bySettingHour: hour, minute: 0, second: 0, of: date(d)) else { return nil }
        return t < Date() ? t : nil
    }

    /// Another page picked a day (or went back to today): follow it when this page can show it (never a future day).
    private func adopt(_ picked: String?) {
        guard let store else { return }   // the first read picks it up (`.task` below)
        let target = picked ?? today
        guard target <= today, target != store.date else { return }
        Task { await select(target) }
    }

    private func select(_ d: String) async {
        let shared: String? = d == today ? nil : d
        if atlasDay?.picked != shared { atlasDay?.picked = shared }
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

    private func openMeal(_ id: UUID) {
        if let m = etel.day?.meals.first(where: { $0.id == id }) {
            if sub != nil || factor != nil { subMeal = m } else { detailMeal = m }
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
            .overlay(alignment: .bottom) { VKFloatingPlus(raised: true, action: onPlus) }
            .vkToast($toast, action: undo.action(for: toast)) { undo.undo() }
            .task { await watch() }
            .vkPage()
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

// MARK: - Vércukorhatás day curve (estimated)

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

struct KVFactorRow: View {
    let factor: KVFactor
    var body: some View {
        HStack(spacing: 12) {
            VKGlossIcon(symbol: factor.icon, hue: factor.hue, size: 19, art: factor.key).frame(width: 34, height: 34)
                .opacity(factor.hasData ? 1 : 0.5)
            Text(factor.name).font(.subheadline.weight(.semibold)).foregroundStyle(RZ.ink).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 6)
            KVFactorBar(points: factor.points, max: factor.max, limit: factor.isLimit, hue: factor.hue).frame(width: 56, height: 12)
                .opacity(factor.hasData ? 1 : 0.35)
            Text(factor.hasData ? rounded : "–").accessibilityLabel(factor.hasData ? rounded : "nincs adat").font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(factor.points > 0 ? VK.better : (factor.points < 0 ? VK.worse : VK.ink3))
                .frame(minWidth: 36, alignment: .trailing)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
        }
        .frame(minHeight: 44)
        .rzWell(padding: 10, radius: 16)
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

/// A recipe opened from the Kaja search (its own page, full screen).
struct KajaRecipeRef: Identifiable, Hashable { let id: UUID }

/// A pantry food opened from Kaja's search as a full page.
struct KajaPantryRef: Identifiable, Hashable {
    let row: PantryRow; var id: String { row.rowKey }
    static func == (a: KajaPantryRef, b: KajaPantryRef) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
