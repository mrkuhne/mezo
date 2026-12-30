import SwiftUI
import BoopCore
import BoopDesign

/// **His recipes in Porcelán** (row 14b, `mezo-r36n9.421.61`): the four ways a recipe comes in as the capture's doors,
/// then the search, the filters and one raised card per recipe with its picture, Atlas's score and the four values. The
/// lists, filters and states are today's (`EtelReceptek`'s own helpers); a card opens the recipe's page.
///
/// Sorted (`elso-valtozat.md` §2): in front the ways in, the search, the filters and the recipes. The time, the meal it
/// is for and „Menübe jöhet" sit on the recipe's own page (the last one also behind a long press on its card).
struct PRecipesPage: View {
    @Bindable var store: EtelStore
    @Binding var menuOnly: Bool
    let onImport: (RecipeImportModel.Mode) -> Void
    let onWorkshop: () -> Void
    let onCooked: () -> Void
    let onOpen: (Recipe) -> Void
    let onRetry: () -> Void
    let onClose: () -> Void

    @Environment(EvadStore.self) private var evad: EvadStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var slot: String?
    @State private var pinned = false
    @FocusState private var typing: Bool

    private var seasonId: String? { evad?.overview?.season.id }
    private var menuAllowed: Set<String> { evad?.menu.allowedIds ?? [] }

    var body: some View {
        PEtelBackPage(title: "Receptek", scene: typing || !query.isEmpty ? nil : "recept", onClose: onClose) {
            LazyVStack(alignment: .leading, spacing: PC.gap, pinnedViews: [.sectionHeaders]) {
                if !typing && query.isEmpty {
                    PRecipeWays(doors: doors).padding(.bottom, 6)
                }
                if !store.recipesLoaded || ReviewSwitch.holdLoading {
                    bones
                } else if let problem = shownProblem {
                    stopped(etelProblemLine(problem), again: onRetry)
                } else if store.recipes.isEmpty {
                    PCAtlasNote(text: "Még nincs mentett recepted. Hozz be egyet egy linkkel vagy fotóval, vagy találjuk ki együtt.")
                } else {
                    Section { list } header: { controls }
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .task(id: seasonId) {
            // a direct open may come before the ring read the season; then the id changes and this runs again
            if seasonId == nil { await evad?.load() } else { await evad?.menu.loadRecipeOptions() }
        }
    }

    /// Why there is nothing to show (`-pRecipeState failed` shows it for a look).
    private var shownProblem: FoodFetchError? {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pRecipeState") == "failed" { return .offline }
        #endif
        return store.recipes.isEmpty ? store.recipesProblem : nil
    }

    private var doors: [PMealDoor] {
        recipeEntrances.map { e in
            switch e.route {
            case .cooked: PMealDoor(symbol: "fork.knife", title: "Ezt főztem", label: "Ezt főztem: receptet írok abból, amit főztem", action: onCooked)
            case .link: PMealDoor(symbol: "doc.text.fill", title: "Linkből", label: "Recept linkből vagy szövegből") { onImport(.link) }
            case .photo: PMealDoor(symbol: PMealDoorRow.photo, title: "Fotóból", label: "Recept fotóból") { onImport(.photo) }
            case .workshop: PMealDoor(symbol: "wand.and.stars", title: "Kitaláljuk", label: "Receptműhely: Atlasszal kitalálunk egyet", action: onWorkshop)
            }
        }
    }

    // MARK: the recipes

    /// The menu filter answers only from a loaded menu set; without a running season there is nothing to filter by.
    private var filtering: Bool { menuOnly && seasonId != nil }

    @ViewBuilder private var list: some View {
        if filtering, evad?.menu.recipeOptions == nil {
            if let problem = evad?.menu.recipeOptionsProblem {
                stopped(planErrorText(problem)) { Task { await evad?.menu.loadRecipeOptions(force: true) } }
            } else { bones }
        } else { found }
    }

    @ViewBuilder private var found: some View {
        let base = filtering ? etelMenuFilter(store.recipes, allowed: menuAllowed) : store.recipes
        let shown = filterRecipes(base, query: query).filter { slot == nil || $0.category == slot }
        if let problem = evad?.menu.actionProblem, seasonId != nil {
            Text(pRecipeText(problem)).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        if shown.isEmpty {
            Text(filtering && query.isEmpty && slot == nil
                 ? "Még egy recept sincs a menüben. Nyiss meg egyet, és kapcsold be a „Menübe jöhet”-et."
                 : "Ilyen receptet nem találok.")
                .font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity).padding(.top, 24)
        }
        ForEach(shown) { r in
            PRecipeCard(recipe: r, image: store.recipeImages[r.id], badges: recipeBadges(r, profile: store.profile)) { onOpen(r) }
                .pcWide()   // the long-press preview cuts to this frame: it runs out with the card
                .modifier(PRecipeMenuPress(recipe: r))
        }
    }

    private func stopped(_ why: String, again: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PEONote(text: "Most nem érem el a receptjeidet. \(pRecipeText(why))")
            PCSecondaryButton("Újra", symbol: "arrow.clockwise", action: again)
        }
    }

    private var bones: some View {
        ForEach(0..<5, id: \.self) { _ in
            PCTile(padding: 14, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) { PCBone(width: 64, height: 64, radius: 18); PCBone(width: 160); Spacer(minLength: 0) }
                    PCBone(height: 36, radius: 12)
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Betöltöm a receptjeidet")
    }

    // MARK: the pinned search and filters

    private var controls: some View {
        let slots = recipeSlots(store.recipes)
        return VStack(alignment: .leading, spacing: 10) {
            PRecipeSearchField(query: $query, prompt: "Recept neve", label: "Keresés a receptek között", typing: $typing)
            if seasonId != nil || slots.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        if seasonId != nil { PCChip("Menübe jöhet", selected: menuOnly) { menuOnly.toggle() } }
                        if slots.count > 1 {
                            ForEach(slots, id: \.key) { s in
                                PCChip(s.label, selected: slot == s.key) { slot = slot == s.key ? nil : s.key }
                            }
                        }
                    }
                    .padding(.horizontal, PC.margin).padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -PC.margin)
            }
        }
        .padding(.top, 4).padding(.bottom, 8)
        .background { PCHeadFloor().padding(.horizontal, -PC.margin).padding(.top, -80).opacity(pinned ? 1 : 0).allowsHitTesting(pinned) }
        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView(axis: .vertical)).minY < 2 } action: { pinned = $0 }
    }
}

