import SwiftUI
import BoopCore
import BoopDesign

/// Everything the Étel page keeps between renders: the same stores the Kaja page used (`KajaStore` for the server's
/// day, `EtelStore` for the meals' full objects, photos and the coach's words, `MealUndo`, `MealMomentModel`,
/// `MealJobWatcher`), wired the way `KajaRoot` wires them. The page is only a face: no number is computed here that
/// the server did not send, and a missing value stays `nil`.
@MainActor @Observable
final class MentaEtelModel {
    private(set) var store: KajaStore?
    let etel = EtelStore()
    let undo = MealUndo()
    let moment = MealMomentModel()
    let watcher = MealJobWatcher()
    var toast: String?

    /// The factor page's days (oldest first), each day's factors and meals (nil = could not load).
    private(set) var factorDays: [String] = []
    private(set) var factorWeek: [String: [KVFactor]] = [:]
    private(set) var factorMeals: [String: [KVMeal]] = [:]
    /// Pantry rows opened from the search page, by `rowKey` (a route carries only the key).
    var pantryRows: [String: PantryRow] = [:]

    @ObservationIgnored private var food: FoodClient?
    @ObservationIgnored private var box: FoodOutbox?

    var cal: Calendar { food?.calendar ?? .current }
    var todayKey: String { ymd(Date()) }

    func ymd(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func date(_ ymd: String) -> Date {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date()
    }

    /// The server's day as the cards draw it; nil until the first read lands.
    var kv: KVModel? {
        store?.day.map { KVModel($0, today: todayKey, now: Date(), calendar: cal) }
    }

    /// The raw meals of the shown day (slot and photo flag the view model does not keep).
    var meals: [KajaMeal] {
        (store?.day?.meals ?? []).sorted { ($0.at ?? .distantPast) < ($1.at ?? .distantPast) }
    }

    // MARK: day

    /// Shows `key`: the first call creates the store and wires the callbacks, every later one selects the day.
    func show(key: String, food: FoodClient?, cache: ServerCache?, ritmus: RitmusEnvironment?) async {
        guard let food else { return }
        self.food = food
        self.box = ritmus?.food
        if store == nil {
            undo.onToast = { [weak self] in self?.toast = $0 }
            undo.onClear = { [weak self] in if self?.toast == $0 { self?.toast = nil } }
            undo.onCommitted = { [weak self] in await self?.reload() }
            moment.hostStore = etel
            moment.onToast = { [weak self] in self?.toast = $0 }
            moment.onClear = { [weak self] in if self?.toast == $0 { self?.toast = nil } }
            moment.onRefresh = { [weak self] in Task { await self?.reload() } }
            store = KajaStore(cache: cache) { try await food.kajaDay($0) }
        }
        guard let store else { return }
        await store.select(date: key)
        await etel.loadDay(food: food, now: date(key))
        await etel.loadWords(food: food)
    }

    func reload() async {
        await store?.refresh()
        if let food, let d = store?.date {
            await etel.loadDay(food: food, now: date(d))
            await etel.loadWords(food: food)
        }
    }

    // MARK: job cards (background meal analyses)

    func watchJobs() async {
        while !Task.isCancelled {
            await refreshJobs()
            try? await Task.sleep(for: MealJobWatcher.anyWaiting(etel.pending) ? .seconds(2) : .seconds(15))
        }
    }

    func refreshJobs() async {
        await etel.refreshPending(box)
        watcher.observe(etel.pending)
    }

    /// Same routes as the Kaja page's job cards; `edit` is answered by the page (it opens the composer).
    func cardAction(_ action: PendingCardAction, _ card: PendingDraft, edit: (PendingDraft) -> Void) {
        guard let box else { return }
        switch action {
        case .edit: edit(card)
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

    func flushOutbox() async { await box?.flush(); await refreshJobs() }
    func finishInBackground() { if let box { watcher.finishInBackground(box: box) } }

    // MARK: goals

    func setGoal(_ key: String, _ value: Double?) async -> Bool {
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

    // MARK: factor history

    /// The days up to the shown day (two weeks first, more as the strip scrolls back, at most 9 weeks), each read
    /// without its own week strip, in parallel; the shown day comes from the store so it is never stale.
    func loadFactorWeek(count: Int = 14) async {
        guard let food, let d = store?.date else { return }
        let end = date(d)
        let n = min(count, 63)
        let days = (0..<n).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: end) }.map(ymd)
        if factorDays.last != d { factorWeek = [:]; factorMeals = [:] }
        if factorDays == days || (factorDays.count >= n && factorDays.last == d) { return }
        factorDays = days
        var out = factorWeek
        var meals = factorMeals
        if let shown = kv { out[d] = shown.factors; meals[d] = shown.meals }
        let missing = days.filter { out[$0] == nil }
        let (t, c) = (todayKey, cal)
        await withTaskGroup(of: (String, KVModel?).self) { g in
            for s in missing {
                g.addTask { (s, (try? await food.kajaDay(s, week: false)).map { KVModel($0, today: t, now: Date(), calendar: c) }) }
            }
            for await (s, m) in g { out[s] = m?.factors ?? []; meals[s] = m?.meals ?? [] }
        }
        factorWeek = out
        factorMeals = meals
    }

    // MARK: meals

    /// The logged meal behind an id, if the day's full objects hold it.
    func meal(_ id: UUID) -> BoopCore.Meal? { etel.day?.meals.first { $0.id == id } }

    static let notYet = "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva."
}
