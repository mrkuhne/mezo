import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 28b · Étel, Alvás, Láncok (`mezo-r36n9.421.47`): what the new steps say, as pure values

/// What he set on a page but the Rutin does not store (the pantry chips, the menu preview's swaps): kept while the
/// wizard is open, so stepping back and forth loses nothing.
@MainActor @Observable
final class PRVMemo {
    /// The pantry as it was read; nil until the first good read.
    var pantry: [String]?
    var pantryFailed = false
    var home: Set<String> = []
    /// Day * 10 + meal: how many times he asked for another dish there.
    var swaps: [Int: Int] = [:]
}

/// One moment of a day on „Egy napod": from his own times only.
struct PRVMoment: Identifiable, Equatable {
    enum Kind: Equatable { case wake, meal, training, sport, bed }
    let kind: Kind
    /// Minutes after midnight.
    let at: Int
    var minutes: Int = 0
    let name: String
    var id: String { "\(kind)-\(at)" }
    var symbol: String {
        switch kind {
        case .wake: "sun.max.fill"
        case .meal: "fork.knife"
        case .training: "dumbbell.fill"
        case .sport: "figure.volleyball"
        case .bed: "moon.fill"
        }
    }
    var hue: PCHue {
        switch kind { case .wake, .bed: .lavender; case .meal: .food; case .training: .load; case .sport: .sky }
    }
}

enum PRVDayType: CaseIterable, Hashable {
    case gym, sport, rest
    var name: String { switch self { case .gym: "Edzésnap"; case .sport: "Sportnap"; case .rest: "Pihenőnap" } }
}

extension PRVLines {
    /// „7 ó 48 p" / „8 ó".
    static func hours(_ minutes: Int) -> String {
        minutes % 60 == 0 ? "\(minutes / 60)\u{00A0}ó" : "\(minutes / 60)\u{00A0}ó \(minutes % 60)\u{00A0}p"
    }
    /// A clock time moved by a step, round midnight.
    static func clock(_ minutes: Int, moved by: Int) -> Int { ((minutes + by) % 1440 + 1440) % 1440 }

    /// The energy split of a day: carbohydrate, protein, fat, together 1.
    static func split(p: Double, c: Double, f: Double) -> (c: Double, p: Double, f: Double) {
        let t = max(p * 4 + c * 4 + f * 9, 1)
        return (c * 4 / t, p * 4 / t, f * 9 / t)
    }

    /// The warning of a picked diet style; nil when there is nothing to warn of.
    static func styleWarning(_ key: String, picked: Bool, tight: Bool, intenseSport: Bool) -> String? {
        var l: [String] = []
        if picked, tight {
            l.append(key == "keto" ? "Ennyi kalóriából szűkös a keto: a zsír a legkisebb biztonságos mennyiségen marad."
                     : "Ennyi kalóriából szűk a szénhidrát: a fehérje és a zsír a legkisebb biztonságos mennyiségen van.")
        }
        if key == "keto", intenseSport { l.append("Az intenzív sportjaidhoz kevés lehet az üzemanyag.") }
        return l.isEmpty ? nil : l.joined(separator: " ")
    }

    /// How the menu's day stands against his target.
    static func menuWord(kcal: Double, target: Double, open: Int) -> (text: String, good: Bool) {
        if open > 0 { return ("\(open) hely még üres", false) }
        if abs(kcal - target) <= target * 0.1 { return ("kijön a nap", true) }
        return (kcal < target ? "kevesebb a célnál" : "több a célnál", false)
    }

    /// How many recipes Atlas would write for the short meals.
    @MainActor static func fillCount(_ short: [(kind: Int, fitting: Int)]) -> Int {
        min(RTModel.fillCap, short.reduce(0) { $0 + min(RTModel.fillPerMeal, max(0, RTModel.enoughPerMeal - $1.fitting)) })
    }

    /// Why that much sleep: the recommendation, or what his own number means against it.
    static let unreachedRecipes = "Továbbléphetsz: később, a Rutin módosításánál is választhatsz a heti menühöz."
    static func sleepWhy(diff: Int, sessions: Int) -> String {
        if diff < 0 { return "\(-diff) perccel kevesebb az ajánlottnál: lassabban regenerálódsz, és ezt a Regeneráció pontszámod is mutatja majd." }
        if diff > 0 { return "\(diff) perccel több az ajánlottnál. Ha belefér, csak jobb." }
        return sessions > 0 ? "Ezt ajánlom: heti \(sessions) alkalom mellett ennyi kell, hogy regenerálódj."
            : "Ezt ajánlom: ennyi kell, hogy kipihend magad."
    }

    /// „reggelihez": what a dose goes with, in a whole word.
    static func withMeal(_ name: String) -> String {
        let words = ["Reggeli": "reggelihez", "Tízórai": "tízóraihoz", "Ebéd": "ebédhez", "Uzsonna": "uzsonnához",
                     "Vacsora": "vacsorához", "Edzés előtti": "edzés előtt", "Késő esti": "késő este"]
        if let w = words[name] { return w }
        // „Reggeli 2": the second of the same name
        if let n = name.last, n.isNumber, let w = words[String(name.dropLast(2))] { return "\(n). \(w)" }
        return name.lowercased()
    }
    /// „Reggeli 2" of the shared meal plan as he would say it: „2. reggeli".
    static func shown(_ name: String) -> String {
        guard let n = name.last, n.isNumber, name.dropLast().hasSuffix(" ") else { return name }
        return "\(n). \(name.dropLast(2).lowercased())"
    }
    /// The doses of a supplement and the meal each goes with.
    static func doses(_ kind: RutinSupplementKind, amount: Double, meals: [String]) -> [(amount: String, at: String)] {
        let parts = SupplementDosing.doses(gramsPerDay: amount, cap: kind.cap)
        return parts.enumerated().map { i, p in
            (RutinSupplementKind.doseText(p, unit: kind.unit),
             kind.key == "caffeine" && i == 0 ? "edzés előtt" : kind.key != "caffeine" && i < meals.count ? withMeal(meals[i]) : "\(i + 1). adag")
        }
    }

