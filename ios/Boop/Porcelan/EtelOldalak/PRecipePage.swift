import SwiftUI
import UIKit
import BoopCore
import BoopDesign

// **The recipe page in Atlas · Porcelán** (row 14, `mezo-r36n9.421.45`). `RecipeDetailPage` shows this face, so the
// Étel room, the Kaja pages and the search all land here; the load, the background explanation's polling, the vote,
// the photo, the one-tap log and the meal sheet after it stay that page's own: nothing is forked.
//
// Sorted (`elso-valtozat.md` §2): in front the recipe itself — its photo, Atlas's score with its word and sentence, one
// serving's four values, the time and the servings — the one action „Megeszem 1 adagot", an allergen or sensitivity
// mark only when one asks for attention, and the score's dimensions as tiles (owner, 2026-12-22). Then one door each for
// the ingredients, the method and how it fits his day. The times he ate it sit behind the clock in the head; the photo's three actions behind the camera.

extension RecipeDetailPage {
    @ViewBuilder var porcelain: some View {
        if let recipe {
            PRecipePage(recipe: recipe, door: $recipeDoor, photo: store.large(.recipe(recipe.id)) ?? store.recipeImages[recipe.id],
                        profile: store.profile, breakdown: breakdown, state: breakdownState,
                        impact: recipeDayImpact(day: store.day, todayYmd: store.currentFood?.ymd(Date()) ?? "", serving: recipe.perServing),
                        rank: recipeRank(id: recipe.id, recipes: store.recipes),
                        logs: logs, logsProblem: logsProblem, vote: vote,
                        proseWriting: proseWriting, proseLate: proseGaveUp && RecipeProsePoll.awaitingProse(breakdown),
                        proseChecking: proseChecking, proseProblem: proseProblem, logging: logging, busyPhoto: busyPhoto,
                        onLog: { Task { await log(recipe) } },
                        onVote: { setVote($0, recipe) },
                        onRetry: { breakdownState = .loading; Task { await loadExtras(recipe) } },
                        onCheckProse: { Task { await checkProse(recipe) } },
                        onCamera: { showCamera = true }, onLibrary: { showLibrary = true }, onRemovePhoto: { askRemove = true },
                        onDimension: { openDim = $0 }, onClose: onClose)
                .task(id: recipe.id) { if recipe.hasImage, let food = store.currentFood { await store.loadLarge(.recipe(recipe.id), food: food) } }
                .sheet(item: Binding(get: { [d = openDim] in d }, set: { openDim = $0 })) { e in
                    let b = breakdown?.breakdown
                    let ex = dimensionExtremes(b?.dimensions ?? [])
                    PEODimensionSheet(entry: e, subject: .recipe, isWeak: e.id == ex.weakest, isStrong: e.id == ex.strongest,
                                      tips: (b?.improve ?? []).filter { $0.dimension == e.id }, note: e.dimension?.note, confidence: b?.confidence,
                                      close: { openDim = nil })
                        .pcSheetStyle([.large])
                }
                .mealPhotoLibrary(isPresented: $showLibrary) { data in
                    guard let data else { show("Ezt a képet nem tudom megnyitni"); return }
                    Task { await setPhoto(data, recipe) }
                }
                .fullScreenCover(isPresented: $showCamera) {
                    CameraPicker(onPick: { data in showCamera = false; Task { await setPhoto(data, recipe) } },
                                 onCancel: { showCamera = false }).ignoresSafeArea()
                }
                .confirmationDialog("Letöröljem a recept fotóját?", isPresented: $askRemove, titleVisibility: .visible) {
                    PCSystemButton("Törlöm a fotót", role: .destructive) { Task { show(await store.removeRecipeImage(recipe.id)) } }
                    PCSystemButton("Mégsem", role: .cancel) {}
                } message: { Text("A recept marad, csak a fotója törlődik.") }
                .onChange(of: recipeId, initial: true) { startExtras(recipe) }
                .nkToast($toast, action: moment.undo.action(for: toast)) { moment.undo.undo() }
                .mealMoment(moment)
                .onAppear {
                    moment.onToast = { toast = $0 }
                    moment.onClear = { if toast == $0 { toast = nil } }
                    moment.onRefresh = { onLogged() }
                    startExtras(recipe)
                    if proseWriting, proseTask == nil { followProse(recipe) }
                }
                .onDisappear {
                    // covered by one of its own pages: the recipe is still open, so nothing ends here
                    guard recipeDoor == nil else { return }
                    extrasTask?.cancel(); extrasTask = nil; extrasFor = nil
                    proseTask?.cancel(); proseTask = nil
                    moment.undo.commitAllNow()
                }
                .onChange(of: scenePhase) { _, phase in if phase == .background { moment.undo.commitAllNow() } }
                .onChange(of: proseWriting) { followProse(recipe) }
                #if DEBUG
                // stills: `-peoLog sheet|details` logs one serving; `details` then takes the moment sheet's „Részletek"
                .task {
                    guard let mode = UserDefaults.standard.string(forKey: "peoLog"), !PEOStill.logged else { return }
                    PEOStill.logged = true
                    try? await Task.sleep(for: .seconds(2))
                    await log(recipe)
                    guard mode == "details" else { return }
                    try? await Task.sleep(for: .seconds(2.5))
                    moment.openDetails()
                }
                #endif
        } else {
            PEtelBackPage(title: "Nincs meg ez a recept", onClose: onClose) {
                PEONote(text: "Úgy tűnik, már nincs a könyvtáradban.", symbol: "questionmark.circle")
            }
        }
    }

