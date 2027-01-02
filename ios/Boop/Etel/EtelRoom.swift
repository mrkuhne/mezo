import CryptoKit
import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// MARK: - The food client, handed down the view tree

private struct FoodClientKey: EnvironmentKey { static let defaultValue: FoodClient? = nil }

extension EnvironmentValues {
    /// The signed-in user's food client (nil before sign-in, and in tests that have no server).
    var foodClient: FoodClient? {
        get { self[FoodClientKey.self] }
        set { self[FoodClientKey.self] = newValue }
    }
}

// MARK: - What the room reads

/// Tells its owner about a memory warning for as long as it lives.
private final class MemoryWarningObserver {
    private let token: any NSObjectProtocol
    @MainActor init(_ action: @escaping @MainActor @Sendable () -> Void) {
        token = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        }
    }
    deinit { NotificationCenter.default.removeObserver(token) }
}

/// The room's data: the day, the plan, the coach's words, the meals' photos and the supplement groups. Each piece
/// loads and fails on its own, so a missing coach or a slow photo never blanks the room.
@MainActor @Observable
final class EtelStore {
    private(set) var day: FoodDay?
    private(set) var dayProblem: FoodFetchError?
    private(set) var plan: FuelPlan?
    private(set) var planProblem: FoodFetchError?
    private(set) var coach: [UUID: MealCoach] = [:]
    /// Row-size pictures (long edge at most 420 px) by meal id; the big ones are in `large(_:)`.
    private(set) var photos: [UUID: UIImage] = [:]
    /// Captures still in the owner's hands (B4 Task 10) and their photos, by id.
    private(set) var pending: [PendingDraft] = []
    private(set) var pendingPhotos: [UUID: UIImage] = [:]
    /// The owner's recipe library (Receptek), its row-size photos by recipe id, and his sensitivity profile for the badges.
    private(set) var recipes: [Recipe] = []
    private(set) var recipesLoaded = false
    private(set) var recipesProblem: FoodFetchError?
    private(set) var recipeImages: [UUID: UIImage] = [:]
    private(set) var profile: SensitivityProfile?
    /// Page-size pictures, the newest last (`loadLarge`).
    private var largePictures: [LargePicture] = []
    /// The bytes behind each picture on screen, so an unchanged photo is not decoded again.
    @ObservationIgnored private var digests: [FoodPhotoKey: SHA256.Digest] = [:]
    /// Each read and each change of a picture takes a number; an answer older than what is already settled is dropped.
    @ObservationIgnored private var pictureClock = 0
    @ObservationIgnored private var settled: [FoodPhotoKey: Int] = [:]
    /// Which recipes have a photo, from any recipe list read so far. Separate from `recipes` and `recipesLoaded`: Ma and
    /// the weekly menu need only this, and Receptek's own load must still happen.
    @ObservationIgnored private var recipeHasPhoto: [UUID: Bool] = [:]
    @ObservationIgnored private var memoryWarning: MemoryWarningObserver?
    /// The owner's shelf (Kamra), the week (Hét) and each of its days' mean meal score (points, by date).
    private(set) var shelf: [PantryRow] = []
    private(set) var shelfLoaded = false
    private(set) var shelfProblem: FoodFetchError?
    private(set) var week: FuelWeek?
    private(set) var weekLoaded = false
    private(set) var weekProblem: FoodFetchError?
    private(set) var weekScores: [String: Int] = [:]
    /// Which calendar week the Hét tab shows: 0 = this week (Monday → Sunday), −1 = last week, … (never a future week).
    private(set) var weekOffset = 0
    /// Days whose meals could not be read for a score (the tab says so instead of showing a quietly wrong average).
    private(set) var weekScoreFailures: Set<String> = []
    /// The server's judgement of the week's days (B6 S2 — the single source); empty when it could not be read, and the
    /// tab then keeps its own rule (`hetWeek`).
    private(set) var weekAdherence: [EvadAdherenceDay] = []
    /// The judgement's read in flight (kept so a reload cancels the older one, and tests can await it).
    @ObservationIgnored private(set) var weekAdherenceTask: Task<Void, Never>?
    private(set) var groups: [SupplementGroup] = []
    /// The protocol's rows by name, for the list editor (B4 Task 14).
    private(set) var protocolRows: [SupplementRow] = []
    private(set) var groupsLoaded = false
    private(set) var groupsProblem: FoodFetchError?
    /// The groups taken today and the intake entries that took them (kept so a mis-tap can be undone).
    private(set) var takenIds: [String: [UUID]] = [:]
    private(set) var busy: Set<String> = []
    var taken: Set<String> { Set(takenIds.keys) }
    private(set) var loading = false

    /// The per-user file of taken groups, and the queued one-way tick; both default to the signed-in user's (`SupplementTickHub`).
    @ObservationIgnored private let injectedTaken: SupplementTakenStore?
    @ObservationIgnored private let injectedTick: (@MainActor (String, Date) async throws -> Void)?
    private var takenStore: SupplementTakenStore? { injectedTaken ?? SupplementTickHub.taken }
    private var tick: (@MainActor (String, Date) async throws -> Void)? { injectedTick ?? SupplementTickHub.capture }

    @ObservationIgnored private let injectedReminders: (@MainActor () -> ReminderStore?)?
    private var reminderStore: ReminderStore? { injectedReminders?() ?? ReminderHub.store }

    init(taken: SupplementTakenStore? = nil, tick: (@MainActor (String, Date) async throws -> Void)? = nil,
         reminders: (@MainActor () -> ReminderStore?)? = nil) {
        injectedTaken = taken; injectedTick = tick; injectedReminders = reminders
    }

    @ObservationIgnored private var food: FoodClient?
    var currentFood: FoodClient? { food }
    @ObservationIgnored private var now = Date()
    /// Water taps on their way, and how many the server took so far (`take`); what a read said of the water meanwhile.
    @ObservationIgnored private var waterOnTheWay = 0
    @ObservationIgnored private var waterTaken = 0
    @ObservationIgnored private var readWater: Double?
    /// The day `takenIds` belongs to.
    @ObservationIgnored private var takenDay: String?
    @ObservationIgnored private var failedWater: (ml: Int, ref: UUID, at: Date)?

    /// The instant the last load read the day at (the Ma page's curve draws "now" from it).
    var clock: Date { now }

    /// The day's `yyyy-MM-dd`, as the server knows it.
    var ymd: String { food?.ymd(now) ?? day?.date ?? "" }

    private static func attempt<T: Sendable>(_ work: @Sendable () async throws -> T) async -> Result<T, FoodFetchError> {
        do { return .success(try await work()) } catch let e as FoodFetchError { return .failure(e) } catch { return .failure(.server) }
    }

    /// `extras: false` is the light read (Ma's timeline rows): the plan and the supplements only — no day, no coach words, no photos.
    func load(food: FoodClient, now: Date, extras: Bool = true) async {
        self.food = food; self.now = now
        loading = true
        // The taken state belongs to one day: a store left open past midnight starts the new day clean. The light read
        // (Ma's rows) always re-reads it, because the room — another store — may have ticked or unticked a group.
        let today = food.ymd(now)
        if takenDay != today || !extras { syncTaken(day: today) }
        let asked = waterTaken
        async let d: Result<FoodDay, FoodFetchError>? = extras ? Self.attempt { try await food.day(now) } : nil
        async let p = Self.attempt { try await food.plan(now) }
        async let s = Self.attempt { (try await food.protocol(), try await food.stash()) }
        switch await d {
        case .success(let v)?: take(v, askedAt: asked)
        case .failure(let e)?: dayProblem = e
        case nil: break
        }
        switch await p {
        case .success(let v): plan = v; planProblem = nil
        case .failure(let e): planProblem = e
        }
        if case .success = await p { hideWaitingDeletes(freshPlan: true) } else { hideWaitingDeletes(freshPlan: false) }
        switch await s {
        case .success(let (proto, stash)):
            applyProtocol(proto, stash: stash)
            pruneLinkedReminders()
            groupsProblem = nil
        case .failure(let e): groupsProblem = e
        }
        groupsLoaded = true
        loading = false
        guard extras else { return }
        // The words and the photos arrive after the numbers; neither is needed to read the day.
        async let words: Void = loadCoach(food)
        async let pics: Void = loadPhotos(food)
        async let recipePics: Void = loadMealRecipePictures(food: food)
        _ = await (words, pics, recipePics)
    }

    /// The day alone — the home ring's Étel number (`mezo-r36n9.152`): no plan, no coach, no photos.
    func loadDay(food: FoodClient, now: Date) async {
        self.food = food; self.now = now
        let asked = waterTaken
        switch await Self.attempt({ try await food.day(now) }) {
        case .success(let v): take(v, askedAt: asked); hideWaitingDeletes(freshPlan: false)
        case .failure(let e): dayProblem = e
        }
    }