    /// A day of his by its real times: waking, his meals, the session of that day type, going to bed.
    static func moments(_ type: PRVDayType, wake: Int, bed: Int, meals: [Int], session: (Int, Int)?, sport: (start: Int, minutes: Int, name: String)) -> [PRVMoment] {
        var l = [PRVMoment(kind: .wake, at: clock(wake, moved: 0), name: "Ébredés")]
        var seen: [String: Int] = [:]
        l += meals.sorted().map { t in
            let n = mealName(t); seen[n, default: 0] += 1
            return PRVMoment(kind: .meal, at: t, minutes: 30, name: shown(seen[n]! > 1 ? "\(n) \(seen[n]!)" : n))
        }
        if type == .gym, let s = session { l.append(PRVMoment(kind: .training, at: s.0, minutes: s.1 - s.0, name: "Edzés")) }
        if type == .sport { l.append(PRVMoment(kind: .sport, at: sport.start, minutes: sport.minutes, name: sport.name)) }
        l.append(PRVMoment(kind: .bed, at: clock(bed, moved: 0), name: "Lefekvés"))
        // a bedtime after midnight still closes the day
        let from = clock(wake, moved: 0)
        return l.sorted { clock($0.at, moved: -from) < clock($1.at, moved: -from) }
    }
    static func mealName(_ t: Int) -> String {
        t < 570 ? "Reggeli" : t < 690 ? "Tízórai" : t < 870 ? "Ebéd" : t < 1050 ? "Uzsonna" : t < 1260 ? "Vacsora" : "Késő esti"
    }
}

extension RTModel {
    // What a tap on the new pages writes, in one place so the approve test sends what the pages send.
    func stepProtein(_ by: Double) { customProtein = min(2.6, max(1.6, customProtein + by)) }
    func typeFat(_ text: String) { if let v = Double(text.filter(\.isNumber)) { customFat = min(45, max(0, v)) / 100 } }
    func stepSleep(_ by: Int) { sleepSet = min(570, max(360, sleep + by)) }
    func stepWake(_ by: Int) { wake = PRVLines.clock(wake, moved: by) }
    func switchSupplement(_ kind: RutinSupplementKind, on: Bool) {
        var s = supplement(kind.key); s.on = on; s.gramsPerDay = s.gramsPerDay ?? kind.standard; setSupplement(s)
    }
    func stepDose(_ kind: RutinSupplementKind, up: Bool) {
        var s = supplement(kind.key)
        s.gramsPerDay = min(kind.max, max(kind.min, (s.gramsPerDay ?? kind.standard) + (up ? kind.step : -kind.step))); setSupplement(s)
    }

    /// His meals on a day of that type, around what that day really holds and the waking and bedtime as they are now
    /// (the stored times are a training day's, from when he chose the number).
    func meals(on type: PRVDayType) -> [Int] {
        let busy = type == .gym ? session : type == .sport ? [(draft.sportStart, draft.sportStart + draft.sportMinutes)] : []
        return MealVerdict.best(count: meals, wake: wake, bed: PRVLines.clock(bed, moved: 0), sessions: busy)
    }

    /// His recipes are not read yet: neither empty nor unreachable.
    var recipesLoading: Bool { recipes.isEmpty && (foodNet == .idle || foodNet == .loading) }
    /// The library could not be read (no net or an error), which is not the same as having no recipe.
    var recipesUnreached: Bool { recipes.isEmpty && (foodNet == .offline || foodNet == .failed) }

    /// What is on his shelf at home, for „Kamra": the names only, supplements aside. A failed read throws, so it never
    /// passes for an empty pantry. A review launch gets invented food.
    func pantryNames() async throws -> [String] {
        guard let food else { return ["Csirkemell", "Bulgur", "Brokkoli", "Joghurt", "Tojás", "Rizs", "Paradicsom", "Zabpehely"] }
        return Array(try await food.pantry().filter { $0.onShelf && $0.kind.lowercased() != "supplement" }.map(\.name).prefix(24))
    }

    /// A tap on a new habit of „Láncaid": left out, or back in its place. Everything back = the proposal as it is.
    static func lancaidToggled(_ h: SzProposedHabit, choice: LancaidChoice?,
                               proposal: (morning: [SzProposedHabit], evening: [SzProposedHabit])) -> LancaidChoice {
        var m = proposal.morning, e = proposal.evening
        if case .edited(let em, let ee)? = choice { m = em; e = ee }
        func flip(_ l: [SzProposedHabit], _ all: [SzProposedHabit]) -> [SzProposedHabit] {
            guard all.contains(h) else { return l }
            return l.contains(h) ? l.filter { $0 != h } : all.filter { l.contains($0) || $0 == h }
        }
        m = flip(m, proposal.morning); e = flip(e, proposal.evening)
        return m == proposal.morning && e == proposal.evening ? .accept : .edited(morning: m, evening: e)
    }
}
