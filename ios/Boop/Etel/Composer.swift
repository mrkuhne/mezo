import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// The meal capture composer (B4 Task 10, spike `EComposer`): five entrances, the free-text field, the editable draft, and the
// offline path. Offline-first is the point — the owner stopped logging food because he had no signal: the phone keeps the
// photo and the words, Boop computes when the net returns, and a card asks for one tap. Nothing is saved without it.

/// How the composer opens: the entrance the owner chose, words already typed, or a confirmation card to look over.
extension MealStart.Entrance {
    /// The composer stage an entrance opens straight on; nil for the ones that act (photo, text) or wait (pick, serving).
    var openingStage: MealComposerModel.Stage? {
        switch self {
        case .recipe: .recipes
        case .pantry: .pantry
        case .barcode: .barcode
        case .usual: .usuals
        case .photo, .text, .serving, .pick, .drink, .edit: nil
        }
    }
}

struct MealStart: Identifiable {
    enum Entrance: Equatable { case pick, photo, text, recipe, pantry, barcode, usual, serving, drink, edit }
    let id = UUID()
    var entrance: Entrance = .pick
    var text = ""
    var card: PendingDraft?
    /// A shelf or catalog food the owner chose to eat (the Kamra): it opens the serving confirmation, in grams.
    var serving: LookupItem?
    /// A logged meal to correct (`mezo-r36n9.184`): the composer opens on its draft and saves over it.
    var editing: BoopCore.Meal?
    /// When the meal was eaten, if not now: a window card's „+" on a window already over (`mezo-r36n9.184`).
    var at: Date?
    /// A recipe or a usual meal already chosen elsewhere (the Kaja search page, `mezo-r36n9.288.8`): the composer
    /// opens straight on its draft instead of the list.
    var recipe: Recipe?
    var usual: UsualMeal?

    /// The composer's mode: the Ital door, a drink card reopened from the room (`mezo-r36n9.160`), or a drink corrected.
    var kind: MealKind {
        entrance == .drink || card?.kind == .drink || editing?.slot == MealKind.drink.fixedSlot ? .drink : .meal
    }
}

/// The composer's state and its decisions, apart from any view.
@MainActor @Observable
final class MealComposerModel {
    enum Stage: Equatable { case pick, working, draft, queued, recipes, pantry, barcode, serving, usuals }
    typealias SaveOutcome = MealSaveOutcome

    private(set) var stage: Stage = .pick
    var text = ""
    /// The chosen photo, already JPEG at a long edge of 1600 px.
    private(set) var photo: Data?
    var draft: MealDraft?
    private(set) var problem: String?
    /// What the offline chip says once the capture waits on the phone.
    private(set) var chip: String?
    /// Set when a capture went to Boop as a background job: the sheet closes with this toast (mezo-r36n9.303).
    private(set) var sent: String?
    /// On in the app's sheet: text and photo captures go through the outbox as server jobs instead of one long request.
    var backgroundJobs = false
    private(set) var capturedAt: Date
    /// The save's idempotency key: a retry after a lost answer is the same meal, never two.
    private(set) var clientRef = UUID()
    private(set) var saving = false
    var profile: SensitivityProfile?
    private(set) var cardId: UUID?
    /// The barcode that rides along with the capture (an unknown code, kept for the label photo's draft).
    private(set) var barcode: String?
    /// The scanned product waiting for the owner to say how much he ate (the serving confirmation).
    private(set) var scanned: (item: LookupItem, source: LookupSource, code: String)?
    /// The capture came from a card the owner is looking over (not made in this sheet).
    private(set) var adopted = false
    /// The old failed card this capture replaces; it goes once the new capture is safe (a draft, or queued).
    private var replacing: UUID?
    private var capturedOverride: Date?
    /// The old capture was too old for the server: this one is dated today and the sheet says so.
    private(set) var redated = false
    private var parkedPhotoRef: UUID?
    private(set) var recipes: [Recipe]?
    private(set) var shelf: [PantryRow]?
    /// A recipe pick is waiting for the shelf (`useRecipe`); further taps are ignored until it lands.
    private(set) var pickingRecipe = false
    /// The owner's usual meals, ranked by the server (the fifth entrance).
    private(set) var usuals: [UsualMeal]?
    /// The chips above the words in drink mode: the drink bucket only, kept apart from the Szokásos page's full list.
    private(set) var usualDrinks: [UsualMeal] = []
    /// What the draft says about where a chosen usual meal came from: its own lines, or only its name (re-estimated).
    private(set) var usualNote: String?
    private(set) var listProblem: String?
    /// When the owner says he ate, if not now (a meal logged afterwards). nil = now.
    private(set) var chosenAt: Date?
    /// The draft is a card's: it carries the moment of its capture until he picks another one.
    private(set) var keepsCardMoment = false
    /// A capture that failed earlier is being redone: without a pick it keeps its own old moment.
    var redoesOldCapture: Bool { capturedOverride != nil }
    /// The stamp is this moment: nothing picked, and no earlier capture's time rides along.
    var isNow: Bool { chosenAt == nil && !keepsCardMoment && !redoesOldCapture }
    /// A draft is open and the owner is adding one more thing to it (a recipe, a shelf food, a scanned product, more
    /// words or a photo): what he picks joins the draft instead of replacing it.
    private(set) var adding = false
    /// What he types to add to an open draft.
    var moreText = ""
    /// The shortest time the "working" stage stays up (the scan over the photo is worth seeing); zero in tests.
    var minWorking: Duration = .zero

