#if DEBUG
import Foundation
import UIKit
import BoopCore

// SPIKE (mezo-r36n9.229), throwaway: `-etelKartyak YES` (with `-etelMinta <folder>`) = an invented day that shows every
// kind of logged-meal card: short / long / missing title, one and several meals in a window, own photo / recipe photo /
// drawing, with and without points, a meal in the open window, a four-digit kcal, and a meal no window claims.
enum EtelMinta {
    static let on = UserDefaults.standard.bool(forKey: "etelKartyak")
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
        ] + real.meals.filter { $0.slot == "drink" }
        d.consumed = MacroSet(kcal: 0, p: 0, c: 0, f: 0, water: real.consumed.water)
        for m in d.meals {
            d.consumed.kcal += m.macros.kcal; d.consumed.p += m.macros.p; d.consumed.c += m.macros.c; d.consumed.f += m.macros.f
        }
        return d
    }

    static func plan(_ real: FuelPlan) -> FuelPlan {
        guard on else { return real }
        var p = real
        let logged: [String: [Int]] = ["Reggeli": [1], "Tízórai": [2, 3], "Ebéd": [4, 5, 6], "Uzsonna": [7]]
        p.windows = p.windows.map { w in
            var w = w
            if let ids = logged[w.label] { w.loggedMealIds = ids.map(id) }
            return w
        }
        return p
    }
}
#endif