    /// The server's day, except the water when a tap is on its way or arrived since this read was asked for: the read may
    /// not know of it, and the number he just saw go up must not fall back.
    private func take(_ fresh: FoodDay, askedAt asked: Int) {
        var fresh = fresh
        if let shown = day, shown.date == fresh.date, waterOnTheWay > 0 || waterTaken != asked {
            readWater = fresh.consumed.water
            fresh.consumed.water = shown.consumed.water
        } else {
            readWater = nil
        }
        day = fresh; dayProblem = nil
    }

    /// What `loadDay` leaves out for a page that opens the day's meals (Kaja): Boop's written verdicts and the photos.
    func loadWords(food: FoodClient) async {
        async let words: Void = loadCoach(food)
        async let pics: Void = loadPhotos(food)
        async let recipePics: Void = loadMealRecipePictures(food: food)
        _ = await (words, pics, recipePics)
    }

    // MARK: - Deleting a logged meal (mezo-r36n9.184)

    /// A meal taken off the page while its Visszavonás runs, and where it sat (its place in the day, in each window).
    private struct RemovedMeal {
        let meal: BoopCore.Meal
        /// Its place in the day's meals; nil when this take-off found it only in the plan.
        let index: Int?
        let windows: [Int: Int]
        /// The states of the windows the delete emptied, to put back on undo.
        var emptied: [Int: WindowState] = [:]

        /// A re-read's take-off over the first one: each part (day, windows) from whichever took it off.
        func merged(over old: RemovedMeal) -> RemovedMeal {
            RemovedMeal(meal: meal, index: index ?? old.index, windows: windows.isEmpty ? old.windows : windows,
                        emptied: windows.isEmpty ? old.emptied : emptied)
        }
    }
    /// Deletes waiting for their toast to run out; and the ones on their way to the server (still hidden on a reload).
    private var waitingDeletes: [UUID: RemovedMeal] = [:]
    @ObservationIgnored private var sendingDeletes: [UUID: RemovedMeal] = [:]

    func isPendingDelete(_ id: UUID) -> Bool { waitingDeletes[id] != nil }

    /// Takes the meal off the page at once: out of the day, its numbers out of the eaten total, back into what is left,
    /// out of its plan window. Nothing goes to the server yet. False when it is already going (a second route).
    @discardableResult
    func removeLocally(_ meal: BoopCore.Meal) -> Bool {
        guard waitingDeletes[meal.id] == nil, sendingDeletes[meal.id] == nil, let removed = takeOff(meal.id) else { return false }
        waitingDeletes[meal.id] = removed
        return true
    }

    /// Visszavonás: the meal and its numbers come back exactly; the server never hears of it.
    func undoDelete(_ id: UUID) {
        guard let r = waitingDeletes.removeValue(forKey: id) else { return }
        putBack(r)
    }

    /// The toast ran out: the server deletes it. Nil on success (or nothing to do); a refusal puts the meal back and
    /// says so.
    func commitDelete(_ id: UUID) async -> String? {
        guard let r = waitingDeletes.removeValue(forKey: id) else { return nil }
        sendingDeletes[id] = r
        defer { sendingDeletes[id] = nil }
        do {
            guard let food else { throw FoodFetchError.server }
            try await food.deleteMeal(id)
            // Nothing of a deleted meal stays on the phone: its photo goes from memory and from the stored copies.
            dropPicture(.meal(id))
            await food.forgetStoredPhoto(.meal(id))
            return nil
        } catch {
            // A reload during the call re-recorded where the meal sat: put it back there.
            putBack(sendingDeletes[id] ?? r)
            return "Nem sikerült törölni — visszatettem."
        }
    }

    /// Leaving the room or the app: every waiting delete goes now. The first refusal's line, if any.
    @discardableResult
    func commitAllDeletes() async -> String? {
        var line: String?
        for id in Array(waitingDeletes.keys) { if let l = await commitDelete(id), line == nil { line = l } }
        return line
    }

    /// A fresh read brings back a meal whose delete is still waiting or on its way: take it off again.
    /// A read may bring back only the day (the home ring) or only the plan (Ma's rows): whatever part it did not
    /// re-read keeps the first removal's record, so Visszavonás still puts the meal back where it sat, and the plan's
    /// remaining numbers move only when the plan itself was read again.
    private func hideWaitingDeletes(freshPlan: Bool) {
        func again(_ old: RemovedMeal) -> RemovedMeal { takeOff(old.meal.id, as: old.meal, freshPlan: freshPlan)?.merged(over: old) ?? old }
        for (id, r) in waitingDeletes { waitingDeletes[id] = again(r) }
        for (id, r) in sendingDeletes { sendingDeletes[id] = again(r) }
    }

    /// Takes the meal off the day and out of its windows. `as`: the meal already taken off once (a re-read), so the
    /// plan is stripped even when this read did not bring the day back. `freshPlan`: the plan still counts the meal
    /// in its remaining numbers (first removal, or the plan was just read again).
    private func takeOff(_ id: UUID, as known: BoopCore.Meal? = nil, freshPlan: Bool = true) -> RemovedMeal? {
        var d = day
        let i = d?.meals.firstIndex(where: { $0.id == id })
        guard let meal = i.flatMap({ d?.meals[$0] }) ?? known else { return nil }
        if let i, var dd = d {
            dd.meals.remove(at: i)
            dd.consumed.kcal -= meal.macros.kcal; dd.consumed.p -= meal.macros.p
            dd.consumed.c -= meal.macros.c; dd.consumed.f -= meal.macros.f
            d = dd
        }
        var windows: [Int: Int] = [:], emptied: [Int: WindowState] = [:]
        if var p = plan {
            if freshPlan { p.remaining = p.remaining.map { Macros(kcal: $0.kcal + meal.macros.kcal, p: $0.p + meal.macros.p, c: $0.c + meal.macros.c, f: $0.f + meal.macros.f) } }
            for w in p.windows.indices {
                guard let k = p.windows[w].loggedMealIds.firstIndex(of: id) else { continue }
                windows[w] = k; p.windows[w].loggedMealIds.remove(at: k)
                if p.windows[w].loggedMealIds.isEmpty, p.windows[w].state == .done {
                    emptied[w] = .done; p.windows[w].state = etelWindowStateWhenEmptied(p.windows[w], now: now)
                }
            }
            plan = p
        }
        if i != nil { day = d }
        return RemovedMeal(meal: meal, index: i, windows: windows, emptied: emptied)
    }

    private func putBack(_ r: RemovedMeal) {
        guard var d = day, !d.meals.contains(where: { $0.id == r.meal.id }) else { return }
        let m = r.meal
        d.meals.insert(m, at: min(r.index ?? d.meals.count, d.meals.count))
        d.consumed.kcal += m.macros.kcal; d.consumed.p += m.macros.p; d.consumed.c += m.macros.c; d.consumed.f += m.macros.f
        if var p = plan {
            p.remaining = p.remaining.map { Macros(kcal: $0.kcal - m.macros.kcal, p: $0.p - m.macros.p, c: $0.c - m.macros.c, f: $0.f - m.macros.f) }
            for (w, k) in r.windows where p.windows.indices.contains(w) {
                p.windows[w].loggedMealIds.insert(m.id, at: min(k, p.windows[w].loggedMealIds.count))
            }
            for (w, state) in r.emptied where p.windows.indices.contains(w) { p.windows[w].state = state }
            plan = p
        }
        day = d
    }

    /// The taken groups of `day` as the phone last saved them (the room and Ma's rows share this key).
    private func syncTaken(day today: String) {
        if let store = takenStore {
            store.migrateLegacy(day: today)
            takenIds = store.taken(day: today)
        } else if takenDay != today {
            takenIds = [:]      // no per-user file yet (a preview, a test): the day's own memory only
        }
        takenDay = today
    }

    /// A group the freshly read protocol no longer has takes its linked reminder with it (the page says so once). Only
    /// after a successful read, and never on an empty list: offline or a momentary empty protocol must not delete the
    /// vitamin alarm.
    private func pruneLinkedReminders() {
        reminderStore?.removeLinked(keeping: Set(groups.map(\.key)))
    }

