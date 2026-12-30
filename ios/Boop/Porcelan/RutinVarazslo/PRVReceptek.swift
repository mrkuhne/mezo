import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Étel: his recipes, the ones Atlas writes, and what is at home

/// A recipe he can put into his menu: which meal, its name, and what one serving holds; pressed in with a tick when picked.
struct PRVRecipeCard: View {
    let r: Recipe
    let picked: Bool
    let toggle: () -> Void

    static func meal(_ r: Recipe) -> (name: String, symbol: String) {
        switch RTModel.mealKind(r) {
        case 1: ("Reggeli", "sunrise.fill")
        case 2: ("Ebéd", "sun.max.fill")
        case 3: ("Vacsora", "moon.fill")
        case 4: ("Nasi", "leaf.fill")
        default: ("Bármikor", "fork.knife")
        }
    }

    var body: some View {
        let m = Self.meal(r), s = r.perServing
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PCGlyphSeat(m.symbol, hue: .food, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(m.name).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if picked { PRVTick() } else {
                        Circle().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 1.5).frame(width: 24, height: 24)
                    }
                }
                PRVRecipeValues(s: s)
            }
            .padding(14)
            .environment(\.pcSeatLift, !picked)
            .background { if picked { PCPressed(radius: PC.tileRadius) } else { PCRaised(radius: PC.tileRadius) } }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.name), \(m.name). Egy adag: \(PRVRecipeValues.spoken(s))")
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

/// The door to the workshop: Atlas writes a recipe, he reviews it, and only then is it saved and picked.
struct PRVWorkshopDoor: View {
    @Environment(RTModel.self) private var d
    let title: String
    let line: String
    let ask: String
    var enabled = true
    @State private var open = false
    var body: some View {
        PRVDoor(symbol: "sparkles", title: title, line: line, enabled: enabled && d.food != nil) { open = true }
            .sheet(isPresented: $open) {
                RecipeWorkshopSheet(food: d.food, profile: d.sensitivity, ask: ask) { saved in
                    Task {
                        await d.reloadRecipes()
                        if !d.isPicked(saved) { d.togglePick(saved) }
                    }
                    open = false
                }
            }
    }
}

/// A recipe's four values for one portion; one nobody has counted yet shows dashes, never zeros.
struct PRVRecipeValues: View {
    let s: Macros
    var body: some View {
        if s.kcal > 0 { PMealMacroTiles(kcal: s.kcal, p: s.p, c: s.c, f: s.f) } else { PMealMacroTiles(kcal: nil, p: nil, c: nil, f: nil) }
    }
    static func spoken(_ s: Macros) -> String {
        s.kcal > 0 ? PMealMacroTiles.spoken(kcal: s.kcal, p: s.p, c: s.c, f: s.f) : "még nincs kalóriája"
    }
}

/// 17 · „Miből álljon a heted?" His recipes to pick from; where the style is short, Atlas offers to write some.
struct PRVReceptek: View {
    @Environment(RTModel.self) private var d
    @State private var filter = 0

