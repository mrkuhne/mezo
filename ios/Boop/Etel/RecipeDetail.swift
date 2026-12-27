import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// The recipe's own page (a full-screen cover like a logged meal's, mezo-r36n9.226 — never a drawer): the owner's photo
// in the head, what is in it and how it is made, the numbers per serving with the recipe's own score, the times it went
// into a meal, and the one tap that logs a serving. The only drawer over it is one dimension of Boop's evaluation.

/// The last time a recipe was logged, the way the page says it.
func recipeLogLine(_ log: RecipeLog, now: Date = Date(), calendar: Calendar = .current) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d."
    let day = calendar.isDate(log.loggedAt, inSameDayAs: now) ? "Ma" : f.string(from: log.loggedAt)
    return "\(day) · \(etelSlotLabel(log.slot)) · \(huInt(Int(log.kcal.rounded()))) kcal"
}

/// The three template dimensions of a recipe (no logged context), plain.
func recipeBreakdownRows(_ b: MealBreakdown) -> [DimensionEntry] {
    b.dimensions.map { DimensionEntry(id: $0.id, name: $0.label, points: $0.points, dimension: $0) }
}

struct RecipeDetailPage: View {
    let recipeId: UUID
    let store: EtelStore
    /// Called after a serving was logged, so the room reloads its day.
    let onLogged: () -> Void
    let onClose: () -> Void

    /// The page covers the room, so the room's toast cannot show over it: it keeps its own.
    @State var toast: String?
    @State var logs: [RecipeLog]?
    @State var logsProblem = false
    @State var breakdown: RecipeBreakdown?
    @State var breakdownState: LoadState = .loading
    @State var logRef = UUID()
    /// The meal sheet after a one-tap log: this page presents it over itself, since a cover hides the room's sheets (spec §5.4).
    @State var moment = MealMomentModel()
    @Environment(\.scenePhase) var scenePhase
    @State var logging = false
    @State var showLibrary = false
    @State var showCamera = false
    @State var busyPhoto = false
    @State var askRemove = false
    /// The dimension whose explanation is open (the page's own drawer).
    @State var openDim: DimensionEntry?
    @State var vote: Bool?
    /// He tapped a vote on this page: the stored one read later must not overwrite it.
    @State private var voteTouched = false
    @State private var voteWrite: Task<Void, Never>?
    /// The re-fetch for the background explanation ran out of time (`RecipeProsePoll.maxWait`): stop saying it is being
    /// written, offer a look by hand instead (mezo-r36n9.231).
    @State var proseGaveUp = false
    @State var proseChecking = false
    /// What went wrong with the explanation: stays on the card (a toast would vanish, and looks like a success).
    @State var proseProblem: String?
    private static let proseFailed = "Most nem sikerült megírnom a magyarázatot. Nézz vissza később."
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The room look it was opened with (Étel or Kaja); its drawer keeps it.
    @Environment(\.nkRoomLook) private var look

    enum LoadState { case loading, ready, unavailable }

    // The Porcelán face opens its parts by pushing, and a push ends the covered page's own tasks: its load and its wait
    // for the explanation are kept here instead, and end only when the recipe itself is closed.
    @State var recipeDoor: PRecipePage.Door?
    @State var extrasTask: Task<Void, Never>?
    @State var extrasFor: UUID?
    @State var proseTask: Task<Void, Never>?

    var recipe: Recipe? { store.recipes.first { $0.id == recipeId } }

    /// The card is shown and Boop is still writing its words — the page re-fetches until they arrive.
    var proseWriting: Bool { !proseGaveUp && RecipeProsePoll.awaitingProse(breakdown) }

    /// The face: Porcelán with the „Új kinézet" switch on (`Porcelan/EtelOldalak/PRecipePage.swift`), else this one —
    /// one state, one load, one log; the Étel room, the Kaja pages and the search all land on the face the switch picks.
    var body: some View {
        porcelain
    }

// MARK: the score

    /// Optimistic vote; on failure it snaps back and says so. Writes are serialized (a fast toggle never lands out of
    /// order on the server), and once he has tapped, a late read of the stored vote no longer overwrites his choice.
    func setVote(_ value: Bool?, _ r: Recipe) {
        let before = vote
        vote = value
        voteTouched = true
        let previous = voteWrite
        voteWrite = Task {
            await previous?.value
            guard let food = store.currentFood else { vote = before; show("Nem sikerült elmenteni"); return }
            do { try await food.setBreakdownVote(recipeId: r.id, up: value) } catch {
                if vote == value { vote = before }
                show("Nem sikerült elmenteni")
            }
        }
    }

// MARK: actions