    private let drafter: any MealDrafting
    private let saver: @Sendable (MealDraft, UUID, Date) async throws -> BoopCore.Meal
    /// Saves a correction over a logged meal (`mezo-r36n9.184`): its id, the edited draft, its moment.
    private let updater: (@Sendable (UUID, MealDraft, Date) async throws -> Void)?
    /// The logged meal being corrected; nil = a new capture.
    private(set) var editingId: UUID?
    var isEditing: Bool { editingId != nil }
    private let lists: (recipes: @Sendable () async throws -> [Recipe], shelf: @Sendable () async throws -> [PantryRow])?
    private let usualsLoader: (@Sendable () async throws -> [UsualMeal])?
    private let outbox: FoodOutbox?
    private let online: () -> Bool
    private let clock: () -> Date
    private let calendar: Calendar
    /// A meal or a drink (`mezo-r36n9.160`): a drink's slot is always `drink`, whatever the clock says.
    let kind: MealKind
    /// Tells the room its cards changed (a draft was parked, a card went).
    var changed: () -> Void = {}

    init(drafter: any MealDrafting, saver: @escaping @Sendable (MealDraft, UUID, Date) async throws -> BoopCore.Meal,
         updater: (@Sendable (UUID, MealDraft, Date) async throws -> Void)? = nil,
         lists: (recipes: @Sendable () async throws -> [Recipe], shelf: @Sendable () async throws -> [PantryRow])? = nil,
         usuals: (@Sendable () async throws -> [UsualMeal])? = nil,
         outbox: FoodOutbox?, online: @escaping () -> Bool = { true }, clock: @escaping () -> Date = { Date() },
         calendar: Calendar = .current, kind: MealKind = .meal) {
        self.drafter = drafter; self.saver = saver; self.updater = updater; self.lists = lists; self.usualsLoader = usuals; self.outbox = outbox; self.online = online
        self.clock = clock; self.calendar = calendar; self.kind = kind
        capturedAt = clock()
    }

    convenience init(food: FoodClient, outbox: FoodOutbox?, online: @escaping () -> Bool, clock: @escaping () -> Date = { BoopClock.now() },
                     kind: MealKind = .meal) {
        self.init(drafter: food, saver: { draft, ref, at in try await food.save(draft, clientRef: ref, capturedAt: at) },
                  updater: { id, draft, at in try await food.updateMeal(id, with: draft, at: at) },
                  lists: (recipes: { try await food.recipes() }, shelf: { try await food.pantry() }),
                  usuals: { try await food.usuals(slot: FoodClient.slot(at: BoopClock.now(), cal: .current, kind: kind)) },
                  outbox: outbox, online: online, clock: clock, kind: kind)
    }