    var body: some View {
        let picked = d.pickedRecipes.count
        let shown = d.recipes.filter { filter == 0 || RTModel.mealKind($0) == filter }
        PRVStep(step: .receptek, title: "Miből álljon a heted?") {
            // an unreachable library is not an empty one: no count until it was read
            if !d.recipesUnreached { tally(picked) }
            if d.foodNet == .live, d.food != nil { PRVFill() }
            PRVWorkshopDoor(title: "Írj nekem új receptet", line: "A célodhoz és ahhoz, amit nem eszel",
                            ask: "Írj egy receptet, ami illik a napi célomhoz: \(rtNum(d.base)) kcal és \(rtNum(d.protein)) g fehérje naponta, \(d.meals) étkezésre elosztva.")
            if d.recipes.isEmpty {
                empty
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Array(["Mind", "Reggeli", "Ebéd", "Vacsora", "Nasi"].enumerated()), id: \.offset) { i, t in
                            PCChip(t, selected: filter == i) { filter = i }
                        }
                    }
                }
                .scrollIndicators(.hidden).scrollClipDisabled()
                if shown.isEmpty {
                    Text("Ebben a csoportban nincs recepted.").font(PCFont.body).foregroundStyle(PC.ink2)
                }
                LazyVStack(spacing: 10) {
                    ForEach(shown) { r in PRVRecipeCard(r: r, picked: d.isPicked(r)) { d.togglePick(r) } }
                }
                .sensoryFeedback(.selection, trigger: picked)
            }
        }
    }

    private func tally(_ picked: Int) -> some View {
        HStack(spacing: 10) {
            (Text("\(picked) recept").font(PCFont.number(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
             + Text(picked >= 8 ? "  bőven elég" : "  8 kell egy változatos héthez").font(PCFont.bodyStrong)
                .foregroundStyle(picked >= 8 ? PCHue.recovery.text : PCHue.food.text))
                .contentTransition(.numericText(value: Double(picked))).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var empty: some View {
        if d.recipesLoading {
            VStack(spacing: 10) { ForEach(0..<3, id: \.self) { _ in PCBone(height: 112, radius: PC.tileRadius) } }
                .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a receptjeidet")
        } else if d.foodNet == .live {
            Text("Még nincs recepted. Kérj egyet: a heti menüt a kiválasztott receptekből rakom össze. Később, a Rutin módosításánál is pótolhatod.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        } else {
            PRVUnreached(title: "A receptjeidet most nem érem el",
                         line: PRVLines.unreachedRecipes) { Task { await d.loadFood() } }
        }
    }
}

/// Atlas fills the meals the chosen style is short of: asked once, then each recipe is reviewed and kept, or dropped.
struct PRVFill: View {
    @Environment(RTModel.self) private var d
    @State private var reviewing: RTFillDraft?

    var body: some View {
        let short = d.shortMeals
        VStack(spacing: 10) {
            switch d.fillState {
            case .idle where !short.isEmpty:
                VStack(alignment: .leading, spacing: 12) {
                    Text("Kevés recepted illik ehhez: \(rtStyleName(d.macroStyle).lowercased())").font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    RTFlow(items: d.coverage.map { "\($0.kind)" }) { i in
                        let c = d.coverage[i]
                        PCStatusPill("\(RTModel.mealNames[c.kind] ?? "") \(c.fitting)", hue: c.fitting < RTModel.enoughPerMeal ? .load : .recovery)
                    }
                    PCSecondaryButton("Írj hozzá \(PRVLines.fillCount(short)) receptet") { Task { await d.fill() } }
                    Text("Előbb mindet átnézed, te döntöd el, melyik marad.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background { PCRaised(radius: PC.tileRadius, tint: .food) }
            case .running:
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Írom a recepteket. Közben nyugodtan válogass.").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(16).background { PCPressed(radius: PC.wellRadius) }
                .accessibilityElement(children: .combine)
            case .failed:
                PRVUnreached(title: "Most nem sikerült recepteket írnom", line: "A heti menühöz addig válassz a meglévő receptjeidből.") {
                    d.fillState = .idle
                    Task { await d.fill() }
                }
            default: EmptyView()
            }
            ForEach(d.fillDrafts) { card($0) }
        }
        .sheet(item: $reviewing) { f in
            PRVFillReview(food: d.food, profile: d.sensitivity, draft: f.draft) { saved in d.keepFilled(f.id, saved: saved); reviewing = nil }
                .pcSheetStyle([.large])
        }
    }

    private func card(_ f: RTFillDraft) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("sparkles", hue: .food, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.draft.name).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text("\((RTModel.mealNames[f.kind] ?? "").capitalized): \(f.draft.lines.prefix(4).map(\.name).joined(separator: ", "))")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(2)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons(f) }
                VStack(spacing: 8) { buttons(f) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background { PCRaised(radius: PC.tileRadius) }
    }
    @ViewBuilder private func buttons(_ f: RTFillDraft) -> some View {
        PCSecondaryButton("Átnézem") { reviewing = f }
        PCSecondaryButton("Elvetem", destructive: true) { d.dropFilled(f.id) }
    }
}

/// „Átnézem": the recipe Atlas wrote, on the Receptek area's own review. Closing keeps the draft on the page, so it asks
/// nothing; a save on its way finishes first.
struct PRVFillReview: View {
    @State private var model: RecipeImportModel
    let profile: SensitivityProfile?
    let onSaved: (Recipe) -> Void
    @Environment(\.dismiss) private var dismiss

    init(food: FoodClient?, profile: SensitivityProfile?, draft: WorkshopDraft, onSaved: @escaping (Recipe) -> Void) {
        _model = State(initialValue: RecipeImportModel(mode: .text, food: food, review: RecipeReview(workshop: draft), eyebrow: "ATLAS RECEPTJE"))
        self.profile = profile; self.onSaved = onSaved
    }

    var body: some View {
        PCSheetPage("Új recept", onClose: { if !model.saving { dismiss() } }) {
            PRecipeReview(model: model, profile: profile)
        } foot: {
            PRecipeReviewFoot(model: model, onSaved: onSaved)
        }
        .environment(\.pcSkin, .etel)
        .pRecipeTypingRoom()
        .interactiveDismissDisabled(model.saving)
        .reviewFoodForm(model, profile: profile)
    }
}

/// 18 · „Mi van otthon?" His pantry as chips; from two on Atlas can write a recipe from them.
struct PRVKamra: View {
    @Environment(RTModel.self) private var d
    @Environment(PRVMemo.self) private var memo

    var body: some View {
        PRVStep(step: .kamra, title: "Mi van otthon?") {
            if let items = memo.pantry {
                if items.isEmpty {
                    Text("Üres a kamrád. Az Étel oldal Kamra lapján felveheted, mi van otthon, és abból is írok receptet.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                } else {
                    let chosen = items.filter(memo.home.contains)
                    PRVNameChips(items: items.map { ($0, $0) }, on: { memo.home.contains($0) }) { n in
                        if memo.home.contains(n) { memo.home.remove(n) } else { memo.home.insert(n) }
                    }
                    PRVWorkshopDoor(title: chosen.count < 2 ? "Írj receptet ezekből" : "Írj receptet ebből a \(chosen.count) dologból",
                                    line: chosen.count < 2 ? "Jelölj ki legalább kettőt" : "Amit elmentesz, bekerül a menüdbe",
                                    ask: "Írj egy receptet főleg ezekből: \(chosen.joined(separator: ", ")).", enabled: chosen.count >= 2)
                }
            } else if memo.pantryFailed {
                PRVUnreached(title: "A kamrádat most nem érem el", line: "Továbbléphetsz, az Étel oldalon később is kérhetsz receptet.") { Task { await load() } }
            } else {
                VStack(spacing: 10) { ForEach(0..<3, id: \.self) { _ in PCBone(height: 40, radius: 20) } }
                    .accessibilityElement(children: .ignore).accessibilityLabel("Benézek a kamrádba")
            }
        }
        .task { if memo.pantry == nil { await load() } }
    }

    private func load() async {
        memo.pantryFailed = false
        do {
            var seen = Set<String>()
            let names = try await d.pantryNames().filter { seen.insert($0).inserted }
            memo.home = Set(names.prefix(4))
            memo.pantry = names
        } catch is CancellationError {
        } catch { memo.pantryFailed = true }
    }
}
