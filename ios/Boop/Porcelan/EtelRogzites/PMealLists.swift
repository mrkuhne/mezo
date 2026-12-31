import SwiftUI
import BoopCore
import BoopDesign

/// **The three lists a meal can come from without describing it** (a recipe, a shelf food, a usual meal), in the canon's
/// search head (row 12, `PEtelSearchPage`): the search in a well and the chips, then every food as its own card
/// (`PMealFoodCard`, owner 2026-12-22) with its picture or score, its name, its four values and a round „+". The round back
/// returns to the capture (or to the draft he was adding to). The filters and the lines are the old sheet's own.
struct PMealListPage: View {
    @Bindable var model: MealComposerModel
    @Binding var query: String
    @Binding var filter: String?
    @FocusState private var searching: Bool

    private var title: String {
        switch model.stage {
        case .recipes: "Melyik receptet?"
        case .pantry: "Mit a kamrából?"
        default: "Szokásos"
        }
    }
    private var scene: String {
        switch model.stage {
        case .recipes: "recept"
        case .pantry: "kamra"
        default: "etkezik"
        }
    }

    var body: some View {
        PMealStepPage(title: title, scene: scene, back: { model.adding ? model.cancelAdding() : model.show(.pick) },
                  figureShown: !searching) {
            if let problem = model.listProblem {
                PCWell {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(problem).font(PCFont.body).foregroundStyle(PC.ink2)
                        PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await model.loadLists() } }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                switch model.stage {
                case .recipes: recipes
                case .pantry: shelf
                default: usuals
                }
            }
        }
    }

    // MARK: Recipes

    @ViewBuilder private var recipes: some View {
        if let recipes = model.recipes {
            if recipes.isEmpty {
                empty("Még nincs mentett recepted.")
            } else {
                let slots = recipeSlots(recipes)
                search("Keresés a receptek között")
                if slots.count > 1 {
                    chips([(nil, "Mind · \(recipes.count)")] + slots.map { (Optional($0.key), "\($0.label) · \($0.count)") })
                }
                let shown = filterRecipes(recipes, query: query).filter { filter == nil || $0.category == filter }
                if shown.isEmpty { empty("Ilyen receptet nem találok.") }
                else {
                    cards(shown) { r in
                        let kcal = r.macros.kcal / Double(max(r.servings, 1)), per = r.perServing
                        let points = etelPoints(r.fit)
                        PMealFoodCard(name: r.name, tag: "1 adag", kcal: kcal, p: per.p, c: per.c, f: per.f,
                                      action: { Task { await model.useRecipe(r) } }) {
                            if let points { PEtelScoreSeal(score: points, size: 48) } else { PCGlyphSeat(PMealDoorRow.recipe, hue: .food, size: 48, centered: true) }
                        }
                        .modifier(Spoken("\(r.name), adagonként " + PMealMacroTiles.spoken(kcal: kcal, p: per.p, c: per.c, f: per.f)
                                         + (points.map { ", pontszám \($0)" } ?? "")))
                    }
                }
            }
        } else { bones }
    }

    // MARK: The shelf

    @ViewBuilder private var shelf: some View {
        if let shelf = model.shelf {
            let rows = shelf.filter { $0.kind == "food" && DraftItem(pantry: $0) != nil }
            if rows.isEmpty {
                empty("A kamrád még üres, vagy nincs benne étel.")
            } else {
                let categories = shelfCategories(rows)
                search("Keresés a kamrában")
                if categories.count > 1 {
                    chips([(nil, "Mind · \(rows.count)")] + categories.map { (Optional($0.key), "\($0.label) · \($0.count)") })
                }
                let shown = filterShelf(rows, query: query, category: filter)
                if shown.isEmpty { empty("Ilyet nem találok a kamrádban.") }
                else {
                    cards(Array(shown.enumerated()).map { IndexedRow(index: $0.offset, row: $0.element) }) { item in
                        let r = item.row, basis = "\(huNumber(r.per ?? 0)) \(r.unit ?? "")"
                        PMealFoodCard(name: r.name, tag: basis, kcal: r.kcal, p: r.proteinG, c: r.carbsG, f: r.fatG,
                                      action: { model.use(DraftItem(pantry: r)) }) { PMealGroupArt(category: r.category) }
                        .modifier(Spoken("\(r.name), \(basis): " + PMealMacroTiles.spoken(kcal: r.kcal, p: r.proteinG, c: r.carbsG, f: r.fatG)))
                    }
                }
            }
        } else { bones }
    }

    private struct IndexedRow: Identifiable { let index: Int; let row: PantryRow; var id: Int { index } }

    // MARK: Usual meals

    @ViewBuilder private var usuals: some View {
        if let usuals = model.usuals {
            if usuals.isEmpty {
                empty("Még nincs elég rögzített étkezésed ahhoz, hogy szokásosat mondjak — pár nap után itt lesznek.")
            } else {
                cards(usuals) { u in
                    let t = Self.total(u)
                    PMealFoodCard(name: u.title, tag: usualMealLine(u), kcal: t.kcal, p: t.p, c: t.c, f: t.f,
                                  action: { Task { await model.chooseUsual(u) } }) {
                        PCGlyphSeat(Self.slotSymbol(u.slot), hue: .food, size: 48, centered: true)
                    }
                    .modifier(Spoken("\(u.title), \(usualMealLine(u)), " + PMealMacroTiles.spoken(kcal: t.kcal, p: t.p, c: t.c, f: t.f)))
                }
            }
        } else { bones }
    }

    /// A usual meal's values, summed from its lines; no lines, no macros („–"), and the server's own energy stays.
    static func total(_ u: UsualMeal) -> (kcal: Double?, p: Double?, c: Double?, f: Double?) {
        guard !u.items.isEmpty else { return (u.kcal.map(Double.init), nil, nil, nil) }
        let sum = { (key: KeyPath<Macros, Double>) in u.items.reduce(0) { $0 + $1.contribution[keyPath: key] } }
        return (u.kcal.map(Double.init) ?? sum(\.kcal), sum(\.p), sum(\.c), sum(\.f))
    }

    /// The part of the day he eats it: sunrise, midday sun, moon; anything between is a leaf.
    static func slotSymbol(_ slot: String) -> String {
        switch slot {
        case "breakfast": "sunrise.fill"
        case "lunch": "sun.max.fill"
        case "dinner": "moon.fill"
        default: "leaf.fill"
        }
    }

    // MARK: Parts

    /// A card spoken as one button: what it is, its values, and what a tap does.
    private struct Spoken: ViewModifier {
        let text: String
        init(_ text: String) { self.text = text }
        func body(content: Content) -> some View {
            content.accessibilityElement(children: .ignore).accessibilityLabel(text)
                .accessibilityHint("Hozzáadom").accessibilityAddTraits(.isButton)
        }
    }

    private func search(_ prompt: String) -> some View {
        PCWell(padding: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.subheadline.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                TextField("", text: $query, prompt: Text(prompt).foregroundStyle(PC.ink3))
                    .font(PCFont.body).foregroundStyle(PC.ink).focused($searching)
                    .submitLabel(.search)
                    .accessibilityLabel(prompt)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(PC.ink3).frame(width: 44, height: 44)
                    }
                    .buttonStyle(PCPlain()).accessibilityLabel("Keresés törlése")
                }
            }
            .padding(.leading, 16).padding(.trailing, 4).frame(minHeight: 50)
        }
    }

    private func chips(_ items: [(String?, String)]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.1) { key, label in
                    PCChip(label, selected: filter == key) { filter = key }
                }
            }
        }
        .scrollClipDisabled()
    }

    private func cards<Item: Identifiable, Card: View>(_ items: [Item], @ViewBuilder card: @escaping (Item) -> Card) -> some View {
        LazyVStack(spacing: 14) { ForEach(items) { card($0) } }
    }

    private func empty(_ text: String) -> some View {
        PCWell {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var bones: some View {
        VStack(spacing: 14) {
            ForEach(0..<4, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        PCBone(width: 48, height: 48, radius: 24)
                        VStack(alignment: .leading, spacing: 8) { PCBone(width: 170); PCBone(width: 60, height: 10) }
                    }
                    HStack(spacing: 6) { ForEach(0..<4, id: \.self) { _ in PCBone(width: 70, height: 36, radius: 12) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background { PCRaised(radius: PC.tileRadius) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés folyamatban")
    }
}