    private func applyProtocol(_ proto: FoodProtocol, stash: [StashRow]) {
        let names = Dictionary(stash.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        groups = supplementGroups(proto.items, names: names)
        protocolRows = supplementRows(proto.items, names: names)
    }

    private func loadCoach(_ food: FoodClient) async {
        if case .success(let verdicts) = await Self.attempt({ try await food.coach(now) }) { coach = verdicts }
    }

    /// Photos for the meals that say they have one — never a GET per meal to find out.
    private func loadPhotos(_ food: FoodClient) async {
        let meals = day?.meals ?? []
        // A photo removed here or on another device: the stored copy goes as well.
        for m in meals where !m.hasPhoto {
            dropPicture(.meal(m.id))
            await food.forgetStoredPhoto(.meal(m.id))
        }
        await loadPictures(meals.filter(\.hasPhoto).map { .meal($0.id) }, food: food)
    }

    // MARK: - Pictures (mezo-r36n9.229)

    private struct LargePicture { let key: FoodPhotoKey; let image: UIImage; let digest: SHA256.Digest }
    private struct Decoded: Sendable { let digest: SHA256.Digest; let row: UIImage?; let large: UIImage?; let readable: Bool }

    private nonisolated static let rowPixels = 420, largePixels = 1400
    private static let largeLimit = 6
    /// A full-size photo takes tens of megabytes while it is decoded, so only this many load at once.
    private static let picturesAtOnce = 4

    /// The picture a logged meal wears: its own photo, or its recipe's when the whole meal is one recipe (display only);
    /// nil = its drawing. A meal that has its own photo never borrows one, not even while its own is loading or failed.
    func picture(of meal: BoopCore.Meal) -> UIImage? {
        meal.hasPhoto ? photos[meal.id] : Self.onlyRecipe(of: meal).flatMap { recipeImages[$0] }
    }

    /// Which page-size picture a meal's page head asks for: its own photo, or its one recipe's; nil = the painted sky.
    func largeKey(of meal: BoopCore.Meal) -> FoodPhotoKey? {
        meal.hasPhoto ? .meal(meal.id) : Self.onlyRecipe(of: meal).map { .recipe($0) }
    }

    func picture(of meal: EvadMenuMeal) -> UIImage? {
        meal.recipeId.flatMap(UUID.init(uuidString:)).flatMap { recipeImages[$0] }
    }

    /// The one recipe every line of the meal is (a "1 adag" line) or is part of (its ingredients); nil for anything else.
    private static func onlyRecipe(of meal: BoopCore.Meal) -> UUID? {
        guard let id = meal.items.first?.recipeId, meal.items.allSatisfy({ $0.recipeId == id }) else { return nil }
        return id
    }

    /// The page-size picture once `loadLarge` brought it; show the row picture until then.
    func large(_ key: FoodPhotoKey) -> UIImage? { largePictures.first { $0.key == key }?.image }

    /// The page-size picture (long edge at most 1400 px): the stored one at once, then whatever the server has. The six
    /// newest stay, until a memory warning.
    func loadLarge(_ key: FoodPhotoKey, food: FoodClient) async {
        if let i = largePictures.firstIndex(where: { $0.key == key }) { largePictures.append(largePictures.remove(at: i)) }
        await showStored(key, large: true, food: food)
        _ = await refreshPicture(key, large: true, food: food)
    }

    /// The recipe photos Ma's meals wear: only for a meal without its own photo that is exactly one recipe.
    func loadMealRecipePictures(food: FoodClient) async {
        await loadRecipePictures(Set((day?.meals ?? []).filter { !$0.hasPhoto }.compactMap(Self.onlyRecipe)), food: food)
    }

    /// The recipe photos of the weekly menu's meals.
    func loadMenuPictures(_ ids: Set<UUID>, food: FoodClient) async { await loadRecipePictures(ids, food: food) }

    /// Asks for the recipe list only when it is not yet known whether one of these recipes has a photo; a list that
    /// fails is not remembered, so the next load asks again.
    private func loadRecipePictures(_ ids: Set<UUID>, food: FoodClient) async {
        guard !ids.isEmpty else { return }
        await each(ids.filter { recipeHasPhoto[$0] != false && recipeImages[$0] == nil }.map { .recipe($0) }) { key in
            await self.showStored(key, large: false, food: food)
            return true
        }
        if ids.contains(where: { recipeHasPhoto[$0] == nil }) {
            let asked = nextPictureTime()
            if case .success(let list) = await Self.attempt({ try await food.recipes() }) {
                await recipesRead(list, asked: asked, food: food)
                for id in ids where recipeHasPhoto[id] == nil { await noRecipePhoto(id, food: food) }   // a deleted recipe
            }
        }
        await each(ids.filter { recipeHasPhoto[$0] == true }.map { .recipe($0) }) { await self.refreshPicture($0, large: false, food: food) }
    }

    /// A fresh recipe list: what it says about the photos, except where something newer is already known.
    private func recipesRead(_ list: [Recipe], asked: Int, food: FoodClient) async {
        func isNewer(_ id: UUID) -> Bool { settled[.recipe(id), default: 0] > asked }
        for r in list {
            if isNewer(r.id) {
                if recipeHasPhoto[r.id] == nil { recipeHasPhoto[r.id] = r.hasImage || recipeImages[r.id] != nil }
            } else if r.hasImage {
                recipeHasPhoto[r.id] = true
            } else {
                await noRecipePhoto(r.id, food: food)
            }
        }
        let listed = Set(list.map(\.id))
        for id in Array(recipeImages.keys) where !listed.contains(id) && !isNewer(id) { await noRecipePhoto(id, food: food) }
    }

    /// The stored copy goes too, or it would show again for a moment on the next launch.
    private func noRecipePhoto(_ id: UUID, food: FoodClient) async {
        let hadOne = recipeImages[id] != nil
        recipeHasPhoto[id] = false
        dropPicture(.recipe(id))
        if hadOne { await food.forgetStoredPhoto(.recipe(id)) }
    }

    /// Every picture the phone has at once, then each one checked with the server.
    private func loadPictures(_ keys: [FoodPhotoKey], food: FoodClient) async {
        await each(keys.filter { rowPicture($0) == nil }) { key in
            await self.showStored(key, large: false, food: food)
            return true
        }
        await each(keys) { await self.refreshPicture($0, large: false, food: food) }
    }

    /// Runs `work` for every key, a few at a time. A `false` (no net) stops its turn instead of waiting for every picture.
    private func each(_ keys: [FoodPhotoKey], _ work: @escaping @MainActor (FoodPhotoKey) async -> Bool) async {
        await withTaskGroup(of: Bool.self) { group in
            var rest = keys.makeIterator()
            for _ in 0..<Self.picturesAtOnce { if let key = rest.next() { group.addTask { await work(key) } } }
            while let goOn = await group.next() {
                if goOn, let key = rest.next() { group.addTask { await work(key) } }
            }
        }
    }

    private func nextPictureTime() -> Int { pictureClock += 1; return pictureClock }

    private func rowPicture(_ key: FoodPhotoKey) -> UIImage? {
        switch key {
        case .meal(let id): photos[id]
        case .recipe(let id): recipeImages[id]
        }
    }

    private func setRowPicture(_ key: FoodPhotoKey, _ image: UIImage?) {
        switch key {
        case .meal(let id): photos[id] = image
        case .recipe(let id): recipeImages[id] = image
        }
    }

    private func dropPicture(_ key: FoodPhotoKey) {
        if rowPicture(key) != nil { setRowPicture(key, nil) }
        if large(key) != nil { largePictures.removeAll { $0.key == key } }
        digests[key] = nil
    }

    /// The phone's own copy, unless something else is already shown.
    private func showStored(_ key: FoodPhotoKey, large: Bool, food: FoodClient) async {
        let asked = nextPictureTime()
        guard let data = await food.storedPhoto(key) else { return }
        await show(data, key, large: large, asked: asked, stored: true)
    }

    /// The server's picture. A failure keeps what is shown and is not remembered, so the next load tries again.
    /// false = no net.
    private func refreshPicture(_ key: FoodPhotoKey, large: Bool, food: FoodClient) async -> Bool {
        let asked = nextPictureTime()
        let data: Data?
        do {
            switch key {
            case .meal(let id): data = try await food.photo(mealId: id)
            case .recipe(let id): data = try await food.recipeImage(id)
            }
        } catch { return (error as? FoodFetchError) != .offline }
        guard let data else {
            if settled[key, default: 0] < asked { settled[key] = asked; dropPicture(key) }
            return true
        }
        await show(data, key, large: large, asked: asked, stored: false)
        return true
    }

    /// Decodes the sizes that are missing or changed (off the main actor) and shows them, unless something newer settled
    /// meanwhile. A large picture already loaded follows its photo. Bytes that cannot be read show nothing.
    private func show(_ data: Data, _ key: FoodPhotoKey, large: Bool, asked: Int, stored: Bool) async {
        let rowDigest = rowPicture(key) == nil ? nil : digests[key]
        let oldLarge = largePictures.first { $0.key == key }
        let wantsLarge = large || oldLarge != nil, largeDigest = oldLarge?.digest
        let decoded = await Task.detached(priority: .userInitiated) { () -> Decoded in
            func image(_ pixels: Int) -> UIImage? { foodThumbnail(data, maxPixel: pixels).map { UIImage(cgImage: $0) } }
            let digest = SHA256.hash(data: data)
            let row = digest == rowDigest ? nil : image(Self.rowPixels)
            return Decoded(digest: digest, row: row, large: wantsLarge && digest != largeDigest ? image(Self.largePixels) : nil,
                           readable: row != nil || digest == rowDigest)
        }.value
        guard settled[key, default: 0] < asked else { return }
        // What is shown changed during the decode (another read, a memory warning): decide again what is missing.
        guard (rowPicture(key) == nil ? nil : digests[key]) == rowDigest,
              largePictures.first(where: { $0.key == key })?.digest == largeDigest
        else { return await show(data, key, large: large, asked: asked, stored: stored) }
        if stored {
            if let shown = digests[key], shown != decoded.digest { return }
        } else {
            settled[key] = asked
        }
        guard decoded.readable else { return dropPicture(key) }
        if let row = decoded.row { setRowPicture(key, row) }
        digests[key] = decoded.digest
        if let image = decoded.large { keepLarge(LargePicture(key: key, image: image, digest: decoded.digest)) }
    }

    private func keepLarge(_ picture: LargePicture) {
        if memoryWarning == nil { memoryWarning = MemoryWarningObserver { [weak self] in self?.largePictures = [] } }
        if let i = largePictures.firstIndex(where: { $0.key == picture.key }) { largePictures[i] = picture; return }
        largePictures.append(picture)
        if largePictures.count > Self.largeLimit { largePictures.removeFirst() }
    }

    /// A photo the owner just saved: shown from his own bytes, and any answer asked for earlier is dropped.
    private func showUploaded(_ jpeg: Data, _ key: FoodPhotoKey) async {
        let asked = nextPictureTime()
        settled[key] = asked - 1
        await show(jpeg, key, large: false, asked: asked, stored: false)
    }

    // MARK: - Kamra (B4 Task 13)

    /// The shelf and the owner's sensitivity profile (for the row badges). A failed reload keeps what is on screen.
    func loadShelf(food: FoodClient) async {
        self.food = food
        switch await Self.attempt({ try await food.pantry() }) {
        case .success(let rows): shelf = rows.filter { $0.kind == "food" }; shelfProblem = nil
        case .failure(let e): shelfProblem = e
        }
        shelfLoaded = true
        if case .success(let p) = await Self.attempt({ try await food.sensitivity() }) { profile = p }
    }

    /// A food's own score, 0…100. The server sends it on the row; nil = too few facts to score.
    func shelfPoints(_ row: PantryRow) -> Int? { etelPoints(row.score) }

    /// The dimensions a food is judged on by itself; nil when the server has none for it (or cannot be reached).
    func shelfBreakdown(_ row: PantryRow) async -> MealBreakdown? {
        guard let food else { return nil }
        return try? await food.pantryBreakdown(row)
    }

    /// A food whose facts were just replaced („Pontosítom"): the shelf shows the new numbers at once.
    func shelfReplaced(_ row: PantryRow) {
        if let i = shelf.firstIndex(where: { $0.id != nil && $0.id == row.id }) { shelf[i] = row } else { shelfAdded(row) }
    }

    /// A food the owner just put on the shelf: at the top of the list at once (the server returned the stored row).
    func shelfAdded(_ row: PantryRow) {
        shelf.removeAll { $0.id != nil && $0.id == row.id }
        shelf.insert(row, at: 0)
        shelfLoaded = true; shelfProblem = nil
    }

    // MARK: - Hét (B4 Task 13)

    /// The last seven days ending today: one rollup read (and, beside it, the server's judgement of the same days),
    /// then each logged day's meals for its own mean score.
    func loadWeek(food: FoodClient, evad: EvadClient?, now: Date) async {
        self.food = food
        let start = etelWeekMonday(of: now, offset: weekOffset)
        let sunday = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        let judgedTo = min(sunday, now)
        // The server's judgement runs on its own: the week is on screen the moment it is read (the local rule
        // meanwhile), and a slow or hung judgement never holds the tab, its scores or the opened day.
        weekAdherenceTask?.cancel()
        weekAdherenceTask = evad.map { evad in
            let (from, to) = (food.ymd(start), food.ymd(judgedTo))
            return Task { [weak self] in
                let days: [EvadAdherenceDay]
                do throws(PlanFetchError) { days = try await evad.adherence(from: from, to: to).days }
                catch { days = [] }   // offline or refused: the tab keeps its own rule rather than going blank
                guard !Task.isCancelled else { return }
                self?.weekAdherence = days
            }
        }
        if evad == nil { weekAdherence = [] }
        switch await Self.attempt({ try await food.week(from: start) }) {
        case .success(let w):
            // Another week's scores never colour this one while its own are read.
            if week?.start != w.start { weekScores = [:]; weekScoreFailures = [] }
            week = w; weekProblem = nil
        case .failure(let e): weekProblem = e
        }
        weekLoaded = true
        guard let week else { return }
        let wanted = week.days.filter { $0.consumed.kcal > 0 && $0.fuelMode == nil }.map(\.date)
        let results = await withTaskGroup(of: (String, Result<Int?, Error>).self) { group in
            for date in wanted {
                group.addTask {
                    let p = date.split(separator: "-").compactMap { Int($0) }
                    guard p.count == 3, let at = Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) else {
                        return (date, .failure(FoodFetchError.server))
                    }
                    do {
                        let scores = try await food.day(at).meals.compactMap(\.score)
                        return (date, .success(scores.isEmpty ? nil : Int((scores.reduce(0, +) / Double(scores.count) * 100).rounded())))
                    } catch { return (date, .failure(error)) }
                }
            }
            var out: [(String, Result<Int?, Error>)] = []
            for await r in group { out.append(r) }
            return out
        }
        var scored: [String: Int] = [:], failed: Set<String> = []
        for (date, result) in results {
            switch result {
            case .success(let points): if let points { scored[date] = points }
            case .failure: failed.insert(date)
            }
        }
        weekScores = scored
        weekScoreFailures = failed
    }