    /// The slot a capture gets at a moment: the clock's window for a meal, always `drink` for a drink.
    func slot(at date: Date) -> String { FoodClient.slot(at: date, cal: calendar, kind: kind) }

    /// The owner's usual drinks for the chips above the words (drink mode only); a failure leaves the chips empty.
    func loadUsualDrinks() async {
        guard kind == .drink, let usualsLoader else { return }
        // The server ranks the drink bucket first and the meals after it; the chips show drinks only.
        usualDrinks = ((try? await usualsLoader()) ?? []).filter { $0.slot == MealKind.drink.fixedSlot }
    }

    var isOnline: Bool { online() }

    // MARK: When

    /// The moment a new capture is stamped with: the time he chose, else the failed capture's own, else now.
    private func stamp() -> Date { chosenAt ?? capturedOverride ?? clock() }

    /// How far back a meal may be dated (the server refuses a day more than a week old).
    var earliestTime: Date { calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: clock())) ?? clock() }

    /// The owner says when he ate. nil = now. Never in the future, never older than the server takes; an open draft
    /// moves with it (its day and its window follow the time).
    func setTime(_ date: Date?) {
        let now = clock()
        chosenAt = date.map { min(now, max(earliestTime, $0)) }
        capturedAt = stamp()
        redated = false
        keepsCardMoment = false
        if draft != nil {
            draft?.date = dayString(capturedAt)
            draft?.slot = slot(at: capturedAt)
        }
    }

    /// Minutes between the stamped time and now, for the quick chips (0 = now).
    var minutesAgo: Int { max(0, Int(clock().timeIntervalSince(capturedAt) / 60)) }

    /// The row's Tegnap chip (`mezo-r36n9.159`): yesterday at this clock time, the picker then moves the hour.
    func setYesterday() {
        setTime(calendar.date(byAdding: .day, value: -1, to: clock()) ?? clock())
    }

    // MARK: Adding to an open draft

    func addMore(_ stage: Stage) { adding = true; show(stage) }
    func cancelAdding() { adding = false; show(draft == nil ? .pick : .draft) }

    /// More words and/or a photo for an open draft: Boop reads them and the lines join the ones already there. The
    /// first photo becomes the meal's photo. Needs the net; with none the draft stays exactly as it was.
    func addFromBoop(photo extra: Data?) async {
        let words = moreText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard draft != nil, !words.isEmpty || extra != nil else { return }
        guard online() else { problem = "Ehhez net kell — a vázlat marad, ahogy volt."; return }
        problem = nil; stage = .working
        let started = ContinuousClock.now
        do {
            let d = try await drafter.draft(date: capturedAt, text: words.isEmpty ? nil : words, photo: extra, barcode: nil)
            await linger(since: started)
            if d.items.isEmpty { problem = "Ebből nem ismertem fel semmit — írd le másképp." }
            draft?.items.append(contentsOf: d.items)
            if photo == nil, let extra { photo = extra }
            moreText = ""
        } catch {
            problem = "Most nem sikerült hozzáadnom. A vázlat marad, ahogy volt."
        }
        adding = false; stage = .draft
        await ensureParked()
    }

    /// A photo taken while a draft is open: shrunk like any other, then read into the draft.
    func addPhotoToDraft(_ data: Data?) async {
        guard let data, let jpeg = await Task.detached(operation: { MealPhoto.jpeg(from: data) }).value else {
            problem = "Ezt a képet nem tudtam megnyitni."; return
        }
        await addFromBoop(photo: jpeg)
    }

    /// Keeps the working stage up for its minimum time, so the scan over a photo is seen and never flashes.
    private func linger(since started: ContinuousClock.Instant) async {
        let left = minWorking - (ContinuousClock.now - started)
        if left > .zero { try? await Task.sleep(for: left) }
    }
    var canSubmit: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || photo != nil }
    var hasPhoto: Bool { photo != nil }

    // MARK: Pick

    /// Takes the chosen picture (shrunk to what the server accepts); an unreadable one is said, not swallowed.
    func setPhoto(_ data: Data?) async {
        guard let data else { problem = "Ezt a képet nem tudtam megnyitni."; return }
        let jpeg = await Task.detached { MealPhoto.jpeg(from: data) }.value
        guard let jpeg else { problem = "Ezt a képet nem tudtam megnyitni."; return }
        photo = jpeg; problem = nil
    }

    func clearPhoto() { photo = nil }

    // MARK: Barcode

    /// Keeps an unknown code for the capture: the label photo's draft is asked for with it, and the draft keeps it.
    func carryCode(_ code: String) { barcode = code }
    func clearCode() { barcode = nil }

    /// A found product goes to the serving confirmation — never straight into the draft.
    func showServing(_ item: LookupItem, source: LookupSource, code: String) {
        scanned = (item, source, code); show(.serving)
    }

    /// The owner confirmed the amount: the scanned product is now one line of an editable draft (nothing is saved yet).
    func confirmServing(_ line: DraftItem) {
        guard let scanned else { return }
        if adding, draft != nil {
            draft?.items.append(line)
            barcode = nil; self.scanned = nil; adding = false
            stage = .draft
            return
        }
        capturedAt = stamp()
        // A food chosen from the Kamra has no scanned code: the draft carries none (and no lookup source).
        let scannedCode = !scanned.code.isEmpty
        draft = MealDraft(date: dayString(capturedAt), slot: slot(at: capturedAt), title: nil,
                          items: [line], barcode: scannedCode ? scanned.code : nil, lookupSource: scannedCode ? scanned.source : nil)
        barcode = nil; self.scanned = nil
        stage = .draft
    }

    func show(_ stage: Stage) { problem = nil; if stage == .usuals || stage == .pick { usualNote = nil }; self.stage = stage }

    // MARK: Draft

    /// Asks Boop for a draft — or, with no net (or no model), keeps the capture on the phone for later.
    func submit() async {
        // The owner's own submit: whatever a chosen usual meal said about itself no longer applies.
        usualNote = nil
        await performSubmit()
    }

    private func performSubmit() async {
        guard canSubmit, stage == .pick else { return }
        capturedAt = stamp(); problem = nil
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard online() else { return await keep(words: words, why: .offline) }
        // Text or a photo goes to Boop as a background job (mezo-r36n9.303): the sheet closes at once and the Kaja page
        // shows the card until the draft is ready. A barcode alone stays instant (a lookup, no model).
        if backgroundJobs, editingId == nil, barcode == nil, !words.isEmpty || photo != nil {
            return await keep(words: words, why: .sent)
        }
        stage = .working
        let started = ContinuousClock.now
        do {
            var d = try await drafter.draft(date: capturedAt, text: words.isEmpty ? nil : words, photo: photo, barcode: barcode)
            await linger(since: started)
            // A meal logged afterwards belongs to the window of the time he gave, not of the moment he typed it.
            if chosenAt != nil { d.date = dayString(capturedAt) }
            // A meal keeps the drafter's window unless the owner re-dated it; a drink is always a drink (`mezo-r36n9.160`).
            if chosenAt != nil || kind == .drink { d.slot = slot(at: capturedAt) }
            draft = d; stage = .draft
            await ensureParked()
            await discardReplaced()
        } catch FoodFetchError.offline {
            await keep(words: words, why: .offline)
        } catch FoodFetchError.slow {
            await keep(words: words, why: .slow)
        } catch FoodFetchError.unavailable {
            await keep(words: words, why: .modelDown)
        } catch FoodFetchError.unauthorized {
            stage = .pick; problem = "Újra be kell jelentkezned, aztán próbáld újra."
        } catch FoodFetchError.needsCredit {
            stage = .pick; problem = "Ehhez a felismeréshez kevés a kredited. A Keretem oldalon látod, mennyi van."
        } catch {
            stage = .pick; problem = "Most nem sikerült kiszámolnom. Próbáld újra, vagy írd le másképp."
        }
    }

    private enum Why { case offline, slow, modelDown, sent }

    private func keep(words: String, why: Why) async {
        guard let outbox else { stage = .pick; problem = "Most nem tudom eltenni a telefonra."; return }
        stage = .working
        var ref: UUID?
        do {
            ref = try photo.map { try outbox.storePhoto($0, rescale: false) }
            try await outbox.enqueueMeal(draft: MealCapture(text: words.isEmpty ? nil : words, barcode: barcode, kind: kind,
                                                                 slot: chosenAt != nil ? slot(at: capturedAt) : nil), photoRef: ref, capturedAt: capturedAt)
            await discardReplaced()
            changed()
            chip = switch why {
            case .offline: "Nincs net — a telefonon van, elküldöm, amint lesz."
            case .slow: "A szerver most lassú — elküldtem, szólok, ha kész."
            case .modelDown: "Most nem tudok számolni · a telefonon van, később újra próbálom"
            case .sent: nil
            }
            stage = .queued
            if why == .sent {
                sent = "Köszi, elküldtem — szólok, ha kész."
                Task { await outbox.flush() }
            }
        } catch {
            // The capture was rolled back as a whole: the photo file goes with it, nothing half-kept.
            if let ref { outbox.deletePhoto(ref) }
            stage = .pick
            problem = "Nem tudtam eltenni a telefonra — ne zárd be, próbáld újra."
        }
    }

    /// Writes the draft down as a card before any save is tried (see `FoodOutbox.park`). Never blocks the save.
    /// A correction never parks: a parked copy of an edited meal would later save as a second meal (`mezo-r36n9.184`).
    private func ensureParked() async {
        guard editingId == nil, let outbox, let d = draft else { return }
        let id = cardId ?? clientRef
        if parkedPhotoRef == nil, let photo { parkedPhotoRef = try? outbox.storePhoto(photo, rescale: false) }
        guard (try? outbox.park(d, id: id, capturedAt: capturedAt, text: text.isEmpty ? nil : text, photoRef: parkedPhotoRef)) != nil else { return }
        cardId = id
        changed()
    }

    private func discardReplaced() async {
        guard let old = replacing else { return }
        replacing = nil
        await outbox?.discard(old)
        changed()
    }

    /// A confirmation card's draft, opened for a last look and the tap.
    func adopt(_ card: PendingDraft, photo: Data?) {
        guard case .ready(var d) = card.state else { return }
        d.photo = photo
        capturedAt = card.capturedAt
        // The server refuses a day more than a week back: the meal is dated today, and the sheet says so.
        if card.isTooOld(now: clock(), calendar: calendar) { capturedAt = clock(); d.date = dayString(capturedAt); redated = true }
        keepsCardMoment = !redated
        draft = d; self.photo = photo
        clientRef = card.id; cardId = card.id; adopted = true; parkedPhotoRef = card.photoRef
        stage = .draft
    }

    /// A logged meal opened for correction (`mezo-r36n9.184`): its lines as a draft, at its own time; the save goes over it.
    func beginEdit(_ meal: BoopCore.Meal) {
        draft = MealDraft(editing: meal)
        chosenAt = meal.loggedAt; capturedAt = meal.loggedAt
        editingId = meal.id
        stage = .draft
    }

    /// A capture that failed, looked over: its words and photo come back into the picker, so nothing is retyped.
    /// It replaces the failed card once the new one is safe.
    func adoptFailed(_ card: PendingDraft, photo: Data?) {
        text = card.text ?? ""
        self.photo = photo
        replacing = card.id
        if card.isTooOld(now: clock(), calendar: calendar) { capturedOverride = nil; redated = true }
        else { capturedOverride = card.capturedAt; capturedAt = card.capturedAt }
        stage = .pick
    }

    /// A recipe's serving or a shelf food as a one-line draft.
    func use(_ item: DraftItem?) {
        guard let item else { return }
        if adding, draft != nil {
            draft?.items.append(item)
            adding = false; stage = .draft
            return
        }
        capturedAt = stamp()
        draft = MealDraft(date: dayString(capturedAt), slot: slot(at: capturedAt), title: nil, items: [item])
        stage = .draft
    }

    /// A recipe as one serving of its ingredients, gram by gram, each marked as part of the recipe (`mezo-r36n9.181`). The
    /// shelf is read (once) for the ingredients' numbers; when it cannot be read, or an ingredient cannot be a gram line,
    /// the recipe goes in as the single "1 adag" line, as before.
    func useRecipe(_ recipe: Recipe) async {
        // One pick at a time: a second tap while the shelf is still loading must not replace the plate being built.
        guard !pickingRecipe else { return }
        pickingRecipe = true
        defer { pickingRecipe = false }
        let addingTo = adding && draft != nil
        if shelf == nil, let lists { shelf = try? await lists.shelf() }
        // the owner left the recipe list while the shelf loaded: nothing to put on the plate
        guard stage == .recipes else { return }
        guard let lines = DraftItem.ingredientLines(of: recipe, shelf: shelf ?? []) else { use(DraftItem(recipe: recipe)); return }
        if addingTo, draft != nil {
            draft?.items.append(contentsOf: lines)
            adding = false; stage = .draft
            return
        }
        capturedAt = stamp()
        draft = MealDraft(date: dayString(capturedAt), slot: slot(at: capturedAt), title: recipe.name, items: lines)
        stage = .draft
    }

    /// One of the usual meals. With its latest occurrence's own lines the draft IS that meal (no model call, no re-estimate);
    /// without them the name goes through the ordinary draft like typed words and the draft says plainly that it is a
    /// re-estimate, not a copy. Either way nothing is saved without the owner's tap.
    func chooseUsual(_ usual: UsualMeal) async {
        if !usual.items.isEmpty {
            capturedAt = stamp()
            draft = MealDraft(date: dayString(capturedAt), slot: slot(at: capturedAt), title: usual.title, items: usual.items)
            usualNote = "Ezek a legutóbbi „\(usual.title)” tételei. A számok mentéskor a kamrád és a receptjeid mostani adataiból frissülhetnek — nézd át, mielőtt mented."
            show(.draft)
            return
        }
        show(.pick)
        text = usual.title
        usualNote = "Az előző „\(usual.title)” tételeit nem tudtam előhívni, ezért a nevéből becsültem újra — ez nem a korábbi étkezésed másolata. Nézd át a tételeket."
        await performSubmit()
    }

    func loadLists() async {
        if stage == .usuals {
            guard let usualsLoader else { listProblem = "Most nem érem el."; return }
            listProblem = nil
            do { usuals = try await usualsLoader(); listProblem = nil }
            catch {
                // A load the view already replaced (the stage changed under it) must not leave its cancellation as a problem.
                if Task.isCancelled { return }
                listProblem = (error as? FoodFetchError) == .offline ? "Nincs net — a listához kell." : "Most nem sikerült betölteni."
            }
            return
        }
        guard let lists else { listProblem = "Most nem érem el."; return }
        listProblem = nil
        do {
            if stage == .recipes { recipes = try await lists.recipes() } else { shelf = try await lists.shelf() }
            listProblem = nil
        } catch {
            if Task.isCancelled { return }
            listProblem = (error as? FoodFetchError) == .offline ? "Nincs net — a listához kell." : "Most nem sikerült betölteni."
        }
    }

    private func dayString(_ d: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: Editing the lines

    func setAmount(_ index: Int, _ value: Double) {
        guard draft?.items.indices.contains(index) == true, value >= 0 else { return }
        draft?.items[index].amount = value
    }
    /// He picked another of his items for an uncertain line (mezo-r36n9.303); what he said travels with it, so the
    /// save teaches the server his item for it.
    func swap(_ index: Int, to alt: DraftAlternative) {
        guard let item = draft?.items[safe: index] else { return }
        draft?.items[index] = item.swapped(to: alt)
    }
    func rename(_ index: Int, _ name: String) {
        guard draft?.items.indices.contains(index) == true else { return }
        draft?.items[index].name = name
    }
    func remove(_ index: Int) {
        guard draft?.items.indices.contains(index) == true else { return }
        draft?.items.remove(at: index)
    }

    var canSave: Bool { !(draft?.items.isEmpty ?? true) && !saving }

    // MARK: Save — the owner's tap

    func save() async -> SaveOutcome {
        guard var d = draft, !d.items.isEmpty, !saving else { return .failed("Nincs mit menteni.") }
        if let editingId { return await saveCorrection(d, of: editingId) }
        d.photo = photo ?? d.photo
        saving = true; defer { saving = false }
        draft = d
        await ensureParked()
        do {
            let meal = try await saver(d, clientRef, capturedAt)
            if let cardId { await outbox?.finishSave(cardId, meal: meal) }
            changed()
            let kcal = Int(meal.macros.kcal.rounded())
            let stranded = d.photo != nil && !meal.hasPhoto
            let photoLine = "a fotó még a telefonon vár"
            return .saved(.of(meal, toast: "\(draftTitle(d)) rögzítve · \(huInt(kcal)) kcal" + (stranded ? " · \(photoLine)" : ""),
                              quiet: stranded ? [photoLine] : []))
        } catch FoodFetchError.offline {
            return .failed("Nincs net — a vázlat itt marad, próbáld újra, amint van.")
        } catch FoodFetchError.unauthorized {
            return .failed("Újra be kell jelentkezned, aztán mentsd újra.")
        } catch FoodFetchError.rejected {
            return .failed(Self.rejectedSaveLine(d))
        } catch {
            return .failed("Nem sikerült elmenteni — próbáld újra.")
        }
    }

    /// A correction goes over the logged meal: never a new meal, never a parked card; the stored photo stays.
    private func saveCorrection(_ draft: MealDraft, of id: UUID) async -> SaveOutcome {
        guard let updater else { return .failed("Most nem tudom javítani.") }
        var d = draft; d.photo = nil
        saving = true; defer { saving = false }
        do {
            try await updater(id, d, capturedAt)
            changed()
            return .saved(.toast("\(draftTitle(d)) javítva · \(huInt(Int(d.total.kcal.rounded()))) kcal"))
        } catch FoodFetchError.offline {
            return .failed("Nincs net — a javítás itt marad, próbáld újra, amint van.")
        } catch FoodFetchError.unauthorized {
            return .failed("Újra be kell jelentkezned, aztán mentsd újra.")
        } catch FoodFetchError.notFound {
            return .failed("Ezt az étkezést közben törölted, nincs mit javítani.")
        } catch FoodFetchError.rejected {
            return .failed(Self.rejectedSaveLine(d))
        } catch {
            return .failed("Nem sikerült elmenteni — próbáld újra.")
        }
    }

    /// A refused save of a draft with lines tied to the shelf or the recipes: the likeliest cause is a source deleted since
    /// (a usual meal from weeks ago). The server does not say which line, so the sentence names the tied ones and what to do.
    static func rejectedSaveLine(_ d: MealDraft) -> String {
        let tied = d.items.filter { $0.pantryItemId != nil || $0.recipeId != nil }.map(\.name)
        guard !tied.isEmpty else { return "A szerver nem fogadta el ezt a vázlatot — nézd át a tételeket." }
        return "A szerver nem fogadta el a vázlatot. Lehet, hogy az egyik tétel forrását (\(tied.joined(separator: ", "))) törölted azóta a kamrádból vagy a receptjeid közül. Töröld ki a hibásat a \"Töröl\" gombbal, a többit el tudod menteni."
    }

    /// The owner sends a confirmation card away.
    func discardCard() async { if let cardId { await outbox?.discard(cardId); changed() } }
}