    /// Loads the evaluation, the times he ate it and his vote once per opening, whatever page of the recipe is shown.
    private func startExtras(_ r: Recipe) {
        guard extrasFor != r.id else { return }
        extrasFor = r.id
        extrasTask?.cancel()
        extrasTask = Task { await loadExtras(r) }
    }

    /// Waits for the explanation Atlas is still writing, or stops waiting.
    private func followProse(_ r: Recipe) {
        proseTask?.cancel()
        proseTask = proseWriting ? Task { await pollProse(r) } : nil
    }
}

struct PRecipePage: View {
    let recipe: Recipe
    /// Which of its own pages is open: the host keeps it, so it knows the recipe is only covered, not closed.
    @Binding var door: Door?
    let photo: UIImage?
    let profile: SensitivityProfile?
    let breakdown: RecipeBreakdown?
    let state: RecipeDetailPage.LoadState
    let impact: DayImpact?
    let rank: RecipeRank?
    let logs: [RecipeLog]?
    let logsProblem: Bool
    let vote: Bool?
    let proseWriting: Bool
    let proseLate: Bool
    let proseChecking: Bool
    let proseProblem: String?
    let logging: Bool
    let busyPhoto: Bool
    let onLog: () -> Void
    let onVote: (Bool?) -> Void
    let onRetry: () -> Void
    let onCheckProse: () -> Void
    let onCamera: () -> Void
    let onLibrary: () -> Void
    let onRemovePhoto: () -> Void
    let onDimension: (DimensionEntry) -> Void
    let onClose: () -> Void

    enum Door: Hashable { case ingredients, steps, fit, history }

    private var scored: MealBreakdown? { state == .ready ? breakdown?.breakdown : nil }
    private var points: Int? { scored.map { Int(($0.value * 100).rounded()) } ?? etelPoints(recipe.fit) }