    /// The week stepper: one calendar week back (−1) or forward (+1), never past this week.
    func stepWeek(_ delta: Int, food: FoodClient, evad: EvadClient?, now: Date) async {
        let next = min(0, max(-52, weekOffset + delta))
        guard next != weekOffset else { return }
        weekOffset = next
        await loadWeek(food: food, evad: evad, now: now)
    }

    // MARK: - Recipes (B4 Task 12)

    /// The library and its photos. A failed reload keeps what the room already had on screen.
    func loadRecipes(food: FoodClient) async {
        self.food = food
        let asked = nextPictureTime()
        switch await Self.attempt({ try await food.recipes() }) {
        case .success(let list): recipes = list; recipesProblem = nil; await recipesRead(list, asked: asked, food: food)
        case .failure(let e): recipesProblem = e
        }
        recipesLoaded = true
        if case .success(let p) = await Self.attempt({ try await food.sensitivity() }) { profile = p }
        await loadPictures(recipes.filter(\.hasImage).map { .recipe($0.id) }, food: food)
    }

    /// A recipe the owner just saved: at the top of the library at once (the server returned the stored row).
    func recipeSaved(_ recipe: Recipe) {
        recipes.removeAll { $0.id == recipe.id }
        recipes.insert(recipe, at: 0)
        recipeHasPhoto[recipe.id] = recipe.hasImage
        recipesLoaded = true; recipesProblem = nil
    }

    /// The owner's own photo on a recipe (JPEG, long edge 1600). Returns the toast to show.
    func setRecipeImage(_ data: Data, recipeId: UUID) async -> String {
        guard let food else { return "Most nem tudom feltölteni a fotót" }
        guard let jpeg = await Task.detached(priority: .userInitiated, operation: { MealPhoto.jpeg(from: data) }).value else { return "Ezt a képet nem tudom megnyitni" }
        do {
            try await food.setRecipeImage(jpeg, recipeId: recipeId)
            recipeHasPhoto[recipeId] = true
            await showUploaded(jpeg, .recipe(recipeId))
            if let i = recipes.firstIndex(where: { $0.id == recipeId }) { recipes[i].hasImage = true }
            return "A recept fotója elmentve"
        } catch FoodFetchError.offline {
            return "Nincs net — a fotót most nem tudom feltölteni"
        } catch {
            return "A fotót most nem tudom feltölteni"
        }
    }

    func removeRecipeImage(_ id: UUID) async -> String {
        guard let food else { return "Most nem tudom törölni a fotót" }
        do {
            try await food.deleteRecipeImage(id)
            recipeHasPhoto[id] = false
            settled[.recipe(id)] = nextPictureTime()
            dropPicture(.recipe(id))
            if let i = recipes.firstIndex(where: { $0.id == id }) { recipes[i].hasImage = false }
            return "A fotó törölve"
        } catch {
            return "A fotót most nem tudom törölni"
        }
    }

    /// Logs one serving of a recipe as a meal (one tap): its ingredients gram by gram, each marked as part of the recipe
    /// (`mezo-r36n9.181`), or the single "1 adag" line when the shelf cannot be read or an ingredient is not a gram line.
    /// `clientRef` is kept by the caller until the save worked, so a retry after a lost answer is the same meal.
    func logRecipe(_ recipe: Recipe, clientRef: UUID) async -> MealSaveOutcome {
        guard let food else { return .failed("Most nem tudom rögzíteni") }
        let moment = BoopClock.now()
        let shelf = (try? await food.pantry()) ?? []
        let items = DraftItem.ingredientLines(of: recipe, shelf: shelf) ?? [DraftItem(recipe: recipe)]
        let draft = MealDraft(date: food.ymd(moment), slot: recipe.category, title: recipe.name, items: items)
        do {
            let meal = try await food.save(draft, clientRef: clientRef, capturedAt: moment)
            return .saved(.of(meal, toast: "\(recipe.name) rögzítve · \(huInt(Int(meal.macros.kcal.rounded()))) kcal", quiet: []))
        } catch FoodFetchError.offline {
            return .failed("Nincs net — próbáld újra, ha van")
        } catch {
            return .failed("Nem sikerült rögzíteni — próbáld újra")
        }
    }

