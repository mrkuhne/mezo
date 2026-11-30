#if DEBUG
import Foundation
import UIKit
import BoopCore

// SPIKE (mezo-r36n9.229), throwaway: `-etelKartyak YES` (with `-etelMinta <folder>`) = an invented day that shows every
// kind of logged-meal card: short / long / missing title, one and several meals in a window, own photo / recipe photo /
// drawing, with and without points, a meal in the open window, a four-digit kcal, and a meal no window claims.
//
// `-etelAllapot toltes|hiba|offline` = the day and the recipe list never arrive / the recipe list fails / neither can be
// reached. `-etelNehez YES` (with `-etelKartyak YES`) = the longest names, four-digit kcal and budgets, MOST, and the
// scores 5 · 25 · 50 · 75 · 100 on the orb icon. `-etelKihagyva YES` = one skipped window.
enum EtelMinta {
    static let on = UserDefaults.standard.bool(forKey: "etelKartyak")
    static let state = UserDefaults.standard.string(forKey: "etelAllapot") ?? ""
    static let hard = UserDefaults.standard.bool(forKey: "etelNehez")
    static let skipped = UserDefaults.standard.bool(forKey: "etelKihagyva")
    private static let folder = UserDefaults.standard.string(forKey: "etelMinta") ?? ""
    private static func id(_ n: Int) -> UUID { UUID(uuidString: "c3c3c3c3-0000-4000-8000-00000000000\(n)")! }
    /// The preview library's „Chiapuding" (its photo comes with the recipe list).
    private static let chia = UUID(uuidString: "a1a1a1a1-0000-4000-8000-000000000003")!

    static func photos() -> [UUID: UIImage] {
        guard on else { return [:] }
        return [id(1): "palacsinta", id(4): "csirke"].compactMapValues { UIImage(contentsOfFile: "\(folder)/\($0).jpg") }
    }

    static func day(_ real: FoodDay) -> FoodDay {
        guard on else { return real }
        func meal(_ n: Int, _ slot: String, _ h: Int, _ min: Int, _ title: String?, _ k: Double, _ p: Double, _ c: Double,
                  _ f: Double, _ score: Double?, _ items: [MealItem] = []) -> BoopCore.Meal {
            BoopCore.Meal(id: id(n), slot: slot, loggedAt: Calendar.current.date(bySettingHour: h, minute: min, second: 0, of: BoopClock.now())!,
                          mealDate: real.date, title: title, macros: Macros(kcal: k, p: p, c: c, f: f), score: score, items: items)
        }
        func item(_ name: String, recipe: UUID? = nil) -> MealItem {
            MealItem(name: name, source: recipe == nil ? "estimate" : "recipe", amount: 1, unit: "adag",
                     contribution: Macros(kcal: 100, p: 5, c: 10, f: 4), recipeId: recipe)
        }
        var d = real
        d.meals = [
            meal(1, "breakfast", 8, 10, "Zabpalacsinta gyümölccsel", 520, 31, 66, 14, 0.82),
            meal(2, "snack", 10, 20, "Chiapuding", 210, 12, 22, 9, 0.88, [item("Chiapuding", recipe: chia)]),
            meal(3, "snack", 10, 45, "Banán", 105, 1, 27, 0, nil),
            meal(4, "lunch", 12, 40, "Csirkemell brokkolival", 480, 46, 20, 22, 0.86),
            meal(5, "lunch", 12, 45, "Teljes kiőrlésű tortilla pulykával, avokádóval és joghurtos salátával", 1120, 102, 124, 38, 0.69),
            meal(6, "lunch", 13, 5, "Proteinszelet", 190, 20, 15, 6, nil),
            meal(7, "snack", 16, 15, nil, 265, 9, 28, 14, 0.91, [item("Alma"), item("Mandula"), item("Kefir")]),
            meal(8, "snack", 14, 30, "Étcsokoládé", 110, 2, 9, 8, 0.42),
        ]
        // The sample day stays just inside its budget, so the hero's numbers agree with the cards.
        d.targets.kcal = 3600
        if hard {
            let scores: [Double?] = [0.05, 0.25, 0.50, 0.75, 1, nil, 0.91, 0.42]
            for k in d.meals.indices {
                d.meals[k].score = scores[k]
                if k % 2 == 0 { d.meals[k].macros = Macros(kcal: 1488, p: 108, c: 188, f: 108) }
            }
            d.meals[0].title = "Csokoládés-mogyoróvajas zabpalacsinta erdei gyümölcsökkel és görög joghurttal"
            d.meals[6].title = "Fehérjeturmix-alapú mogyoróvajkrémes proteinpalacsinta"
        }
        d.meals += real.meals.filter { $0.slot == "drink" }
        d.consumed = MacroSet(kcal: 0, p: 0, c: 0, f: 0, water: real.consumed.water)
        for m in d.meals {
            d.consumed.kcal += m.macros.kcal; d.consumed.p += m.macros.p; d.consumed.c += m.macros.c; d.consumed.f += m.macros.f
        }
        return d
    }

