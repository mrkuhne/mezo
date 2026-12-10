import SwiftUI
import BoopCore
import BoopDesign

/// One Kaja goal line of the „Célok és korlátok" step.
struct RTGoalLine: Identifiable {
    let key: String, name: String, unit: String, source: String, why: String
    let step: Double, max: Double, limit: Bool
    var id: String { key }

    static let all: [RTGoalLine] = [
        RTGoalLine(key: "fiber", name: "Rost", unit: "g", source: "EFSA", why: "legalább ennyi: emésztés, jóllakottság", step: 1, max: 60, limit: false),
        RTGoalLine(key: "calcium", name: "Kalcium", unit: "mg", source: "EFSA", why: "csontok; a korodra szóló ajánlás", step: 50, max: 1500, limit: false),
        RTGoalLine(key: "iron", name: "Vas", unit: "mg", source: "EFSA", why: "a nemedre és a korodra szóló ajánlás", step: 1, max: 30, limit: false),
        RTGoalLine(key: "magnesium", name: "Magnézium", unit: "mg", source: "EFSA", why: "a nemedre szóló ajánlás", step: 25, max: 600, limit: false),
        RTGoalLine(key: "vitd", name: "D-vitamin", unit: "µg", source: "EFSA", why: "étellel ritkán jön össze, lásd a kiegészítőket", step: 5, max: 100, limit: false),
        RTGoalLine(key: "sugar", name: "Cukor", unit: "g", source: "WHO", why: "a kalóriád 10 %-a alatt", step: 2, max: 150, limit: true),
        RTGoalLine(key: "salt", name: "Só", unit: "g", source: "WHO", why: "vérnyomás: napi egy teáskanálnyi", step: 0.5, max: 10, limit: true),
        RTGoalLine(key: "satfat", name: "Telített zsír", unit: "g", source: "WHO", why: "a kalóriád 10 %-a alatt", step: 1, max: 60, limit: true)]
}

/// One recipe Boop wrote for a short meal, waiting for his keep or drop.
struct RTFillDraft: Identifiable, Equatable {
    let id = UUID()
    let kind: Int
    let draft: WorkshopDraft
}

enum RTFillState: Equatable { case idle, running, done, failed }

/// What a supplement says on screen; the numbers live in `RutinSupplementKind`.
struct RTSuppText {
    let name: String, what: String, evidence: String, source: String
    static let all: [String: RTSuppText] = [
        "creatine": RTSuppText(name: "Kreatin", what: "erő és izomtömeg",
                               evidence: "Napi 3–5 g elég: 3–4 hét alatt telíti az izmot. A napi 20 g-os feltöltés ugyanoda visz, csak 5–7 nap alatt; utána vissza 3–5 g-ra.", source: "ISSN állásfoglalás, 2017"),
        "vitd": RTSuppText(name: "D-vitamin", what: "csont, izom, immunrendszer",
                           evidence: "Ősztől tavaszig a nap itt nem elég hozzá, étellel pedig ritkán jön össze a napi 15 µg. 100 µg a biztonságos felső határ.", source: "EFSA"),
        "omega3": RTSuppText(name: "Omega-3 (EPA + DHA)", what: "szív és érrendszer",
                             evidence: "Napi 250 mg kell. Ha hetente kétszer eszel zsíros halat, étellel megvan; akkor kapcsold ki.", source: "EFSA"),
        "caffeine": RTSuppText(name: "Koffein", what: "teljesítmény edzés előtt",
                               evidence: "Testsúlykilónként 3–6 mg, edzés előtt 45–60 perccel. Egyszerre legfeljebb 200 mg, naponta 400 mg; délután 3 után rontja az alvást.", source: "ISSN 2021 · EFSA")]
}

extension RTModel {
    static let sensitivityNames = ["milk": "Laktóz / tej", "gluten": "Glutén", "nuts": "Diófélék", "eggs": "Tojás", "fish": "Hal",
                                   "soybeans": "Szója", "peanuts": "Földimogyoró", "sesame": "Szezám"]