    /// Adds water: shown at once, undone when the server does not take it. Returns the toast to show.
    ///
    /// A tap that failed keeps its key: tapping the same amount again is the same logical tap, so a server that did
    /// record the lost one answers the retry with that row instead of counting the water twice.
    func addWater(_ ml: Int) async -> String {
        guard let food, var d = day else { return "Most nem tudom elküldeni" }
        let tap = failedWater.flatMap { $0.ml == ml ? $0 : nil } ?? (ml: ml, ref: UUID(), at: Date())
        d.consumed.water += Double(ml)
        day = d
        waterOnTheWay += 1
        do {
            try await food.water(ml: ml, date: now, clientRef: tap.ref, capturedAt: tap.at)
            waterOnTheWay -= 1; waterTaken += 1; readWater = nil
            failedWater = nil
            return "Víz +\(ml) ml"
        } catch {
            waterOnTheWay -= 1
            failedWater = tap
            if var back = day, back.date == d.date {
                // A read that landed meanwhile has the server's own count: with no other tap on its way that one is right.
                back.consumed.water = waterOnTheWay == 0 ? readWater ?? back.consumed.water - Double(ml) : back.consumed.water - Double(ml)
                day = back
            }
            return "Nem sikerült elküldeni — próbáld újra"
        }
    }

    // MARK: - Captures waiting for the owner

    func refreshPending(_ box: FoodOutbox?) async {
        guard let box else { pending = []; return }
        let cards = await box.pendingDrafts()
        pending = cards
        var photos: [UUID: UIImage] = [:]
        for c in cards { if let ref = c.photoRef, let data = box.photoData(ref), let image = UIImage(data: data) { photos[c.id] = image } }
        pendingPhotos = photos
    }

    /// The owner's tap on a confirmation card: the only thing that saves a captured meal. The capture instant and the
    /// card's id travel with it, so a retry after a lost answer is the same meal.
    func saveCard(_ card: PendingDraft, box: FoodOutbox) async -> MealSaveOutcome {
        guard let food, case .ready(var draft) = card.state else { return .failed("Most nem tudom elmenteni") }
        draft.photo = card.photoRef.flatMap { box.photoData($0) }
        do {
            let meal = try await food.save(draft, clientRef: card.id, capturedAt: card.capturedAt)
            // The photo goes up with the save on a good day; when it did not, it stays on the phone as a card.
            await box.finishSave(card.id, meal: meal)
            await refreshPending(box)
            await load(food: food, now: now)
            let stranded = draft.photo != nil && !meal.hasPhoto
            let photoLine = "a fotó még a telefonon vár"
            return .saved(.of(meal, toast: "\(draftTitle(draft)) rögzítve · \(huInt(Int(meal.macros.kcal.rounded()))) kcal" + (stranded ? " · \(photoLine)" : ""),
                              quiet: stranded ? [photoLine] : []))
        } catch FoodFetchError.offline {
            return .failed("Nincs net — a kártya megvár")
        } catch {
            return .failed("Nem sikerült elmenteni — próbáld újra")
        }
    }

    // MARK: - The supplement list on the phone (B4 Task 14, owner decision 18)

    /// Reads the protocol and the stash again after an edit. Returns false when the read failed (the list keeps what it had).
    private func reloadSupplements(_ food: FoodClient) async -> Bool {
        switch await Self.attempt({ (try await food.protocol(), try await food.stash()) }) {
        case .success(let (proto, stash)):
            applyProtocol(proto, stash: stash); pruneLinkedReminders(); groupsProblem = nil; groupsLoaded = true; return true
        case .failure: return false
        }
    }

    private func supplementProblem(_ e: Error, _ fallback: String) -> String {
        switch e as? FoodFetchError {
        case .offline: "Nincs net — ehhez kell"
        case .unauthorized: "Újra be kell jelentkezned"
        default: fallback
        }
    }

    /// Takes one item off the list. The next one-tap tick reads the protocol fresh, so it ticks only what is left.
    func removeSupplement(_ id: UUID) async -> String {
        guard let food else { return "Most nem tudom kivenni" }
        do { try await food.removeProtocolItem(id) } catch { return supplementProblem(error, "Nem sikerült kivenni — próbáld újra") }
        _ = await reloadSupplements(food)
        return "Kivettem a listádról"
    }

    func setSupplementDose(_ id: UUID, dose: String) async -> String {
        guard let food else { return "Most nem tudom átírni" }
        let value = dose.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "Írd be az adagot" }
        do { try await food.setProtocolDose(id, dose: value) } catch { return supplementProblem(error, "Nem sikerült átírni — próbáld újra") }
        _ = await reloadSupplements(food)
        return "Az adag: \(value)"
    }

    /// A new supplement: made on the shelf, then put on the protocol in `slotKey`. A name already on the list is not added twice.
    func addSupplement(name: String, dose: String, slotKey: String) async -> String {
        guard let food else { return "Most nem tudom felvenni" }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "Írd be a kiegészítő nevét" }
        if let same = protocolRows.first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
            return "\(same.name) már a listádon van"
        }
        let value = dose.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let pantryId = try await food.createSupplement(name: clean, dose: value.isEmpty ? nil : value)
            try await food.addProtocolItem(pantryItemId: pantryId, slotKey: slotKey, dose: value.isEmpty ? nil : value)
        } catch { return supplementProblem(error, "Nem sikerült felvenni — próbáld újra") }
        _ = await reloadSupplements(food)
        return "\(clean) a listádon"
    }

    // MARK: - Kímélő mode (B4 Task 14)

    /// The open recovery period, nil when there is none; throws when it could not be read.
    func kimelo() async throws -> KimeloPeriod? {
        guard let food else { throw FoodFetchError.unauthorized }
        return try await food.recovery()
    }

    /// Opens kímélő mode for today. An open period of any kind is left alone: a tap never turns an injury into an illness.
    func startKimelo(_ category: SkipReason) async -> EtelOutcome {
        guard let food else { return EtelOutcome(ok: false, text: "Most nem tudom bekapcsolni") }
        do {
            if try await food.recovery() != nil { return EtelOutcome(ok: false, text: "A kímélő mód már be van kapcsolva") }
            try await food.startKimelo(category)
        } catch FoodFetchError.offline { return EtelOutcome(ok: false, text: "Nincs net — ehhez kell")
        } catch { return EtelOutcome(ok: false, text: "Nem sikerült bekapcsolni — próbáld újra") }
        await load(food: food, now: now)
        return EtelOutcome(ok: true, text: "Kímélő mód bekapcsolva — ma nincs kalóriakeret")
    }

    /// Takes kímélő mode back out, in one tap.
    func endKimelo() async -> EtelOutcome {
        guard let food else { return EtelOutcome(ok: false, text: "Most nem tudom kikapcsolni") }
        do {
            guard let period = try await food.recovery() else {
                await load(food: food, now: now)
                return EtelOutcome(ok: true, text: "A kímélő mód már ki van kapcsolva")
            }
            try await food.endKimelo(period, today: now)
        } catch FoodFetchError.offline { return EtelOutcome(ok: false, text: "Nincs net — ehhez kell")
        } catch { return EtelOutcome(ok: false, text: "Nem sikerült kikapcsolni — próbáld újra") }
        await load(food: food, now: now)
        return EtelOutcome(ok: true, text: "A kímélő mód kikapcsolva — újra számolom a keretet.")
    }

    /// Takes a skipped window back and reloads the day (the budget returns). Returns the toast.
    func unskip(_ window: PlanWindow) async -> String {
        guard let food, let plan else { return "Most nem tudom visszavonni" }
        let outcome = await undoSkipWindow(window, in: plan, food: food)
        if outcome.ok { await load(food: food, now: now) }
        return outcome.text
    }

    /// The owner's rules, as just saved: the badges everywhere read them from here.
    func profileSaved(_ p: SensitivityProfile) { profile = p }

    func isTaken(_ group: SupplementGroup) -> Bool { taken.contains(group.key) }
    func isBusy(_ group: SupplementGroup) -> Bool { busy.contains(group.key) }

    /// One tap takes the whole group (queued: it counts as taken at once and goes out through the outbox); a second tap on
    /// "Bevéve" undoes it (the server soft-deletes the entries) — once the server's ids are known.
    func toggle(_ group: SupplementGroup) async -> String {
        guard let food, !busy.contains(group.key) else { return "" }
        let key = group.key, dayKey = ymd
        busy.insert(key); defer { busy.remove(key) }
        // The sender may have delivered since the last read: its ids are what an undo needs.
        if takenIds[key]?.isEmpty == true, let ids = takenStore?.taken(day: dayKey)[key], !ids.isEmpty { takenIds[key] = ids }
        if let ids = takenIds[key] {
            if ids.isEmpty { return "Még küldöm — utána visszavonhatod" }
            takenIds[key] = nil
            var left = ids
            do {
                for id in ids { try await food.deleteIntake(id); left.removeFirst() }
                takenStore?.undo(day: dayKey, daypart: key)
                SupplementTickHub.untickLinkedReminder(daypart: key, day: dayKey, store: reminderStore)
                return "Visszavontam"
            } catch {
                takenIds[key] = left
                takenStore?.markTaken(day: dayKey, daypart: key, ids: left)
                return "Nem sikerült visszavonni — próbáld újra"
            }
        }
        takenIds[key] = []
        do {
            if let tick {
                try await tick(key, Date())
            } else {
                // No queue wired (a preview): the direct write, as before.
                let ids = try await food.tickGroupIntakes(daypart: key, clientRef: supplementRef(day: dayKey, daypart: key), capturedAt: Date())
                takenIds[key] = ids
                takenStore?.markTaken(day: dayKey, daypart: key, ids: ids)
            }
            return "\(group.label): mind a \(group.count) bevéve"
        } catch {
            takenIds[key] = nil
            return "Nem sikerült elküldeni — próbáld újra"
        }
    }
}