    static func plan(_ real: FuelPlan) -> FuelPlan {
        guard on else { return real }
        var p = real
        p.remaining?.kcal = 325
        let logged: [String: [Int]] = ["Reggeli": [1], "Tízórai": [2, 3], "Ebéd": [4, 5, 6], "Uzsonna": [7]]
        p.windows = p.windows.map { w in
            var w = w
            if let ids = logged[w.label] { w.loggedMealIds = ids.map(id) }
            if hard, var b = w.budget { b.kcal += 1200; w.budget = b }
            if skipped, w.label == "Tízórai" || w.label == "Vacsora" { w.state = .skipped; w.loggedMealIds = []; w.suggestion = nil }
            return w
        }
        return p
    }

    // MARK: Round 2 (Kamra, Hét, the menu). `-etelHetMa 5` = the sample week seen on its sixth day;
    // `-etelHet ures|nincsmakro` = a week with nothing logged / without carbs and fat. `-etelAllapot` also covers the
    // shelf and the week; `-etelAllapot ures` = an empty shelf.
    static let weekDay = UserDefaults.standard.object(forKey: "etelHetMa").map { _ in UserDefaults.standard.integer(forKey: "etelHetMa") }
    private static let weekKind = UserDefaults.standard.string(forKey: "etelHet") ?? ""

    static func week(_ real: FuelWeek) -> FuelWeek {
        guard !folder.isEmpty else { return real }
        let macros: [(Double, Double, Double)] = [(142, 238, 72), (171, 301, 78), (158, 226, 92), (96, 290, 60), (176, 214, 86), (128, 262, 74), (24, 52, 12)]
        var w = real
        for k in w.days.indices where k < macros.count {
            if weekKind == "ures" { w.days[k].consumed = MacroSet(kcal: 0, p: 0, c: 0, f: 0, water: 0); continue }
            (w.days[k].consumed.p, w.days[k].consumed.c, w.days[k].consumed.f) = macros[k]
            if weekKind == "nincsmakro" { (w.days[k].consumed.c, w.days[k].consumed.f, w.days[k].consumed.p) = (0, 0, 0) }
            if let today = weekDay, k == today { w.days[k].consumed.kcal = 1380; (w.days[k].consumed.p, w.days[k].consumed.c, w.days[k].consumed.f) = (92, 148, 44) }
            if let today = weekDay, k > today { w.days[k].consumed.kcal = 0 }
        }
        return w
    }

    static func shelf(_ real: [PantryRow]) -> [PantryRow] {
        guard !folder.isEmpty else { return real }
        if state == "ures" { return [] }
        guard let model = real.first(where: { $0.category == "grains" }) else { return real }
        let more: [(String, String, Double, Double, Int)] = [
            ("Sárgarépa", "vegetables", 41, 0.9, 1), ("Alma", "fruits", 52, 0.3, 1), ("Mozzarella", "cheese", 250, 18, 3),
            ("Vörös lencse", "legumes", 352, 24, 1), ("Durumtészta", "pasta", 355, 12.5, 1), ("Teljes kiőrlésű kenyér", "bakery", 247, 9.4, 3),
            ("Mandula", "nuts_seeds", 579, 21, 1), ("Olívaolaj", "oils_fats", 884, 0, 2), ("Szénsavmentes kókuszvíz", "beverages", 19, 0.7, 1),
        ]
        return real + more.enumerated().map { k, m in
            var r = model
            r.id = UUID(uuidString: "d4d4d4d4-0000-4000-8000-00000000000\(k)"); r.catalogId = nil
            (r.name, r.category, r.kcal, r.proteinG, r.nova) = (m.0, m.1, m.2, m.3, m.4)
            return r
        }
    }

    static func menuPhoto(_ name: String) -> UIImage? {
        guard !folder.isEmpty else { return nil }
        let hit = ["Csirkemell sült": "csirke", "Lazac": "lazac"].first { name.hasPrefix($0.key) }
        return hit.flatMap { UIImage(contentsOfFile: "\(folder)/\($0.value).jpg") }
    }
}
#else
import BoopCore
enum EtelMinta {
    static func shelf(_ real: [PantryRow]) -> [PantryRow] { real }
    static func week(_ real: FuelWeek) -> FuelWeek { real }
}
#endif