    var body: some View {
        PEOPage(hasPhoto: photo != nil, onClose: onClose) {
            HStack(spacing: 8) {
                PCRoundButton("clock.arrow.circlepath", label: "Mikor etted", size: 40) { door = .history }
                    .accessibilityValue(PEO.historyLine(logs, problem: logsProblem) ?? "betöltöm")
                photoMenu
            }
        } content: {
            PEOLead(photo: photo, title: recipe.name, score: points, word: word, photoLabel: "A recept fotója",
                    scoreLabel: points.map { "A recept pontszáma \($0)" } ?? "A receptnek még nincs pontszáma") {
                sentence
            } foot: {
                facts
            }
            VStack(alignment: .leading, spacing: 12) {
                PCGroupHead("1 adag")
                PEOMacroTiles(macros: recipe.perServing, perServing: true)
            }
            PCPrimaryButton(logging ? "Rögzítem…" : "Megeszem 1 adagot", symbol: "fork.knife", action: onLog)
                .disabled(logging)
                .accessibilityHint("Rögzít egy adagot most")
                .padding(.top, -10)
            attention
            if let b = scored {
                PEOScoreTiles(entries: recipeBreakdownRows(b), extremes: dimensionExtremes(b.dimensions), subject: .recipe, onDimension: onDimension)
            }
            VStack(spacing: PC.gap) {
                PEODoor(symbol: "basket.fill", title: "Hozzávalók",
                        spoken: PEO.ingredientLine(recipe.ingredients.map(\.name)) ?? "Ehhez a recepthez nincs hozzávaló mentve.",
                        hint: "Megnyitja a hozzávalókat és az allergéneket") { door = .ingredients }
                PEODoor(symbol: "list.clipboard.fill", title: "Elkészítés",
                        spoken: PEO.stepsLine(steps: recipe.steps.count, time: recipeTimeText(recipe)) ?? "Ehhez a recepthez nincs lépés mentve.",
                        hint: "Megnyitja a lépéseket") { door = .steps }
                if scored != nil {
                    PEODoor(symbol: "target", title: "Illik a napodba?", spoken: nil,
                            hint: "Megnyitja a mai hatását, a helyét a receptjeid között és a tippeket") { door = .fit }
                }
            }
            PEOMenuSwitch(recipe: recipe)
        }
        .navigationDestination(item: $door) { d in
            Group {
                switch d {
                case .ingredients: PRecipeIngredientsPage(recipe: recipe, profile: profile) { door = nil }
                case .steps: PRecipeStepsPage(recipe: recipe) { door = nil }
                case .history: PRecipeHistoryPage(logs: logs, problem: logsProblem) { door = nil }
                case .fit:
                    if let b = scored {
                        PEtelBackPage(title: "Illik a napodba?", onClose: { door = nil }) {
                            PRecipeScoreExtras(breakdown: breakdown, scored: b, impact: impact, rank: rank,
                                               vote: vote, onVote: onVote)
                        }
                    }
                }
            }
            .vkPage()
        }
        #if DEBUG
        // stills: `-peoDoor ingredients|steps|fit|history` opens that page once the evaluation is in
        .task(id: state == .ready) {
            guard state == .ready, let d = UserDefaults.standard.string(forKey: "peoDoor"), !PEOStill.opened else { return }
            PEOStill.opened = true
            try? await Task.sleep(for: .milliseconds(700))
            door = ["ingredients": .ingredients, "steps": .steps, "fit": .fit, "history": .history][d]
        }
        #endif
    }

    /// The one word under the name: Atlas's verdict, or the state while there is none.
    private var word: String? {
        switch state {
        case .loading: "Átnézem a hozzávalókat, számolom…"
        case .unavailable: "A pontszám részleteit most nem érem el."
        case .ready: scored.map(recipeVerdict) ?? "Még nincs pontszáma."
        }
    }