    func show(_ text: String) { toast = text }

    func loadExtras(_ r: Recipe) async {
        guard let food = store.currentFood else { breakdownState = .unavailable; logsProblem = true; return }
        async let l: Result<[RecipeLog], Error> = { do { return .success(try await food.recipeLogs(r.id)) } catch { return .failure(error) } }()
        async let b: Result<RecipeBreakdown, Error> = { do { return .success(try await food.recipeBreakdown(r.id)) } catch { return .failure(error) } }()
        let (gotLogs, gotBreakdown) = await (l, b)
        // A load the page restarted (the library refreshed under it) must not leave its cancellation as "unavailable".
        if Task.isCancelled { return }
        switch gotLogs { case .success(let v): logs = v; logsProblem = false; case .failure: logsProblem = true }
        switch gotBreakdown {
        case .success(let v): breakdown = v; breakdownState = .ready; proseGaveUp = false; proseProblem = nil
        case .failure: breakdownState = .unavailable
        }
        await loadVote(r)
        #if DEBUG
        // Simulator review: `-receptDim who` opens that dimension's page once the evaluation is in.
        if let id = UserDefaults.standard.string(forKey: "receptDim"),
           let e = breakdown?.breakdown.map(recipeBreakdownRows)?.first(where: { $0.id == id }) { openDim = e }
        #endif
    }

    /// The stored vote, once there is an explanation to vote on (a vote he already tapped here wins).
    private func loadVote(_ r: Recipe) async {
        guard breakdown?.breakdown?.summary?.isEmpty == false, !voteTouched, let food = store.currentFood else { return }
        let stored = try? await food.breakdownVote(recipeId: r.id)
        if !voteTouched && !Task.isCancelled { vote = stored }
    }

    /// Boop writes the explanation in the background (~2 min on the server, mezo-r36n9.219): re-fetch every ~8 s until
    /// it arrives, for at most `RecipeProsePoll.maxWait`. A failed fetch just waits for the next round; closing the page cancels it.
    func pollProse(_ r: Recipe) async {
        let started = Date()
        while RecipeProsePoll.shouldPoll(breakdown, elapsed: Date().timeIntervalSince(started)) {
            try? await Task.sleep(for: RecipeProsePoll.interval)
            if Task.isCancelled { return }
            guard let food = store.currentFood, let fresh = try? await food.recipeBreakdown(r.id) else { continue }
            if Task.isCancelled { return }
            if fresh.breakdown?.summary?.isEmpty == false, !voteTouched {
                // read the vote BEFORE swapping the card in: the swap ends this task
                let stored = try? await food.breakdownVote(recipeId: r.id)
                if Task.isCancelled { return }
                if !voteTouched { vote = stored }
            }
            breakdown = fresh
            if RecipeProsePoll.stoppedWithoutText(fresh) { proseProblem = Self.proseFailed }
        }
        if RecipeProsePoll.awaitingProse(breakdown) { proseGaveUp = true }
    }

    /// „Megnézem újra” after the wait ran out: one fetch by hand. Still being written → the automatic wait starts over.
    func checkProse(_ r: Recipe) async {
        guard !proseChecking else { return }
        proseProblem = nil
        proseChecking = true; defer { proseChecking = false }
        guard let food = store.currentFood, let fresh = try? await food.recipeBreakdown(r.id) else {
            proseProblem = "Most nem érem el. Próbáld újra kicsit később."; return
        }
        breakdown = fresh
        proseGaveUp = false
        if RecipeProsePoll.stoppedWithoutText(fresh) { proseProblem = Self.proseFailed }
        await loadVote(r)
    }

    func log(_ r: Recipe) async {
        guard !logging else { return }
        logging = true; defer { logging = false }
        switch await store.logRecipe(r, clientRef: logRef) {
        case .saved(let saved):
            logRef = UUID(); onLogged()
            moment.arrive(saved)
            if let food = store.currentFood { logs = (try? await food.recipeLogs(r.id)) ?? logs }
        case .failed(let why):
            show(why)
        }
    }

    func setPhoto(_ data: Data, _ r: Recipe) async {
        busyPhoto = true; defer { busyPhoto = false }
        show(await store.setRecipeImage(data, recipeId: r.id))
    }
}