/// The four ways a recipe comes in, in **one row** (icon over name), so the recipes themselves start on the first
/// screen on the smallest iPhone too. Two a row from the larger text sizes, one a row at the accessibility sizes.
struct PRecipeWays: View {
    let doors: [PMealDoor]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize > .xLarge { PMealDoorRow(doors: doors) } else {
            HStack(spacing: 10) {
                ForEach(doors) { door in
                    Button(action: door.action) {
                        VStack(spacing: 8) {
                            PCSymbol(door.symbol, size: 26).foregroundStyle(PCHue.food.text)
                                .frame(width: 46, height: 46).background(PCSeatDisc(fill: PCHue.food.soft, size: 46))
                            Text(door.title).font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .padding(.vertical, 12).padding(.horizontal, 4).frame(maxWidth: .infinity)
                        .background { PCRaised(radius: PC.tileRadius) }
                        .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                    }
                    .buttonStyle(PCPress())
                    .accessibilityLabel(door.label ?? door.title)
                }
            }
        }
    }
}

/// The pressed-in search well (as the Étel search page's).
struct PRecipeSearchField: View {
    @Binding var query: String
    let prompt: String
    let label: String
    var typing: FocusState<Bool>.Binding

    var body: some View {
        PCWell(padding: 0, radius: 22) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.body.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                TextField("", text: $query, prompt: Text(prompt).foregroundStyle(PC.ink3))
                    .foregroundStyle(PC.ink).tint(PC.action).submitLabel(.search).focused(typing).autocorrectionDisabled()
                    .accessibilityLabel(label)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").font(.body).foregroundStyle(PC.ink3)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(PCPress(tick: false)).accessibilityLabel("Törlés")
                }
            }
            .padding(.leading, 16).padding(.trailing, 4).frame(minHeight: 50)
        }
        .pcNarrow()   // a field is a control: it keeps the margin (`PCWide`)
    }
}

/// One recipe: its picture, its name, Atlas's score, one serving's four values, and only the marks that matter to him.
struct PRecipeCard: View {
    let recipe: Recipe
    let image: UIImage?
    let badges: [DraftBadge]
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let s = recipe.perServing, points = etelPoints(recipe.fit)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                if typeSize.isAccessibilitySize {
                    HStack { picture; Spacer(minLength: 8); seal(points) }
                    name
                } else {
                    HStack(spacing: 12) { picture; name.frame(maxWidth: .infinity, alignment: .leading); seal(points) }
                }
                PMealMacroTiles(kcal: s.kcal, p: s.p, c: s.c, f: s.f)
                if !badges.isEmpty { NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(badges) { PMealBadge(badge: $0) } } }
            }
            .padding(14)
            .pcCard(padding: 14) { PCRaised(radius: PC.tileRadius).contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)) }
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(recipe, badges: badges))
        .accessibilityHint("Megnyitja a receptet")
        .accessibilityAddTraits(.isButton)
    }

    static func spoken(_ r: Recipe, badges: [DraftBadge]) -> String {
        let s = r.perServing
        return ([r.name, etelPoints(r.fit).map { "\($0) pont" }, "egy adag " + PMealMacroTiles.spoken(kcal: s.kcal, p: s.p, c: s.c, f: s.f)]
            .compactMap { $0 } + badges.map(\.text)).joined(separator: ", ")
    }

    private var name: some View {
        Text(recipe.name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 3).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func seal(_ points: Int?) -> some View {
        if let points { PEtelScoreSeal(score: points, size: 46) }
    }

    @ViewBuilder private var picture: some View {
        if let image {
            Color.clear.frame(width: 64, height: 64).overlay { Image(uiImage: image).resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).accessibilityHidden(true)
        } else {
            Image("food-" + etelFoodArt(recipe.name, slot: recipe.category)).resizable().scaledToFit().padding(9).frame(width: 64, height: 64)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PCHue.food.soft)).accessibilityHidden(true)
        }
    }
}

/// „Menübe jöhet" without opening the recipe: a long press on its card (and a VoiceOver action). The same rule and write
/// as the recipe page's switch.
private struct PRecipeMenuPress: ViewModifier {
    let recipe: Recipe
    @Environment(EvadStore.self) private var evad: EvadStore?

    func body(content: Content) -> some View {
        let seasonId = evad?.overview?.season.id
        let t = etelMenuToggle(recipe, options: evad?.menu.recipeOptions, hasSeason: seasonId != nil, allowed: evad?.menu.allowedIds)
        if t == .on || t == .off, let seasonId {
            let title = t == .on ? "Kiveszem a menüből" : "Menübe jöhet"
            let flip = { _ = Task { await evad?.menu.setAllowed(etelMenuKey(recipe), on: t == .off, seasonId: seasonId) } }
            content
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                .contextMenu { Button(title, systemImage: "calendar", action: flip) }
                .accessibilityAction(named: title, flip)
        } else {
            content
        }
    }
}