// MARK: - Opening the composer (shared by both looks)

/// What the sheet does first once its composer is set up: nothing, the camera (or the library), or the keyboard.
enum MealOpening: Equatable { case none, photo, type }

extension MealComposerModel {
    /// The app sheet's composer, set up from its start: the same for the old look and Porcelán (`mezo-r36n9.421.41`).
    /// A ready card's photo comes back as an image for the draft's head.
    static func sheet(start: MealStart, food: FoodClient, ritmus: RitmusEnvironment?) -> (model: MealComposerModel, cardPhoto: UIImage?) {
        let m = MealComposerModel(food: food, outbox: ritmus?.food, online: { [weak ritmus] in ritmus?.online ?? true },
                                  kind: start.kind)
        m.text = start.text
        m.minWorking = .milliseconds(2600)
        m.backgroundJobs = true
        m.changed = { [weak ritmus] in ritmus?.mealDraftsChanged() }
        if let meal = start.editing { m.beginEdit(meal) } else if let at = start.at { m.setTime(at) }
        var cardPhoto: UIImage?
        if let card = start.card {
            let bytes = card.photoRef.flatMap { ritmus?.food.photoData($0) }
            if case .ready = card.state {
                m.adopt(card, photo: bytes)
                cardPhoto = bytes.flatMap(UIImage.init(data:))
            } else if case .failed = card.state {
                m.adoptFailed(card, photo: bytes)
            }
        }
        return (m, cardPhoto)
    }

