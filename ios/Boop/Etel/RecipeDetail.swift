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
        if PorcelanLook.on { porcelain } else { classic }
    }

    @ViewBuilder private var classic: some View {
        if let recipe {
            page(title: recipe.name, photo: store.large(.recipe(recipe.id)) ?? store.recipeImages[recipe.id]) {
                header(recipe)
                    .task(id: recipe.id) { if recipe.hasImage, let food = store.currentFood { await store.loadLarge(.recipe(recipe.id), food: food) } }
                score(recipe)
                sensitivity(recipe)
                ingredients(recipe)
                steps(recipe)
                history
            }
            .overlay(alignment: .bottom) { actionBar(recipe) }
            .geometryGroup()   // one container under the blur, as on the meal page (mezo-r36n9.245)
            .blur(radius: openDim == nil ? 0 : 14)
            .animation(reduceMotion ? nil : .snappy, value: openDim == nil)
            // A real sheet, never a panel drawn over the page: its drag-down may close only itself (mezo-r36n9.226).
            .sheet(item: Binding(get: { [d = openDim] in d }, set: { openDim = $0 })) { dimensionDrawer($0).environment(\.nkRoomLook, look) }
            .mealPhotoLibrary(isPresented: $showLibrary) { data in
                guard let data else { show("Ezt a képet nem tudom megnyitni"); return }
                Task { await setPhoto(data, recipe) }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker(onPick: { data in showCamera = false; Task { await setPhoto(data, recipe) } },
                             onCancel: { showCamera = false }).ignoresSafeArea()
            }
            .confirmationDialog("Letöröljem a recept fotóját?", isPresented: $askRemove, titleVisibility: .visible) {
                Button("Törlöm a fotót", role: .destructive) { Task { show(await store.removeRecipeImage(recipe.id)) } }
                Button("Mégsem", role: .cancel) {}
            } message: { Text("A recept marad, csak a fotója törlődik.") }
            .task(id: recipeId) { await loadExtras(recipe) }
            .nkToast($toast, action: moment.undo.action(for: toast)) { moment.undo.undo() }
            .mealMoment(moment)
            .onAppear {
                moment.onToast = { toast = $0 }
                moment.onClear = { if toast == $0 { toast = nil } }
                moment.onRefresh = { onLogged() }
            }
            .onDisappear { moment.undo.commitAllNow() }
            .onChange(of: scenePhase) { _, phase in if phase == .background { moment.undo.commitAllNow() } }
            .task(id: proseWriting) { if proseWriting { await pollProse(recipe) } }
        } else {
            page(title: "Nincs meg ez a recept") {
                Text("Úgy tűnik, már nincs a könyvtáradban.").nkFont(14).foregroundStyle(VK.fg.opacity(0.7))
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
            }
        }
    }

    private func page(title: String, photo: UIImage? = nil, @ViewBuilder content: () -> some View) -> some View {
        let blocks = content()
        return NKAreaSubPage(hue: .fuel, crumb: "Receptek", eyebrow: "Recept", title: title,
                             photo: photo.map { Image(uiImage: $0) }, onBack: { onClose() }) {
            VStack(spacing: 12) { blocks }
        }
    }

    // MARK: header

    /// The recipe in pills, its macros per serving, the menu switch and the photo.
    private func header(_ r: Recipe) -> some View {
        let s = r.perServing
        return VStack(alignment: .leading, spacing: 14) {
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                EtelPill(text: etelSlotLabel(r.category), glyph: "bowl-cream", tone: .hue)
                if let time = recipeTimeText(r) {
                    if let prep = r.prepMins, let cook = r.cookMins, prep > 0, cook > 0 {
                        EtelPill(text: "\(time) · \(prep) előkészítés, \(cook) főzés", glyph: "clock-ink")
                    } else {
                        EtelPill(text: time, glyph: "clock-ink")
                    }
                }
                EtelPill(text: "\(r.servings) adag")
                EtelPill(text: "NOVA \(r.nova)", tone: r.nova >= 3 ? .outline : .plain)
            }
            VStack(alignment: .leading, spacing: 8) {
                NKMono("EGY ADAG")
                EtelMacroTiles(kcal: s.kcal, p: s.p, c: s.c, f: s.f)
            }
            EtelMenuToggleRow(recipe: r, showsProblem: true)
            photoControls(r)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nkGlass()
    }

    /// The one tap that logs a serving, at the bottom as the meal page's Javítás · Törlés (mezo-r36n9.298).
    private func actionBar(_ r: Recipe) -> some View {
        Button { Task { await log(r) } } label: {
            Label(logging ? "Rögzítem…" : "Megeszem 1 adagot", systemImage: "fork.knife").nkFont(15, .semibold).foregroundStyle(NK.ground)
                .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(VK.fg.opacity(0.95)))
        }
        .buttonStyle(.plain)
        .disabled(logging)
        .accessibilityHint("Rögzít egy adagot most")
        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)
        .background(LinearGradient(colors: [.clear, NK.ground.opacity(0.9)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func photoControls(_ r: Recipe) -> some View {
        HStack(spacing: 14) {
            Menu {
                if PhotoCapture.cameraAvailable { Button("Fotózok", systemImage: "camera") { showCamera = true } }
                Button("Kiválasztok egyet", systemImage: "photo") { showLibrary = true }
            } label: {
                HStack(spacing: 6) {
                    NKGlyph("camera-ink", VK.fg.opacity(0.7), size: 14)
                    Text(busyPhoto ? "Feltöltöm…" : (r.hasImage ? "Fotó cseréje" : "Fotó hozzáadása")).nkFont(13.5, .medium).foregroundStyle(VK.fg.opacity(0.75))
                }
                .frame(minHeight: 40).contentShape(Rectangle())
            }
            .disabled(busyPhoto)
            if r.hasImage {
                Button("Fotó törlése") { askRemove = true }.nkFont(13.5).foregroundStyle(.etelSoft).buttonStyle(.plain).frame(minHeight: 40)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: the score

    /// The recipe's evaluation (mezo-r36n9.199): while it loads the fit ring + „számolom", on failure a retry, then the
    /// approved card — hero, today, the eight dimensions, the rank, the tips, the vote.
    @ViewBuilder
    private func score(_ r: Recipe) -> some View {
        switch breakdownState {
        case .loading:
            EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: "egy adagra") {
                HStack(spacing: 14) {
                    EtelScoreRing(points: etelPoints(r.fit), size: 64)
                    Text("Átnézem a hozzávalókat, számolom…").nkFont(13.5).foregroundStyle(.etelSoft)
                }
            }
        case .unavailable:
            EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: "egy adagra") {
                HStack(spacing: 14) {
                    EtelScoreRing(points: etelPoints(r.fit), size: 64)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("A pontszám részleteit most nem érem el.").nkFont(13.5).foregroundStyle(.etelSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Button { breakdownState = .loading; Task { await loadExtras(r) } } label: {
                            Text("Újra").nkFont(13, .semibold).foregroundStyle(VK.fg).padding(.horizontal, 14).frame(height: 34)
                                .background(Capsule().stroke(VK.fg.opacity(0.4)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        case .ready:
            if let breakdown {
                RecipeScoreCard(recipe: r, breakdown: breakdown, day: store.day,
                                todayYmd: store.currentFood?.ymd(Date()) ?? "", recipes: store.recipes, logs: logs, vote: vote,
                                onVote: { setVote($0, r) },
                                onOpen: { openDim = $0 },
                                proseWriting: proseWriting,
                                proseLate: proseGaveUp && RecipeProsePoll.awaitingProse(breakdown),
                                proseChecking: proseChecking,
                                proseProblem: proseProblem,
                                onCheckProse: { Task { await checkProse(r) } })
            }
        }
    }

    /// The tapped dimension in full, in its own drawer over the blurred page.
    private func dimensionDrawer(_ e: DimensionEntry) -> some View {
        let b = breakdown?.breakdown
        let ex = dimensionExtremes(b?.dimensions ?? [])
        return ScoreDimensionDetail(entry: e, subject: .recipe, isWeak: e.id == ex.weakest, isStrong: e.id == ex.strongest,
                                    tips: (b?.improve ?? []).filter { $0.dimension == e.id }, note: e.dimension?.note,
                                    close: { openDim = nil })
    }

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

    // MARK: sensitivity

    @ViewBuilder private func sensitivity(_ r: Recipe) -> some View {
        let facts = etelAllergenFacts(r.allergens, profile: store.profile)
        let processed = recipeBadges(r, profile: store.profile).filter { $0.tone == .processed }
        if !facts.isEmpty || !processed.isEmpty {
            EtelSheetCard(label: "AMIRE FIGYELSZ") {
                if !facts.isEmpty { EtelAllergenRows(facts: facts) }
                if !processed.isEmpty { NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(processed) { EtelPill(badge: $0) } } }
                if facts.contains(where: { $0.state == .noData }) {
                    Text("A „nincs adat” nem azt jelenti, hogy nincs benne: a hozzávalókról nincs elég információ.")
                        .nkFont(12).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: sections

    private func amountText(_ i: RecipeIngredient) -> String {
        "\(i.amount == i.amount.rounded() ? "\(Int(i.amount))" : String(format: "%.1f", i.amount).replacingOccurrences(of: ".", with: ",")) \(i.unit)"
    }

    private func ingredients(_ r: Recipe) -> some View {
        EtelSheetCard(label: "HOZZÁVALÓK", trailing: "\(r.servings) adagra") {
            if r.ingredients.isEmpty {
                Text("Ehhez a recepthez nincs hozzávaló mentve.").nkFont(14).foregroundStyle(.etelSoft)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(r.ingredients.enumerated()), id: \.offset) { k, i in
                        if k > 0 { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) }
                        EtelIngredientRow(name: i.name, amount: amountText(i))
                    }
                }
            }
        }
    }

    private func steps(_ r: Recipe) -> some View {
        EtelSheetCard(label: "ELKÉSZÍTÉS", trailing: r.steps.isEmpty ? nil : "\(r.steps.count) lépés") {
            if r.steps.isEmpty {
                Text("Ehhez a recepthez nincs lépés mentve.").nkFont(14).foregroundStyle(.etelSoft)
            }
            ForEach(Array(r.steps.enumerated()), id: \.offset) { k, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(k + 1)").font(.custom(Lagy.outfitFamily, size: 13).weight(.semibold)).foregroundStyle(Hue.fuel.glow)
                        .frame(width: 26, height: 26).background(Circle().fill(Hue.fuel.glow.opacity(0.15)))
                    Text(step).nkFont(14.5).lineSpacing(3).foregroundStyle(VK.fg.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                }
            }
            if let url = r.sourceUrl {
                HStack(spacing: 8) {
                    NKGlyph("link-deep", VK.fg.opacity(0.55), size: 14)
                    Text(url).nkFont(12).foregroundStyle(.etelSoft).lineLimit(1).truncationMode(.middle)
                }
                .padding(.top, 4)
            }
        }
    }

    private var history: some View {
        EtelSheetCard(label: "EDDIG", trailing: logs.map { $0.isEmpty ? nil : "\($0.count) alkalom" } ?? nil) {
            if logsProblem {
                Text("Most nem látom, mikor etted.").nkFont(14).foregroundStyle(.etelSoft)
            } else if let logs {
                if logs.isEmpty { Text("Még nem ettél belőle.").nkFont(14).foregroundStyle(.etelSoft) }
                VStack(spacing: 0) {
                    ForEach(Array(logs.prefix(6).enumerated()), id: \.element.id) { k, l in
                        if k > 0 { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) }
                        HStack(spacing: 10) {
                            Text(recipeLogLine(l)).nkFont(14).foregroundStyle(VK.fg.opacity(0.85))
                            Spacer(minLength: 6)
                            if let score = l.score { EtelScoreRing(points: Int((score * 100).rounded()), size: 30) }
                        }
                        .padding(.vertical, 8)
                    }
                }
            } else {
                Text("Betöltöm…").nkFont(14).foregroundStyle(.etelSoft).redacted(reason: .placeholder)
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

/// Badges (or any small views) flowing onto as many lines as they need.
struct FlowRow<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        // two columns of intrinsic size is enough for a row of badges; LazyVGrid adaptive keeps them from being cut
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) { content }
    }
}
