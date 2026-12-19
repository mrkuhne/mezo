import Foundation
import BoopCore
import BoopDesign

/// The food search's results as data, shared by both looks (`KajaSearchPage`, `PEtelSearchPage`,
/// `mezo-r36n9.421.17`): which recipes, usual meals and pantry foods a mode, the filters and the typed text let
/// through, in that order, each with its line, its energy and protein, and what logging it starts.
enum KajaSearch {
    enum Mode: String, CaseIterable { case all = "Mind", recipes = "Receptek", usuals = "Szokásos", pantry = "Kamra" }
    enum Filter: String, CaseIterable { case starred = "Kedvencek", protein = "Magas fehérje", quick = "15 perc alatt", home = "Van itthon" }

    enum Kind { case recipe(Recipe), usual(UsualMeal), pantry(PantryRow) }

    struct Item: Identifiable {
        let id: String
        let title: String
        let sub: String
        /// What the „+" logs; nil = nothing to log (a pantry food without a serving).
        let start: MealStart?
        /// Energy and protein, drawn under the line.
        let macros: [(DayMacro, Double)]
        let kind: Kind
    }

    static func items(mode: Mode, filters: Set<Filter>, query: String,
                      recipes: [Recipe], usuals: [UsualMeal], pantry: [PantryRow]) -> [Item] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        func hit(_ s: String) -> Bool { q.isEmpty || s.lowercased().contains(q) }
        var out: [Item] = []
        if mode == .all || mode == .recipes, !filters.contains(.home) {
            for r in recipes where hit(r.name) {
                let s = Double(max(r.servings, 1))
                let p = r.macros.p / s, kcal = r.macros.kcal / s
                let mins = (r.prepMins ?? 0) + (r.cookMins ?? 0)
                if filters.contains(.starred) && !r.starred { continue }
                if filters.contains(.protein) && p < 25 { continue }
                if filters.contains(.quick) && (mins == 0 || mins > 15) { continue }
                var parts = ["recept"]
                if mins > 0 { parts.append("\(mins) perc") }
                parts.append("adagonként")
                var start = MealStart(entrance: .recipe); start.recipe = r
                out.append(Item(id: "r" + r.id.uuidString, title: r.name, sub: parts.joined(separator: " · "), start: start,
                                macros: [(.kcal, kcal), (.protein, p)], kind: .recipe(r)))
            }
        }
        if mode == .all || mode == .usuals, !filters.contains(.quick), !filters.contains(.home), !filters.contains(.starred) {
            for u in usuals where hit(u.title) {
                if filters.contains(.protein) { continue }
                var start = MealStart(entrance: .usual); start.usual = u
                out.append(Item(id: "u" + u.key, title: u.title, sub: "szokásos · \(u.count)×", start: start,
                                macros: u.kcal.map { [(.kcal, Double($0))] } ?? [], kind: .usual(u)))
            }
        }
        if mode == .all || mode == .pantry, !filters.contains(.quick), !filters.contains(.starred) {
            for p in pantry where hit(p.name) {
                if filters.contains(.home) && !p.onShelf { continue }
                if filters.contains(.protein) && (p.proteinG ?? 0) < 15 { continue }
                let basis = p.per.map { "\(Int($0)) \(p.unit ?? "g")" } ?? ""
                let facts: [(DayMacro, Double)] = [p.kcal.map { (DayMacro.kcal, $0) }, p.proteinG.map { (DayMacro.protein, $0) }].compactMap { $0 }
                let sub = (["kamra"] + (p.brand.map { [$0] } ?? []) + (basis.isEmpty || facts.isEmpty ? [] : [basis + "-onként"]))
                    .joined(separator: " · ")
                let start = p.servingFacts.map { MealStart(entrance: .serving, serving: $0) }
                out.append(Item(id: "p" + ((p.id ?? p.catalogId)?.uuidString ?? p.name), title: p.name, sub: sub, start: start,
                                macros: facts, kind: .pantry(p)))
            }
        }
        return out
    }

    /// What a result row says to VoiceOver: its name, its line and its numbers.
    static func spoken(_ item: Item) -> String {
        ([item.title, item.sub] + item.macros.map { "\(Int($0.1.rounded())) \($0.0.spokenUnit) \($0.0 == .kcal ? "" : $0.0.word)" })
            .joined(separator: ", ")
    }

    /// The one line under the list when it is empty.
    static func emptyLine(failed: Bool, query: String) -> String {
        failed ? "Most nem érem el a listákat. Húzd le, vagy próbáld újra később."
               : (query.isEmpty ? "Nincs találat ezekkel a szűrőkkel." : "Nincs találat erre: „\(query)”.")
    }
}

extension KajaSearch {
    /// Everything the search shows before anything is typed: recipes, usual meals and the pantry, read together. Only
    /// when all three fail is the list unreachable.
    struct Lists {
        var recipes: [Recipe] = []
        var usuals: [UsualMeal] = []
        var pantry: [PantryRow] = []
        var failed = false
    }

    static func load(_ food: FoodClient?) async -> Lists {
        guard let food else { return Lists(failed: true) }
        async let r = try? food.recipes()
        async let u = try? food.usuals()
        async let p = try? food.pantry()
        let (rr, uu, pp) = await (r, u, p)
        return Lists(recipes: rr ?? [], usuals: uu ?? [], pantry: pp ?? [], failed: rr == nil && uu == nil && pp == nil)
    }
}
