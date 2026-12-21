import SwiftUI
import BoopCore
import BoopDesign

/// **The three lists a meal can come from without describing it** (a recipe, a shelf food, a usual meal), in the canon's
/// long list (row 12, `PEtelSearchPage`): the search in a well and the chips as one head, then the rows on one tray,
/// each with Atlas's score first where it has one, the name, its values in one line and a round „+". The round back
/// returns to the capture (or to the draft he was adding to). The filters and the lines are the old sheet's own.
struct PMealListPage: View {
    @Bindable var model: MealComposerModel
    @Binding var query: String
    @Binding var filter: String?
    @FocusState private var searching: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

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
        PMealPage(title: title, scene: scene, back: { model.adding ? model.cancelAdding() : model.show(.pick) },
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
                    tray(shown) { r in
                        row(r.name, score: etelPoints(r.fit), symbol: PMealDoorRow.recipe,
                            values: PMealMacroLine(kcal: r.macros.kcal / Double(max(r.servings, 1)), p: r.perServing.p, c: r.perServing.c, f: r.perServing.f),
                            spoken: "\(r.name), adagonként " + PMealMacroLine.spoken(kcal: r.macros.kcal / Double(max(r.servings, 1)), p: r.perServing.p, c: r.perServing.c, f: r.perServing.f)) {
                            Task { await model.useRecipe(r) }
                        }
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
                    tray(Array(shown.enumerated()).map { IndexedRow(index: $0.offset, row: $0.element) }) { p in
                        let basis = "\(Int(p.row.per ?? 0)) \(p.row.unit ?? "")"
                        row(p.row.name, score: nil, symbol: PMealDoorRow.pantry,
                            values: HStack(spacing: 4) {
                                PEtelMacroIcon(macro: .kcal, size: 17)
                                Text("\(huInt(Int((p.row.kcal ?? 0).rounded()))) kcal / \(basis)")
                                    .font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                            },
                            spoken: "\(p.row.name), \(huInt(Int((p.row.kcal ?? 0).rounded()))) kilokalória / \(basis)") {
                            model.use(DraftItem(pantry: p.row))
                        }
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
                tray(usuals) { u in
                    row(u.title, score: nil, symbol: PMealDoorRow.usual,
                        values: Text(etelSlotLabel(u.slot)).font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink2),
                        spoken: "\(u.title), \(usualMealLine(u))") {
                        Task { await model.chooseUsual(u) }
                    }
                }
            }
        } else { bones }
    }

    // MARK: Parts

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
                    .buttonStyle(.plain).accessibilityLabel("Keresés törlése")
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

    private func tray<Item: Identifiable, Row: View>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        PCTray {
            LazyVStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                    if i > 0 { PCRule(inset: 66) }
                    row(item)
                }
            }
        }
    }

    private func row<Values: View>(_ title: String, score: Int?, symbol: String, values: Values, spoken: String,
                                   action: @escaping () -> Void) -> some View {
        Button(action: action) {
            let seal = Group {
                if let score { PEtelScoreSeal(score: score, size: 40) } else { PCGlyphSeat(symbol, hue: .food, size: 40) }
            }
            let plus = Image(systemName: "plus").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(PC.ink)
                .frame(width: 36, height: 36).background { PCRaised(radius: 18) }
                .accessibilityHidden(true)
            let name = Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
            Group {
                if typeSize.isAccessibilitySize {
                    // the largest sizes: seal and „+" above, the name and its values the row's whole width
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { seal; Spacer(minLength: 8); plus }
                        name
                        values
                    }
                } else {
                    HStack(spacing: 12) {
                        seal
                        VStack(alignment: .leading, spacing: 5) { name.lineLimit(2); values }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        plus
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11).frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken + (score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Hozzáadom")
        .accessibilityAddTraits(.isButton)
    }

    private func empty(_ text: String) -> some View {
        PCWell {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var bones: some View {
        PCTray {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(0..<4, id: \.self) { _ in
                    HStack(spacing: 12) {
                        PCBone(width: 40, height: 40, radius: 20)
                        VStack(alignment: .leading, spacing: 8) { PCBone(width: 170); PCBone(width: 110, height: 10) }
                    }
                }
            }
            .padding(16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés folyamatban")
    }
}