/// The signed-in user's supplement ticks, reachable from every `EtelStore` (the room, Ma, the quick sheet) without
/// threading the environment through each view: set when the user's `RitmusEnvironment` is built, cleared when it retires.
@MainActor
enum SupplementTickHub {
    private(set) static var taken: SupplementTakenStore?
    private(set) static var capture: (@MainActor (String, Date) async throws -> Void)?
    private static weak var owner: RitmusEnvironment?

    static func bind(_ env: RitmusEnvironment) {
        owner = env
        taken = env.supplementTaken
        capture = captureClosure(for: env)
    }

    /// The queued tick through `env`, held weakly. An env that is gone must not look like a success (a false "bevéve"
    /// toast): the capture throws.
    static func captureClosure(for env: RitmusEnvironment) -> @MainActor (String, Date) async throws -> Void {
        { [weak env] daypart, date in
            guard let env else { throw SupplementTickError.environmentGone }
            try await env.captureSupplementTick(daypart: daypart, at: date)
        }
    }

    static func unbind(_ env: RitmusEnvironment) {
        guard owner === env else { return }
        owner = nil; taken = nil; capture = nil
    }

    /// The one queued write of a taken group (the live capture and the headless alarm button build the same item).
    nonisolated static func item(day: String, daypart: String, capturedAt: Date) -> OutboxItem {
        OutboxItem(kind: .supplementTick, date: day, capturedAt: capturedAt,
                   payload: RitmusPayload.encode(SupplementTickPayload(day: day, daypart: daypart)))
    }

    /// The group is un-taken for `day` (the room's undo): that day's linked reminder may ring again.
    static func untickLinkedReminder(daypart: String, day: String, store: ReminderStore?) {
        guard let store, let reminder = store.reminder(linkedTo: daypart) else { return }
        store.untick("\(reminder.id.uuidString)|\(day)")
    }

    /// The reminder linked to `daypart` is done for `day`: that day's alarm will not ring (the scheduler refreshes on the
    /// store's change).
    static func tickLinkedReminder(daypart: String, day: String, store: ReminderStore?) {
        guard let store, let reminder = store.reminder(linkedTo: daypart) else { return }
        store.tick("\(reminder.id.uuidString)|\(day)")
    }
}

enum SupplementTickError: Error { case environmentGone }

/// What an action of the room says back: whether it went through, and the sentence for the owner.
struct EtelOutcome: Equatable {
    let ok: Bool
    let text: String
}

/// What the Ma tab's settings and skip sheets show (page level, one at a time).
enum EtelSheet: Identifiable {
    case sensitivity, diet, rhythm, kimelo, supplements
    case skip(PlanWindow)
    var id: String {
        switch self {
        case .sensitivity: "sensitivity"
        case .diet: "diet"
        case .rhythm: "rhythm"
        case .kimelo: "kimelo"
        case .supplements: "supplements"
        case .skip(let w): "skip-\(w.slot)-\(w.from)"
        }
    }
}

/// What the Receptek tab's sheet shows (a recipe itself is a page: `RecipePageRef`).
enum RecipeSheet: Identifiable {
    case importer(RecipeImportModel.Mode)
    case workshop
    /// „Ezt főztem" (mezo-r36n9.63).
    case cooked(CookedStart)
    var id: String {
        switch self {
        case .importer(let m): "import-\(m)"
        case .workshop: "workshop"
        case .cooked: "cooked"
        }
    }
}

/// The recipe whose page is open.
struct RecipePageRef: Identifiable, Hashable { let id: UUID }

/// What the Kamra tab's sheet shows: a food, one of the four add routes, or „Pontosítom" on a food through one reader.
enum KamraSheet: Identifiable {
    case item(PantryRow)
    case add(PantryAddRoute)
    case refine(PantryRow, PantryAddRoute)
    var id: String {
        switch self {
        case .item(let r): "item-\(r.rowKey)"
        case .add(let route): "add-\(route.rawValue)"
        case .refine(let r, let route): "refine-\(r.rowKey)-\(route.rawValue)"
        }
    }
}

/// Holds the import model for the life of the sheet (the sheet's content closure re-runs; the model must not).
struct RecipeImportHost: View {
    @State private var model: RecipeImportModel
    let onSaved: (Recipe) -> Void
    let profile: SensitivityProfile?
    init(mode: RecipeImportModel.Mode, food: FoodClient?, profile: SensitivityProfile?, onSaved: @escaping (Recipe) -> Void) {
        _model = State(initialValue: RecipeImportModel(mode: mode, food: food))
        self.onSaved = onSaved
        self.profile = profile
    }
    var body: some View { RecipeImportSheet(model: model, profile: profile, onSaved: onSaved) }
}

// MARK: - The room