    // MARK: Loading

    /// The food side of the wizard. A review launch (no client) gets invented content so every step can be seen.
    func loadFood() async {
        guard let food else {
            if goals.isEmpty { goals = Self.demoGoals; recipes = Self.demoRecipes; foodNet = .live }
            return
        }
        foodNet = goals.isEmpty ? .loading : foodNet
        do {
            let now = clock()
            async let s = food.sensitivity()
            async let day = food.kajaDay(on: now, week: false)
            async let r = food.recipes()
            let (profile, kaja, list) = try await (s, day, r)
            sensitivity = profile; goals = kaja.goals; recipes = list; foodNet = .live
            if draft.seasonId != nil, draft.macroStyle == nil, let diet = try? await food.dietSettings() { seedStyle(from: diet) }
            // his real meals per day, until he changes it here (final review I1)
            if !draft.mealsTouched, let set = try? await food.fuelSettings(), set.mealsPerDay != draft.meals {
                draft.meals = set.mealsPerDay; draft.mealTimes = bestMeals(set.mealsPerDay)
            }
        } catch {
            foodNet = (error as? FoodFetchError) == .offline ? .offline : .failed
        }
    }

    func reloadRecipes() async {
        guard let food, let list = try? await food.recipes() else { return }
        recipes = list
    }

    // MARK: Sensitivities

    /// The ticked chips: his own choice once he touched them, otherwise what the server has.
    var excluded: Set<String> {
        get { Set(draft.excluded ?? (sensitivity?.items.map { $0.key.lowercased() }.filter(RutinFood.offered.contains) ?? [])) }
        set { draft.excluded = RutinFood.offered.filter(newValue.contains) }
    }
    /// Sensitivities he has that the wizard does not list (kept as they are).
    var otherSensitivities: [String] {
        (sensitivity?.items ?? []).map(\.key).filter { !RutinFood.offered.contains($0.lowercased()) }
    }
    var sensitivityToWrite: RutinSensitivity? {
        // only over a profile that loaded: a write replaces the whole profile (allergies, notes, the processed-food rule)
        guard let chosen = draft.excluded, sensitivity != nil else { return nil }
        let now = sensitivity.map { p in
            RutinSensitivity(items: p.items.map { .init(key: $0.key, level: $0.level.rawValue, note: $0.note) },
                             novaRule: .init(enabled: p.novaRule.enabled, maxLevel: p.novaRule.maxLevel))
        }
        return RutinFood.sensitivity(current: now, excluded: chosen)
    }

    // MARK: Goals and limits