    /// The entrance's first move: a chosen recipe or usual meal goes straight to its draft, a list entrance opens its
    /// list, a serving its confirmation, a drink loads its chips; photo and text tell the sheet what to open.
    func begin(_ start: MealStart) async -> MealOpening {
        if let recipe = start.recipe { show(.recipes); await useRecipe(recipe); return .none }
        if let usual = start.usual { await chooseUsual(usual); return .none }
        if let stage = start.entrance.openingStage { show(stage); return .none }
        switch start.entrance {
        case .photo: return .photo
        case .text: return .type
        case .recipe, .pantry, .barcode, .usual: return .none
        case .drink: await loadUsualDrinks(); return .none
        case .serving: if let facts = start.serving { showServing(facts, source: .catalog, code: "") }; return .none
        case .pick, .edit: return .none
        }
    }

    #if DEBUG
    /// Simulator review (`-etelCompose photo|scan|draft`): the composer with a sample photo and words, without a camera.
    func previewCompose(food: FoodClient) async {
        guard let which = UserDefaults.standard.string(forKey: "etelCompose") else { return }
        let day = try? await food.day(BoopClock.now())
        if let id = day?.meals.first(where: \.hasPhoto)?.id, let bytes = try? await food.photo(mealId: id) { await setPhoto(bytes) }
        text = "csirke rizzsel, kb. másfél adag, kevés olajjal"
        // `failed`: the picture could not be read; his photo and words are still there
        if which == "failed" { problem = "Most nem sikerült kiszámolnom. Próbáld újra, vagy írd le másképp."; return }
        if which == "scan" || which == "draft" {
            if which == "scan" { minWorking = .seconds(20) }
            await submit()
        }
        // `card`: the confirmation card itself, read in the foreground instead of handed to the background queue;
        // `working`: the reading step held on screen.
        if which == "card" || which == "working" {
            backgroundJobs = false
            if which == "working" { minWorking = .seconds(30) }
            await submit()
        }
    }
    #endif
}