/// The Étel room (B4): the food world's drill-down with its own four tabs — Ma · Receptek · Kamra · Hét. The head is
/// the Fuel world's mood photo under the hue's sky, with the day's verdict; the last tab is kept across launches.
struct EtelRoom: View {
    @Environment(\.dismiss) private var dismiss
    /// Set when the home screen's ring opened this room with no navigation stack around it.
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.foodClient) private var food
    @Environment(\.openDestination) private var openDestination
    /// The season store's client: the Hét tab reads the server's day judgement through it (B6 S2).
    @Environment(EvadStore.self) private var evad: EvadStore?
    @SceneStorage("etel.tab") private var selected: String = EtelTab.ma.rawValue
    @State private var store = EtelStore()
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    /// The meal composer, presented at page level (boop-ios.md §9).
    @State private var composer: MealStart?
    /// The meal sheet after a save from this room (mezo-r36n9.240, spec §5.4).
    @State private var moment = MealMomentModel()
    @State private var toast: String?
    /// How many changes of the day had been told when the page last read: what it already holds is not read again.
    @State private var readAt = -1
    @Environment(\.scenePhase) private var scenePhase
    /// The dimension whose sheet is open (page level, boop-ios.md §9).
    @State private var dimension: DimensionSelection?
    /// The recipe whose own page is open over the room (`mezo-r36n9.226`, page level).
    @State private var recipePage: RecipePageRef?
    /// The Receptek tab's sheet: an import, the workshop or „Ezt főztem” (one at a time, page level).
    @State private var recipeSheet: RecipeSheet?
    /// The Kamra tab's sheet (a food, or an add route) and the Hét tab's opened day (page level, one at a time each).
    @State private var kamraSheet: KamraSheet?
    @State private var hetDay: HetDay?
    /// The Ma tab's settings, skip and supplement-list sheets (page level, one at a time).
    @State private var etelSheet: EtelSheet?
    /// The weekly menu and list pages over Hét (`mezo-r36n9.196`, page level).
    @State private var hetSub: EtelHetSub?
    /// Receptek's „Menübe jöhet" filter; the menu page's „N recept a menüben" turns it on.
    @State private var menuOnly = false
    /// A wall card's entry (`Étel › Hét › menu`): taken once.
    @Environment(\.roomEntry) private var roomEntry
    @State private var tookEntry = false

    enum EtelHetSub: String, Identifiable { case menu, list; var id: String { rawValue } }

    init(tab: EtelTab = .ma) {
        #if DEBUG
        let preview = UserDefaults.standard.string(forKey: "etelTab").flatMap(EtelTab.init(rawValue:))
        _selected = SceneStorage(wrappedValue: (preview ?? tab).rawValue, "etel.tab")
        _menuOnly = State(initialValue: UserDefaults.standard.bool(forKey: "etelMenuOnly"))
        #else
        _selected = SceneStorage(wrappedValue: tab.rawValue, "etel.tab")
        #endif
    }

    /// Hét: the weekly menu and list cards (with a season) above the week (`mezo-r36n9.196`).
    @ViewBuilder private var hetTab: some View {
        if let menu = evad?.menu, evad?.overview != nil {
            EtelMenuCard(menu: menu, open: { hetSub = .menu })
            EtelListCard(menu: menu, open: { hetSub = .list })
        }
        EtelHet(store: store, onOpen: { hetDay = $0 }, onRetry: { Task { await reload() } },
                onStep: { delta in Task { if let food { await store.stepWeek(delta, food: food, evad: evad?.client, now: BoopClock.now()) } } })
    }

    /// Hét (weekly menu, shopping list) is hidden (`mezo-r36n9.288.3`; Receptek and Kamra came back with Kaja,
    /// `mezo-r36n9.288.8`): a restored or asked-for Hét lands on Ma.
    private var tab: EtelTab {
        let t = EtelTab(rawValue: selected) ?? .ma
        return HiddenAreas.isHidden(.menu) && t == .het ? .ma : t
    }

    /// On Ma the hero card carries the numbers, so the head names the window open now and its suggestion
    /// (`mezo-r36n9.184`); with no window open now (or another tab) the verdict stays.
    private var maHead: (headline: String, sentence: String)? {
        guard tab == .ma, let now = store.plan?.windows.first(where: { $0.state == .now }) else { return nil }
        return ("Most: \(now.label.lowercased())", now.suggestion?.text ?? "")
    }

    /// The recipes of the weekly menu on show, for their photos.
    private var menuRecipeIds: Set<UUID> {
        Set((evad?.menu.week?.days ?? []).flatMap(\.meals).compactMap { $0.recipeId.flatMap(UUID.init(uuidString:)) })
    }

    var body: some View {
        page
            .navigationDestination(item: $hetSub) { sub in
                Group {
                    switch sub {
                    case .menu:
                        EtelMenuPage(close: { hetSub = nil },
                                     openRecipes: { hetSub = nil; menuOnly = true; selected = EtelTab.receptek.rawValue },
                                     picture: { store.picture(of: $0) })
                            // The recipe photos of the shown week's meals (only what is missing; never a reload).
                            .task(id: menuRecipeIds) { if let food { await store.loadMenuPictures(menuRecipeIds, food: food) } }
                    case .list:
                        EtelListPage(close: { hetSub = nil }, openMenu: { hetSub = .menu })
                    }
                }
                .environment(evad)
                .vkPage()
            }
            .navigationDestination(item: $recipePage) { ref in
                RecipeDetailPage(recipeId: ref.id, store: store, onLogged: { Task { await reload() } }, onClose: { recipePage = nil })
                    .vkPage()
                    .vkZoomPage(ref)
            }
            .onAppear {
                guard !tookEntry, let e = roomEntry, e.hue == .fuel else { return }
                tookEntry = true
                if let t = e.tab.flatMap(EtelTab.init(rawValue:)) { selected = t.rawValue }
                let sub: EtelHetSub? = HiddenAreas.isHidden(.menu) ? nil : (e.sub == "menu" ? .menu : e.sub == "list" ? .list : nil)
                // a second push must wait for the room's own push to land (mezo-r36n9.358)
                if let sub { Task { try? await Task.sleep(for: .milliseconds(450)); hetSub = sub } }
            }
            .environment(\.nkRoomLook, EtelLook.room)
    }

    @ViewBuilder private var page: some View {
        let today = etelVerdict(day: store.day, plan: store.plan, problem: store.day == nil ? (store.dayProblem ?? (food == nil ? .unauthorized : nil)) : nil)
        let v = etelTabVerdict(tab, today: today, recipes: store.recipesLoaded ? store.recipes : nil, shelf: store.shelfLoaded ? store.shelf : nil,
                                week: store.week.map { hetWeek($0, scores: store.weekScores, today: store.ymd, scoreFailures: store.weekScoreFailures,
                                                             adherence: store.weekAdherence) })
        NKAreaPage(hue: .fuel, name: "Étel", eyebrow: "Étel · \(tab.rawValue.lowercased())", level: store.day == nil ? nil : v.level,
                   display: etelDayPoints(store.day).map { "\($0)" },
                   headline: maHead?.headline ?? v.headline, sentence: maHead?.sentence ?? v.sentence, glyph: "bowl-cream",
                   tabs: etelTabs(pending: store.pending.count).filter { $0.name != EtelTab.het.rawValue || !HiddenAreas.isHidden(.menu) },
                   selectedTab: Binding(get: { tab.rawValue }, set: { selected = $0 }),
                   actions: [NKAreaAction(glyph: "plus-ink", label: "Étkezés rögzítése") { composer = MealStart(entrance: .pick) },
                             NKAreaAction(glyph: "cup-cream", label: "Ital rögzítése") { composer = MealStart(entrance: .drink) },
                             NKAreaAction(glyph: "repeat-deep", label: "Frissítés") { Task { await reload() } }],
                   onBack: { if let closeRoom { closeRoom() } else { dismiss() } },
                   onAsk: { openDestination(.chat) }) {
            switch tab {
            case .ma:
                EtelMa(store: store, onToast: { toast = $0 },
                       onRetry: { Task { await reload() } },
                       onCapture: { composer = MealStart(entrance: $0) }, onCompose: { composer = $0 },
                       onDelete: { deleteMeal($0, title: $1) }, onCard: cardAction,
                       onSheet: { etelSheet = $0 }, onAsk: { openDestination(.chat) })
            case .receptek:
                EtelReceptek(store: store, onImport: { recipeSheet = .importer($0) }, onWorkshop: { recipeSheet = .workshop },
                             onCooked: { recipeSheet = .cooked(.input) },
                             onOpen: { recipePage = RecipePageRef(id: $0.id) }, onRetry: { Task { await reload() } }, menuOnly: $menuOnly)
            case .kamra:
                EtelKamra(store: store, onAdd: { kamraSheet = .add($0) }, onOpen: { kamraSheet = .item($0) }, onRetry: { Task { await reload() } },
                          onSheet: { etelSheet = $0 })
            case .het:
                hetTab
            }
            Color.clear.frame(height: 20)
        }
        // No pull-to-refresh (owner, 2026-11-27, `mezo-r36n9.191`): the top of a page never pulls down. The head's
        // Frissítés button reloads the room.
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))

        // The delete's own toast line carries Visszavonás; any other toast in the 6 s does not (`mezo-r36n9.184`).
        .nkToast($toast, action: moment.undo.action(for: toast)) { moment.undo.undo() }
        .mealMoment(moment)
        .onAppear {
            moment.onToast = { toast = $0 }
            moment.onClear = { if toast == $0 { toast = nil } }
            moment.onRefresh = { Task { await reload() } }
            moment.hostStore = store
        }
        // A waiting delete never outlives the room or the app in the foreground. Only the background counts: the
        // inactive phase (Control Center, a Face ID prompt, a call banner) comes back with the toast still up.
        // a page pushed over the room (recipe, Hét subpage) is not leaving it (mezo-r36n9.358)
        .onDisappear { if recipePage == nil && hetSub == nil { commitAllNow() } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { commitAllNow() } }
        // Read the flag here so the page re-renders when it flips (boop-ios.md §9).
        .sheet(item: Binding(get: { [d = dimension] in d }, set: { dimension = $0 })) { d in
            DimensionSheet(selection: d)
        }
        .sheet(item: Binding(get: { [c = composer] in c }, set: { composer = $0 }), onDismiss: {
            // A swipe-dismissed composer leaves its parked draft as a card: show it.
            Task { await store.refreshPending(ritmus?.food) }
            moment.surfaceClosed()
        }) { start in
            MealComposerSheet(start: start) { saved in
                let current = composer?.id == start.id
                moment.composerDone(saved, current: current)
                if current { composer = nil }
                Task { await reload() }
            }
            .onAppear { moment.opened() }
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.room) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(get: { [r = recipeSheet] in r }, set: { recipeSheet = $0 }), onDismiss: { moment.surfaceClosed() }) { sheet in
            Group {
                switch sheet {
                case .importer(let mode):
                    RecipeImportHost(mode: mode, food: food, profile: store.profile) { saved($0) }
                case .workshop:
                    RecipeWorkshopSheet(food: food, profile: store.profile) { saved($0) }
                case .cooked(let start):
                    CookedCaptureSheet(food: food, profile: store.profile, start: start,
                                       onSaved: { saved($0) }, onSavedLog: { savedAndLogged($0) })
                }
            }
            .onAppear { moment.opened() }
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.room) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(get: { [k = kamraSheet] in k }, set: { kamraSheet = $0 })) { sheet in
            Group {
                switch sheet {
                case .item(let row):
                    PantryItemDetailSheet(row: row, store: store, onEat: eat, onToast: { toast = $0 }, onRefine: { refine(row, $0) })
                case .refine(let row, let route):
                    PantryAddSheet(route: route, profile: store.profile, replacing: row) { saved in
                        store.shelfReplaced(saved)
                        kamraSheet = nil
                        toast = "\(saved.name): a pontos adatok a kamrádban"
                        if let food { Task { await store.loadShelf(food: food) } }
                    }
                case .add(let route):
                    PantryAddSheet(route: route, profile: store.profile) { added in
                        store.shelfAdded(added)
                        kamraSheet = nil
                        toast = "\(added.name) a kamrádban"
                    }
                }
            }
            .presentationDetents([.large])
            .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.room) }
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(get: { [s = etelSheet] in s }, set: { etelSheet = $0 })) { sheet in
            Group {
                switch sheet {
                case .sensitivity:
                    SensitivitySheet(food: food) { profile, text in store.profileSaved(profile); toast = text; Task { await reload() } }
                case .diet:
                    DietSettingsSheet(food: food) { text in toast = text; Task { await reload() } }
                case .rhythm:
                    RhythmSheet(food: food) { text in toast = text; Task { await reload() } }
                case .skip(let window):
                    SkipSheet(window: window, store: store, food: food) { text in toast = text; Task { await reload() } }
                case .kimelo:
                    SkipSheet(window: nil, store: store, food: food) { text in toast = text }
                case .supplements:
                    SupplementEditSheet(store: store)
                }
            }
            .etelSheetStyle()
        }
        .sheet(item: Binding(get: { [d = hetDay] in d }, set: { hetDay = $0 })) { day in
            HetDaySheet(day: day, store: store)
                .presentationDetents([.large])
                .presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.room) }
                .presentationCornerRadius(34)
                .presentationDragIndicator(.visible)
        }
        .task { await reload() }
        #if DEBUG
        // Review hooks (`-etelSheet detail|import|text|workshop`): open a recipe's page or the Receptek sheets without tapping.
        .task {
            guard let which = UserDefaults.standard.string(forKey: "etelSheet") else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            switch which {
            case "detail": recipePage = RecipePageRef(id: UUID(uuidString: "7d2a0c74-3e5f-4a2a-9c74-9f1f6e3c2d03")!)
            case "detail2": recipePage = RecipePageRef(id: UUID(uuidString: "2f5c8b96-6b21-4d5c-9b96-c2b39b6f5a06")!)
            case "import": recipeSheet = .importer(.link)
            case "text": recipeSheet = .importer(.text)
            case "workshop": recipeSheet = .workshop
            case "cooked": recipeSheet = .cooked(.input)
            case "cooked-filled": recipeSheet = .cooked(.filled)
            // with `-etelReview other|added|facts` the review opens one step further (PRecipeReview.debugOpen)
            case "cooked-review": recipeSheet = .cooked(.review)
            case "kamra-estimated": if let food { await store.loadShelf(food: food); if let r = store.shelf.first(where: \.estimated) { kamraSheet = .item(r) } }
            case "kamra-item": if let food { await store.loadShelf(food: food); if let r = store.shelf.first { kamraSheet = .item(r) } }
            case "kamra-catalog": if let food, let r = (try? await food.pantry(query: "zab"))?.first(where: { !$0.onShelf }) { kamraSheet = .item(r) }
            case "add-link": kamraSheet = .add(.link)
            case "add-label": kamraSheet = .add(.label)
            case "add-manual": kamraSheet = .add(.manual)
            case "add-barcode": kamraSheet = .add(.barcode)
            case "usuals": composer = MealStart(entrance: .usual)
            case "compose": composer = MealStart(entrance: .pick)
            case "compose-recipe": composer = MealStart(entrance: .recipe)
            case "compose-pantry": composer = MealStart(entrance: .pantry)
            case "compose-drink": composer = MealStart(entrance: .drink)
            case "sensitivity": etelSheet = .sensitivity
            case "diet": etelSheet = .diet
            case "rhythm": etelSheet = .rhythm
            case "kimelo": etelSheet = .kimelo
            case "supplements": etelSheet = .supplements
            case "skip": if let food, let plan = try? await food.plan(BoopClock.now()), let w = plan.windows.first(where: { $0.state == .now || $0.state == .pending }) { await store.load(food: food, now: BoopClock.now()); etelSheet = .skip(w) }
            case "het-day": if let food { await store.loadWeek(food: food, evad: evad?.client, now: BoopClock.now()); if let w = store.week {
                hetDay = hetWeek(w, scores: store.weekScores, today: store.ymd, adherence: store.weekAdherence).days.last { $0.date < store.ymd } } }
            default: break
            }
        }
        #endif
        .task(id: tab) {
            guard let food else { return }
            switch tab {
            case .receptek: if !store.recipesLoaded { await store.loadRecipes(food: food) }
            case .kamra: if !store.shelfLoaded { await store.loadShelf(food: food) }
            case .het:
                // the menu and list cards need the season; a direct open (wall card, link) may come before the ring read it
                if evad?.overview == nil { await evad?.load() }
                if !store.weekLoaded { await store.loadWeek(food: food, evad: evad?.client, now: BoopClock.now()) }
                // loaded here, not by the cards: a card with nothing yet is empty, and an empty view never runs its task
                if evad?.overview != nil, let menu = evad?.menu { await menu.loadMenu(); await menu.loadList() }
            case .ma: break
            }
        }
        .task(id: ritmus?.days.waiting([.meal])) { await store.refreshPending(ritmus?.food) }
        // A meal from the global „+", a chat card, or a logged sport that raised the day's goal: read the day again.
        .onDayChange(store.ymd, readAt: { readAt }) { await reload() }
    }

    // MARK: Deleting a meal (mezo-r36n9.184)

    /// Takes a logged meal off the page now; the server deletes it when the Visszavonás toast runs out (shared with the
    /// meal moment's page, `MealUndo`).
    func deleteMeal(_ m: BoopCore.Meal, title: String) { moment.undo.delete(m, title: title, in: store) }

    /// Leaving the room or the app: every waiting delete goes now, and its Visszavonás leaves with it.
    private func commitAllNow() { moment.undo.commitAllNow() }

    private func reload() async {
        guard let food else { return }
        // Pull to refresh is also "the net is here": what waited on the phone goes out now. A send already on the
        // wire (a photo analysis can take a minute) must not hold the room back, so this never waits behind it.
        await ritmus?.food.flushUnlessBusy()
        readAt = ritmus?.days.reports ?? 0
        await store.refreshPending(ritmus?.food)
        await store.load(food: food, now: BoopClock.now())
        if store.recipesLoaded || tab == .receptek { await store.loadRecipes(food: food) }
        if store.shelfLoaded || tab == .kamra { await store.loadShelf(food: food) }
        if store.weekLoaded || tab == .het { await store.loadWeek(food: food, evad: evad?.client, now: BoopClock.now()) }
    }

    /// "Megeszem belőle" from a food's page: the sheet closes, then the serving confirmation opens (two sheets never
    /// swap in one tick).
    private func eat(_ facts: LookupItem) {
        kamraSheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            composer = MealStart(entrance: .serving, serving: facts)
        }
    }

    /// „Mentem, és rögzítem mára": saved into the library, then one serving logged in one tap (the toast says both).
    /// The log may answer before or after the recipe sheet is gone: the meal sheet waits for it (spec §5.4).
    private func savedAndLogged(_ recipe: Recipe) {
        moment.willClose()
        saved(recipe, quietly: true)      // the sheet or the combined toast names it
        Task {
            let logged = await store.logRecipe(recipe, clientRef: UUID())
            moment.arrive(savedAndLoggedResult(recipeName: recipe.name, logged))
            if case .saved = logged { await reload() }
        }
    }

    /// A save from a tap on this page: the meal sheet or the toast; a failure keeps today's sentence.
    private func deliver(_ outcome: MealSaveOutcome) {
        switch outcome {
        case .saved(let saved): moment.arrive(saved)
        case .failed(let why): toast = why
        }
    }

    /// „Pontosítom" from a food's page: the page closes, then the chosen reader opens on the same food.
    private func refine(_ row: PantryRow, _ route: PantryAddRoute) {
        kamraSheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            kamraSheet = .refine(row, route)
        }
    }

    /// A recipe the owner just saved: into the library, the sheet closes, the toast says so.
    private func saved(_ recipe: Recipe, quietly: Bool = false) {
        store.recipeSaved(recipe)
        recipeSheet = nil
        if !quietly { toast = "\(recipe.name) elmentve" }
        Task { if let food { await store.loadRecipes(food: food) } }
    }

    private func cardAction(_ action: PendingCardAction, _ card: PendingDraft) {
        guard let box = ritmus?.food else { return }
        switch action {
        case .save: Task { deliver(await store.saveCard(card, box: box)) }
        case .retryPhoto:
            guard let food else { return }
            Task {
                let ok = await box.retryPhoto(card.id, attacher: food)
                toast = ok ? "A fotó felment" : "A fotót most nem tudom feltölteni"
                await store.refreshPending(box)
            }
        case .edit: composer = MealStart(entrance: .pick, card: card)
        case .retry: Task { await box.retry(card.id); await box.flush(); await store.refreshPending(box) }
        case .discard: Task { await box.discard(card.id); await store.refreshPending(box) }
        }
    }
}

/// The Monday (00:00, the phone's zone) of the calendar week holding `now`, moved by `offset` weeks.
func etelWeekMonday(of now: Date, offset: Int = 0, calendar: Calendar = .current) -> Date {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = calendar.timeZone
    let day = cal.startOfDay(for: now)
    let weekday = cal.component(.weekday, from: day)   // 1 = Sunday
    let monday = cal.date(byAdding: .day, value: -((weekday + 5) % 7), to: day) ?? day
    return cal.date(byAdding: .day, value: offset * 7, to: monday) ?? monday
}