    func goal(_ key: String) -> KajaGoal? { goals.first { $0.key == key } }
    var goalLines: [RTGoalLine] { RTGoalLine.all.filter { goal($0.key) != nil } }
    func goalValue(_ key: String) -> Double { draft.goalOverrides[key] ?? goal(key)?.target ?? 0 }
    func goalReference(_ key: String) -> Double { goal(key)?.autoTarget ?? 0 }
    func setGoal(_ key: String, _ value: Double) { draft.goalOverrides[key] = value }
    var goalsChanged: Int { goalLines.filter { abs(goalValue($0.key) - goalReference($0.key)) > 0.0001 }.count }
    func resetGoals() { for l in goalLines { draft.goalOverrides[l.key] = goalReference(l.key) } }
    var overridesToWrite: [RutinGoalOverride] {
        RutinFood.overrides(values: draft.goalOverrides,
                            reference: Dictionary(uniqueKeysWithValues: goals.map { ($0.key, $0.autoTarget) }),
                            own: Set(goals.filter(\.own).map(\.key)))
    }
    /// „férfi · 36 év" from the body profile; empty when unknown.
    var whoLine: String {
        guard let p = profile else { return "" }
        var parts: [String] = []
        if let s = p.sex { parts.append(s == "F" ? "nő" : "férfi") }
        if let b = p.birthDate, let y = Int(b.prefix(4)), let m = Int(b.dropFirst(5).prefix(2)), let day = Int(b.suffix(2)) {
            let now = Calendar.current.dateComponents([.year, .month, .day], from: clock())
            let had = ((now.month ?? 0), (now.day ?? 0)) >= (m, day)
            parts.append("\((now.year ?? y) - y - (had ? 0 : 1)) év")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Supplements

    func supplement(_ key: String) -> RutinSupplement {
        if let s = draft.supplements.first(where: { $0.key == key }) { return s }
        let kind = RutinSupplementKind.all.first { $0.key == key }
        return RutinSupplement(key: key, on: kind?.defaultOn ?? false, gramsPerDay: kind?.standard)
    }
    func setSupplement(_ s: RutinSupplement) {
        if draft.supplements.isEmpty { draft.supplements = RutinSupplementKind.all.map { supplement($0.key) } }
        if let i = draft.supplements.firstIndex(where: { $0.key == s.key }) { draft.supplements[i] = s } else { draft.supplements.append(s) }
    }
    var activeSupplements: [RutinSupplementKind] { RutinSupplementKind.all.filter { supplement($0.key).on } }
    /// His own additions (name + free dose), marked as his.
    var ownSupplements: [RutinSupplement] { draft.supplements.filter { $0.key.hasPrefix("own:") } }

    // MARK: Recipes

    var pickedRecipes: [Recipe] { recipes.filter { draft.allowedRecipeIds.contains($0.id.uuidString.lowercased()) } }
    func isPicked(_ r: Recipe) -> Bool { draft.allowedRecipeIds.contains(r.id.uuidString.lowercased()) }
    func togglePick(_ r: Recipe) {
        let id = r.id.uuidString.lowercased()
        if let i = draft.allowedRecipeIds.firstIndex(of: id) { draft.allowedRecipeIds.remove(at: i) } else { draft.allowedRecipeIds.append(id) }
    }
    /// 1 reggeli · 2 ebéd · 3 vacsora · 4 nasi; 0 = anything.
    nonisolated static func mealKind(_ r: Recipe) -> Int {
        switch (r.slot ?? r.category).lowercased() {
        case "breakfast", "reggeli": 1
        case "lunch", "ebed", "ebéd", "main": 2
        case "dinner", "vacsora": 3
        case "snack", "nasi", "dessert": 4
        default: 0
        }
    }

    /// A first look at the week from the picked recipes: per day and meal the recipe that fits the slot, rotated so
    /// the same dish does not repeat on neighbouring days; nil where nothing fits. The server builds the real menu.
    func menuDraft(day: Int, meal: Int, shift: Int = 0) -> Recipe? {
        let kinds: [Int] = meals <= 3 ? [1, 2, 3] : meals == 4 ? [1, 2, 4, 3] : [1, 4, 2, 4, 3]
        let kind = meal < kinds.count ? kinds[meal] : 0
        let pool = pickedRecipes.filter { let k = Self.mealKind($0); return k == kind || (k == 0 && (kind == 2 || kind == 3)) }
        guard !pool.isEmpty else { return nil }
        return pool[(day + meal * 2 + shift) % pool.count]
    }

    /// A modify of a Rutin approved before the diet-style step opens on the style he has now (his diet settings),
    /// not on the recommendation; untouched, nothing is sent (final review I1, mezo-r36n9.339).
    func seedStyle(from s: DietSettings) {
        guard draft.seasonId != nil, draft.macroStyle == nil, draft.macroTouched != true else { return }
        draft.macroStyle = s.splitPreset
        draft.proteinGkgX10 = s.proteinGkgX10
        draft.fatPctX10 = s.splitPreset == "custom" ? s.fatPctX10 : nil
    }

    // MARK: Boop fills the missing recipes (mezo-r36n9.339)

    static let fillCap = 6, fillPerMeal = 2, enoughPerMeal = 2
    static let mealNames = [1: "reggeli", 2: "ebéd", 3: "vacsora", 4: "nasi"]

    /// The meal kinds his day has, in clock order.
    var mealKinds: [Int] { meals <= 3 ? [1, 2, 3] : [1, 2, 4, 3] }

    /// Whether a recipe suits the chosen style: its carbohydrate share of energy within 10 points of the style's; a
    /// low-carb style (under 15 %) wants at most a meal's share of the day's carbs + 5 g a serving — the planner's rule.
    func fitsStyle(_ r: Recipe) -> Bool {
        let g = styleGrams(macroStyle), dayKcal = max(4 * g.p + 4 * g.c + 9 * g.f, 1)
        guard r.macros.kcal > 0 else { return false }
        let stylePct = g.c * 400 / dayKcal, recipePct = r.macros.c * 400 / r.macros.kcal
        if stylePct < 15 { return r.macros.c <= g.c / Double(max(meals, 1)) + 5 }
        return abs(recipePct - stylePct) <= 10
    }

    /// Per meal kind: how many picked recipes fit the style (an any-meal recipe counts for lunch and dinner).
    var coverage: [(kind: Int, fitting: Int)] {
        let fitting = pickedRecipes.filter(fitsStyle)
        return mealKinds.map { kind in
            (kind, fitting.filter { let k = Self.mealKind($0); return k == kind || (k == 0 && (kind == 2 || kind == 3)) }.count)
        }
    }
    var shortMeals: [(kind: Int, fitting: Int)] { coverage.filter { $0.fitting < Self.enoughPerMeal } }

    /// Asks Boop for recipes where the style is short: up to two a meal, six in all, once per wizard visit.
    func fill() async {
        guard fillState == .idle, !shortMeals.isEmpty else { return }
        fillState = .running
        let g = styleGrams(macroStyle), n = Double(max(meals, 1))
        var asks: [(Int, String)] = []
        for m in shortMeals {
            for _ in 0..<min(Self.fillPerMeal, Self.enoughPerMeal - m.fitting) where asks.count < Self.fillCap {
                asks.append((m.kind, "Írj egy \(Self.mealNames[m.kind] ?? "étkezés") receptet „\(rtStyleName(macroStyle))” étrendhez. "
                    + "Egy adag nagyjából \(rtNum((4 * g.p + 4 * g.c + 9 * g.f) / n)) kcal: \(rtNum(g.p / n)) g fehérje, "
                    + "\(rtNum(g.c / n)) g szénhidrát, \(rtNum(g.f / n)) g zsír. Tartsd be a korlátozásaimat, és amit lehet, a kamrámból."
))
            }
        }
        var got: [RTFillDraft] = []
        for (kind, message) in asks {
            // each call is a fresh workshop turn: name the recipe already written for this meal so the next differs
            let before = got.last { $0.kind == kind }.map { " Legyen más, mint ez: \($0.draft.name)." } ?? ""
            if let d = try? await writeRecipe(message + before) { got.append(RTFillDraft(kind: kind, draft: d)) }
        }
        fillDrafts = got
        fillState = got.isEmpty ? .failed : .done
    }

    /// A kept draft, saved after his review: it joins the Rutin's recipes.
    func keepFilled(_ id: UUID, saved: Recipe) {
        fillDrafts.removeAll { $0.id == id }
        recipes.append(saved)
        if !isPicked(saved) { togglePick(saved) }
    }
    func dropFilled(_ id: UUID) { fillDrafts.removeAll { $0.id == id } }

    // MARK: After the approve

    /// What follows a successful approve, best effort (a failure here never undoes the Rutin): the supplements go on
    /// his daily list, and the first week's menu is asked for.
    func afterApprove(_ done: RutinDraft) async {
        // Only when he went through the supplements step (modify mode and a skipped step leave his list alone), and
        // never a kind he already takes under his own name (final review C2).
        if let food, !done.supplements.isEmpty {
            let stack = (try? await food.protocol())?.items ?? []
            let onStack = Set(stack.map(\.pantryItemId))
            let takes = ((try? await food.pantry()) ?? [])
                .filter { $0.kind.lowercased() == "supplement" && $0.id.map(onStack.contains) == true }.map(\.name)
            for kind in RutinSupplementKind.all {
                let s = done.supplements.first { $0.key == kind.key } ?? RutinSupplement(key: kind.key, on: kind.defaultOn, gramsPerDay: kind.standard)
                guard s.on, let text = RTSuppText.all[kind.key], !RutinFood.alreadyTakes(kind.key, names: takes) else { continue }
                let doses = SupplementDosing.doses(gramsPerDay: s.gramsPerDay ?? kind.standard, cap: kind.cap)
                guard let each = doses.first else { continue }
                let dose = RutinSupplementKind.doseText(each, unit: kind.unit)
                let shelf = try? await food.pantry(query: text.name)
                let have = shelf?.first { $0.kind.lowercased() == "supplement" && $0.name.caseInsensitiveCompare(text.name) == .orderedSame }?.id
                if let have, stack.contains(where: { $0.pantryItemId == have }) { continue }       // already on his list
                var made = have
                if made == nil { made = try? await food.createSupplement(name: text.name, dose: dose) }
                guard let id = made else { continue }
                // caffeine goes before training: the server's engine places it; the rest spread over the meals
                let slots: [String?] = kind.key == "caffeine" ? [nil] : SupplementDosing.slots(count: doses.count, meals: done.meals)
                for slot in slots { _ = try? await food.addProtocolItem(pantryItemId: id, slotKey: slot, dose: dose) }
            }
            for own in done.supplements where own.key.hasPrefix("own:") && own.on {
                let name = String(own.key.dropFirst(4))
                if takes.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) { continue }
                guard let id = try? await food.createSupplement(name: name, dose: own.dose) else { continue }
                _ = try? await food.addProtocolItem(pantryItemId: id, dose: own.dose)
            }
        }
        if let evad, !done.allowedRecipeIds.isEmpty {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
            var cal = Calendar(identifier: .iso8601); cal.timeZone = .current
            let start = done.startDate(today: clock(), calendar: .current)
            let monday = cal.dateInterval(of: .weekOfYear, for: start)?.start ?? start
            _ = try? await evad.generateMenu(weekStart: f.string(from: monday))
        }
    }

    // MARK: Invented content for a review launch

    static var demoGoals: [KajaGoal] {
        let rows = [("fiber", "g", 25.0, false), ("calcium", "mg", 950, false), ("iron", "mg", 11, false), ("magnesium", "mg", 350, false),
                    ("vitd", "µg", 15, false), ("sugar", "g", 66, true), ("salt", "g", 5, true), ("satfat", "g", 29, true)]
        let json = rows.map { #"{"key":"\#($0.0)","group":"\#($0.3 ? "LIMIT" : "TARGET")","unit":"\#($0.1)","target":\#($0.2),"autoTarget":\#($0.2),"own":false}"# }
        return (try? JSONDecoder().decode([KajaGoal].self, from: Data("[\(json.joined(separator: ","))]".utf8))) ?? []
    }
    static var demoRecipes: [Recipe] {
        [("Csirkés rizstál", "lunch", 620.0, 48.0), ("Zabkása áfonyával", "breakfast", 480, 32), ("Lazac édesburgonyával", "dinner", 690, 44),
         ("Túrós palacsinta", "breakfast", 520, 36), ("Marhás tészta", "lunch", 710, 46), ("Tojásrántotta pirítóssal", "breakfast", 450, 30),
         ("Pulykás wrap", "dinner", 560, 42), ("Görög joghurt mézzel", "snack", 280, 22)].enumerated().map { i, r in
            Recipe(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", i + 1))!, name: r.0, slot: r.1, category: "main", servings: 1,
                   macros: Macros(kcal: r.2, p: r.3, c: r.2 * 0.45 / 4, f: r.2 * 0.25 / 9))
        }
    }
}