// MARK: - The sheet

/// Reads the signed-in user's food client and outbox from the environment and hosts the composer.
struct MealComposerSheet: View {
    let start: MealStart
    /// Étel's look by default; Kaja passes its own so the composer wears the Kaja glass and icons (`mezo-r36n9.298`).
    var look: NKRoomLook = EtelLook.room
    let onDone: (MealSaved?) -> Void
    @Environment(\.foodClient) private var food
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?

    var body: some View {
        Group {
            if let food {
                // The Porcelán face behind the switch (`mezo-r36n9.421.41`): every entry comes through this sheet.
                PMealComposer(start: start, food: food, ritmus: ritmus, onDone: onDone)
            } else {
                PMealComposerOffline(onClose: { onDone(nil) })
            }
        }
        // Étel's look wherever it opens (room, a meal's page, the global „+"), unless the opener passes one.
        .environment(\.nkRoomLook, look)
    }
}

// MARK: - Boop reading the plate

/// The working stage. With a photo: the picture, corner marks, and a scan line sweeping down and back over it while
/// the pill says what Boop is doing. With words only: the orb and the same steps. Still when motion is reduced.
enum MealScanView {

    /// What the pill says while a meal is read, in turn (the Porcelán face uses the same steps).
    static func steps(photo: Bool) -> [String] {
        photo ? ["Megnézem a képet…", "Felismerem, mi van rajta…", "Megbecsülöm az adagot…", "Kiszámolom…"]
            : ["Olvasom, amit írtál…", "Megkeresem a kamrádban…", "Kiszámolom…"]
    }

}