    @ViewBuilder private var sentence: some View {
        switch state {
        case .loading: EmptyView()
        case .unavailable:
            PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: onRetry).fixedSize()
        case .ready:
            if let b = scored {
                if let summary = b.summary, !summary.isEmpty {
                    body(summary)
                } else if proseWriting {
                    PCWriting("Atlas írja a részletes magyarázatot", hue: .food)
                } else if proseLate {
                    VStack(alignment: .leading, spacing: 10) {
                        body("A magyarázat a szokásosnál lassabban készül.")
                        PCSecondaryButton(proseChecking ? "Megnézem…" : "Megnézem újra", action: onCheckProse)
                            .fixedSize().disabled(proseChecking)
                        if let proseProblem { body(proseProblem) }
                    }
                } else if let proseProblem {
                    body(proseProblem)
                }
            } else {
                body("Ehhez a recepthez még nincs pontszám: nincs benne kalória, amiből számolni lehetne.")
            }
        }
    }

    private func body(_ text: String) -> some View {
        Text(text).font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }

    /// The time, the servings and the kind of meal, each with its own icon, in one line.
    private var facts: some View {
        let time = recipeTimeText(recipe)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) { factItems(time) }
            VStack(alignment: .leading, spacing: 8) { factItems(time) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([time.map { "Elkészítés \($0)" }, "\(recipe.servings) adag", etelSlotLabel(recipe.category)]
            .compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder private func factItems(_ time: String?) -> some View {
        if let time { fact("clock", time) }
        fact("fork.knife", "\(recipe.servings) adag")
        Text(etelSlotLabel(recipe.category)).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            PCSymbol(symbol).font(.subheadline).foregroundStyle(PC.ink3)
            Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
        }
        .fixedSize()
    }

    /// An allergen he avoids or a processed level over his rule: in front, because it asks for attention.
    @ViewBuilder private var attention: some View {
        let marks = PEO.attention(recipeBadges(recipe, profile: profile))
        if !marks.isEmpty {
            PCWell(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(marks.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { PCRule(inset: 52) }
                        HStack(spacing: 12) {
                            Image(systemName: m.tone == .processed ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(m.tone == .stop ? PC.worse : PCHue.food.strong)
                                .frame(width: 24).accessibilityHidden(true)
                            Text(m.text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Amire figyelsz: " + marks.map(\.text).joined(separator: ", "))
        }
    }

    /// The photo's actions behind one round camera: take one, pick one, delete it (asked once more).
    private var photoMenu: some View {
        Menu {
            if PhotoCapture.cameraAvailable { PCSystemButton("Fotózok", systemImage: "camera", action: onCamera) }
            PCSystemButton("Kiválasztok egyet", systemImage: "photo", action: onLibrary)
            if recipe.hasImage { PCSystemButton("Fotó törlése", systemImage: "trash", role: .destructive, action: onRemovePhoto) }
        } label: {
            ZStack {
                PCRaised(radius: 20)
                if busyPhoto { ProgressView().controlSize(.small) }
                else { PCSymbol("camera.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(PC.ink) }
            }
            .frame(width: 40, height: 40)
            .contentShape(Circle())
        }
        .pcOpenTap()
        .disabled(busyPhoto)
        .accessibilityLabel(busyPhoto ? "Feltöltöm a fotót" : (recipe.hasImage ? "Fotó cseréje" : "Fotó hozzáadása"))
    }
}

/// „Menübe jöhet": the weekly menu may pick this recipe. The same rule and write as the old row (`EtelMenuToggleRow`):
/// hidden without a Rutin menu, a reason when it cannot, the store's problem under it.
struct PEOMenuSwitch: View {
    let recipe: Recipe
    @Environment(EvadStore.self) private var evad: EvadStore?

    var body: some View {
        let seasonId = evad?.overview?.season.id
        let t = etelMenuToggle(recipe, options: evad?.menu.recipeOptions, hasSeason: seasonId != nil, allowed: evad?.menu.allowedIds)
        switch t {
        case .hidden: EmptyView()
        case .blocked(let reason):
            PEONote(text: "Nem jöhet menübe: \(reason)", symbol: "calendar")
        case .on, .off:
            VStack(alignment: .leading, spacing: 6) {
                PCSwitchRow("Menübe jöhet", symbol: "calendar", hint: "A heti menü választhatja ezt a receptet", isOn: Binding(
                    get: { t == .on },
                    set: { new in
                        guard let seasonId else { return }
                        Task { await evad?.menu.setAllowed(etelMenuKey(recipe), on: new, seasonId: seasonId) }
                    }))
                if let p = evad?.menu.actionProblem {
                    Text(p).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// The ingredients for the whole recipe, then every allergen he watches with its state.
struct PRecipeIngredientsPage: View {
    let recipe: Recipe
    let profile: SensitivityProfile?
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PEtelBackPage(title: "Hozzávalók", onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(recipe.servings) adagra").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
                if recipe.ingredients.isEmpty {
                    PEONote(text: "Ehhez a recepthez nincs hozzávaló mentve.", symbol: "basket")
                } else {
                    PCTray {
                        ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { k, i in
                            if k > 0 { PCRule(inset: 16) }
                            PEOIngredientRow(name: i.name, amount: amount(i))
                        }
                    }
                }
            }
            allergens
            VStack(alignment: .leading, spacing: 12) {
                PCCalmCard("Feldolgozottság", icon: "leaf.fill", hue: .food, pressed: true, inset: true) { Text("NOVA \(recipe.nova): \(novaWords(recipe.nova))").font(PCFont.body).foregroundStyle(PC.ink) }
            }
        }
    }

    private func novaWords(_ n: Int) -> String {
        switch n { case 1: "alig feldolgozott"; case 2: "konyhai alapanyag"; case 3: "feldolgozott"; default: "ultra-feldolgozott" }
    }

    private func amount(_ i: RecipeIngredient) -> String {
        "\(i.amount == i.amount.rounded() ? "\(Int(i.amount))" : String(format: "%.1f", i.amount).replacingOccurrences(of: ".", with: ",")) \(i.unit)"
    }

    @ViewBuilder private var allergens: some View {
        let facts = etelAllergenFacts(recipe.allergens, profile: profile)
        let processed = recipeBadges(recipe, profile: profile).filter { $0.tone == .processed }
        if !facts.isEmpty || !processed.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PCCalmCard("Amire figyelsz", icon: "target", hue: .food, pressed: true) {
                    VStack(spacing: 0) {
                        ForEach(Array(facts.enumerated()), id: \.element.id) { k, f in
                            if k > 0 { PCRule(inset: 16) }
                            let layout = typeSize.isAccessibilitySize
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
                            layout {
                                Text(f.name).font(PCFont.body).foregroundStyle(f.state == .noData ? PC.ink2 : PC.ink)
                                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                                switch f.state {
                                case .contains: PCStatusPill("tartalmazza", hue: .load)
                                case .traces: PCStatusPill("nyomokban", hue: .food)
                                case .noData: PCStatusPill("nincs adat", hue: .neutral)
                                }
                            }
                            .padding(.horizontal, 16).padding(.vertical, 11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                        ForEach(processed) { b in
                            PCRule(inset: 16)
                            HStack { Text(b.text).font(PCFont.bodyStrong).foregroundStyle(PC.ink); Spacer() }
                                .padding(.horizontal, 16).padding(.vertical, 11)
                        }
                    }
                }
                if facts.contains(where: { $0.state == .noData }) {
                    Text("A „nincs adat” nem azt jelenti, hogy nincs benne: a hozzávalókról nincs elég információ.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                }
            }
        }
    }
}

/// The method: how long it takes, the numbered steps, where it came from.
struct PRecipeStepsPage: View {
    let recipe: Recipe
    let onClose: () -> Void

    var body: some View {
        PEtelBackPage(title: "Elkészítés", onClose: onClose) {
            if let prep = recipe.prepMins, let cook = recipe.cookMins, prep > 0, cook > 0 {
                Text("\(prep) perc előkészítés, \(cook) perc főzés").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
            } else if let time = recipeTimeText(recipe) {
                Text(time).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).padding(.horizontal, 4)
            }
            if recipe.steps.isEmpty {
                PEONote(text: "Ehhez a recepthez nincs lépés mentve.", symbol: "list.bullet")
            } else {
                PCTray {
                    ForEach(Array(recipe.steps.enumerated()), id: \.offset) { k, step in
                        if k > 0 { PCRule(inset: 58) }
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(k + 1)").font(PCFont.number(14, .semibold, relativeTo: .footnote)).foregroundStyle(PCHue.food.text)
                                .frame(width: 30, height: 30).background(Circle().fill(PCHue.food.soft))
                            Text(step).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(k + 1). lépés: \(step)")
                    }
                }
            }
            if let url = recipe.sourceUrl {
                HStack(spacing: 8) {
                    Image(systemName: "link").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    Text(url).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1).truncationMode(.middle)
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Forrás: \(url)")
            }
        }
    }
}

/// Every time he ate it, latest first, each with Atlas's score of that meal.
struct PRecipeHistoryPage: View {
    let logs: [RecipeLog]?
    let problem: Bool
    let onClose: () -> Void

    var body: some View {
        PEtelBackPage(title: "Mikor etted", onClose: onClose) {
            if problem {
                PEONote(text: "Most nem látom, mikor etted.", symbol: "exclamationmark.circle")
            } else if let logs {
                if logs.isEmpty {
                    PEONote(text: "Még nem ettél belőle.", symbol: "clock")
                } else {
                    PCTray {
                        ForEach(Array(logs.sorted { $0.loggedAt > $1.loggedAt }.enumerated()), id: \.element.id) { k, l in
                            if k > 0 { PCRule(inset: 16) }
                            HStack(spacing: 12) {
                                Text(recipeLogLine(l)).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 6)
                                PEtelScoreSeal(score: l.score.map { Int(($0 * 100).rounded()) }, size: 36)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(recipeLogLine(l) + (l.score.map { ", pontszám \(Int(($0 * 100).rounded()))" } ?? ""))
                        }
                    }
                }
            } else {
                PCWell { Text("Betöltöm…").font(PCFont.body).foregroundStyle(PC.ink2).redacted(reason: .placeholder) }
            }
        }
    }
}

/// The recipe's „Illik a napodba?" page: what it suits, what one serving would do to today, where it stands among his
/// recipes, how it could be better, and whether the explanation helped.
struct PRecipeScoreExtras: View {
    let breakdown: RecipeBreakdown?
    let scored: MealBreakdown
    let impact: DayImpact?
    let rank: RecipeRank?
    let vote: Bool?
    let onVote: (Bool?) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let fits = fitsLine {
            Text(fits).font(PCFont.bodyStrong).foregroundStyle(PCHue.food.text).padding(.horizontal, 4)
        }
        if let impact { today(impact) }
        if let rank { place(rank) }
        if !scored.improve.isEmpty { tips }
        if let summary = scored.summary, !summary.isEmpty { feedback }
    }

    /// „Ebédre jó, edzés után jó." from the server's keys.
    private var fitsLine: String? {
        guard let fits = breakdown?.fitsFor, !fits.isEmpty else { return nil }
        let line = fits.map(recipeFitLabel).joined(separator: ", ")
        return line.prefix(1).uppercased() + line.dropFirst() + "."
    }

    private func today(_ impact: DayImpact) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCCalmCard("Ha ma megennéd", icon: "sun.max.fill", hue: .food, pressed: true) {
                VStack(spacing: 0) {
                    ForEach(Array(impact.rows.enumerated()), id: \.element.key) { i, row in
                        if i > 0 { PCRule(inset: 16) }
                        dayRow(row)
                    }
                }
            }
            Text(impact.sentence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
    }

    private func dayRow(_ row: DayImpactRow) -> some View {
        let after = Int(row.after.rounded()), eaten = Int(row.eaten.rounded())
        let over = row.target.map { row.after > $0 } ?? false
        let scale = row.target ?? max(row.after, 1)
        let unit = row.key == .kcal ? "kcal" : "g"
        let hue: PCHue = switch row.key { case .protein: .protein; case .carbs: .carbs; case .fat: .fat; case .kcal: .food }
        return VStack(alignment: .leading, spacing: 7) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                PEtelMacroIcon(macro: row.key, size: 18)
                Text("eddig \(eaten) \(unit)").font(PCFont.footnote).foregroundStyle(PC.ink2)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
                if over, let t = row.target { PCStatusPill("\(after - Int(t.rounded())) \(unit) felett", hue: .load) }
                Text(row.target.map { "\(after) / \(Int($0.rounded())) \(unit)" } ?? "\(after) \(unit)")
                    .font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(over ? PC.worseText : PC.ink)
            }
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.shade(0.08))
                    Capsule().fill(hue.soft).frame(width: w * min(1, row.after / scale))
                    Capsule().fill(hue.strong).frame(width: w * min(1, row.eaten / scale))
                }
            }
            .frame(height: 8)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(row))
    }

    /// What VoiceOver says for one bar of „Ha ma megennéd" (the old card's words).
    static func spoken(_ row: DayImpactRow) -> String {
        let after = Int(row.after.rounded()), eaten = Int(row.eaten.rounded())
        let unit = row.key == .kcal ? "kcal" : "g"
        let name: String = switch row.key { case .kcal: "energia"; case .protein: "fehérje"; case .carbs: "szénhidrát"; case .fat: "zsír" }
        guard let t = row.target else { return "\(name): eddig \(eaten), ezzel \(after)" }
        let target = Int(t.rounded())
        return row.after > t ? "\(name): eddig \(eaten), ezzel \(after), \(after - target) \(unit) a cél felett"
                             : "\(name): eddig \(eaten), ezzel \(after), a cél \(target)"
    }

    private func place(_ rank: RecipeRank) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCCalmCard("A receptjeid között", icon: "medal.fill", hue: .food, pressed: true, inset: true) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(PEO.rankLine(position: rank.position, of: rank.of)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    if let s = rank.standout {
                        Text("\(["Fehérjében", "Szénhidrátban", "Zsírban"][[DayMacro.protein, .carbs, .fat].firstIndex(of: s.macro) ?? 0]) \(hungarianArticle(s.position).lowercased()) \(s.position). egy adagra.")
                            .font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCCalmCard("Így lenne jobb", icon: "sparkles", hue: .food) {
                ForEach(Array(scored.improve.enumerated()), id: \.offset) { i, tip in
                    if i > 0 { PCRule(inset: 54) }
                    let lifts = tip.dimension.flatMap { id in scored.dimensions.first { $0.id == id }?.label }
                    HStack(alignment: .top, spacing: 12) {
                        PCSymbol("sparkle").font(.body).foregroundStyle(PCHue.food.strong).frame(width: 26).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tip.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            let more = [lifts, tip.impact.isEmpty ? nil : tip.impact].compactMap { $0 }
                            if !more.isEmpty {
                                Text(more.joined(separator: ", ")).font(PCFont.footnote).foregroundStyle(PCHue.food.text)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var feedback: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Text("Hasznos volt ez az értékelés?").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
            PCChip("Igen", selected: vote == true) { onVote(vote == true ? nil : true) }
            PCChip("Nem", selected: vote == false) { onVote(vote == false ? nil : false) }
        }
        .padding(.horizontal, 4)
    }
}
