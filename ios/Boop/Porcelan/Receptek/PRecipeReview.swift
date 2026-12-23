import SwiftUI
import BoopCore
import BoopDesign

// **The review of a recipe before it is saved, in Porcelán** (row 14b, `mezo-r36n9.421.61`), for all four ways in and
// for any page that holds a `RecipeImportModel`: `PRecipeReview` is the content, `PRecipeReviewFoot` the save. Every
// decision and write is the model's, as in `ReviewBody`.
//
// Sorted (`elso-valtozat.md` §2): in front the name, the servings and the meal; then only the ingredients that ask
// something of him, a card each; then the ones that are fine, as quiet rows; an allergen when there is one. An
// ingredient's amount, its other choices, its food facts and taking it out are one tap away on its own sheet; the
// weight, the source and the method behind „Részletek".

struct PRecipeReview: View {
    @Bindable var model: RecipeImportModel
    var profile: SensitivityProfile? = nil
    @State private var opened: Opened?
    @State private var details = false
    /// What the ingredient's sheet asked for and may open the pantry form: it runs once that sheet is gone, so two sheets
    /// never swap in one tick.
    @State private var after: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    struct Opened: Identifiable, Equatable { let id: UUID; var picking = false }

    static let categories: [(key: String, label: String)] = [("breakfast", "Reggeli"), ("lunch", "Ebéd"), ("dinner", "Vacsora"), ("snack", "Nasi")]

    /// The rows that ask something of him: a doubt, a missing amount, a food he does not have.
    static func asking(_ l: ReviewLine) -> Bool { !l.removed && (l.awaitsConfirmation || !l.isMatched) }

    var body: some View {
        if let review = model.review {
            VStack(alignment: .leading, spacing: 18) {
                head(review)
                let asks = review.lines.filter(Self.asking), fine = review.lines.filter { !Self.asking($0) }
                if !asks.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        PCGroupHead("Ezeket nézd át")
                        ForEach(asks) { l in
                            PRecipeAskCard(line: l, model: model, badges: reviewLineBadges(l, profile: profile),
                                           onOpen: { opened = Opened(id: l.id) },
                                           onOther: { opened = Opened(id: l.id, picking: true) })
                                .transition(.opacity)
                        }
                        if review.confirmableCount > 1 {
                            PCSecondaryButton("Mind rendben", symbol: "checkmark") { model.confirmAll() }
                                .accessibilityHint("Minden megerősítésre váró hozzávalót jóváhagy")
                        }
                    }
                }
                if !fine.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        PCGroupHead(asks.isEmpty ? "Hozzávalók" : "Ezek rendben")
                        PCTray {
                            ForEach(Array(fine.enumerated()), id: \.element.id) { i, l in
                                if i > 0 { PCRule(inset: 16) }
                                PRecipeFineRow(line: l, badges: reviewLineBadges(l, profile: profile)) { opened = Opened(id: l.id) }
                            }
                        }
                    }
                }
                leftOut(review)
                allergens(review)
                PEODoor(symbol: "list.clipboard.fill", title: "Részletek", spoken: nil, hint: "A súly, a forrás és az elkészítés") { details = true }
            }
            .animation(reduceMotion ? nil : PCMotion.component, value: review.lines.map(Self.asking))
            .sheet(item: $opened, onDismiss: { let next = after; after = nil; next?() }) { o in
                PRecipeLineSheet(id: o.id, model: model, profile: profile, picking: o.picking,
                                 then: { after = $0; opened = nil }, onClose: { opened = nil })
                    .environment(\.pcSkin, .etel)
                    // a short page unless it searches or carries the food's facts
                    .pcSheetStyle(o.picking || model.added[o.id] != nil || typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
            }
            .sheet(isPresented: $details) {
                PRecipeDetails(review: review) { details = false }.environment(\.pcSkin, .etel).pcSheetStyle([.medium, .large])
            }
            #if DEBUG
            .task { await debugOpen() }
            #endif
        }
    }

    #if DEBUG
    /// The old review's hook, on the new sheet: `-etelReview other|added|facts|line`.
    private func debugOpen() async {
        guard let which = UserDefaults.standard.string(forKey: "etelReview"), let review = model.review else { return }
        try? await Task.sleep(for: .milliseconds(700))
        switch which {
        case "other": if let l = review.lines.first(where: \.awaitsConfirmation) { opened = Opened(id: l.id, picking: true) }
        case "line": if let l = review.lines.first(where: { !Self.asking($0) }) { opened = Opened(id: l.id) }
        case "details": details = true
        case "added", "facts":
            guard let id = review.lines.first(where: { !$0.isMatched })?.id else { return }
            await model.quickAdd(id)
            if which == "facts" { opened = Opened(id: id) }
        default: break
        }
    }
    #endif

    // MARK: name, servings, meal

    private func head(_ review: RecipeReview) -> some View {
        PCFieldTray {
            VStack(alignment: .leading, spacing: 3) {
                Text("A recept neve").font(PCFont.label).foregroundStyle(PC.ink3).accessibilityHidden(true)
                TextField("", text: Binding(get: { review.name }, set: { model.review?.name = $0 }), axis: .vertical)
                    .lineLimit(1...3).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink).tint(PC.action)
                    .accessibilityLabel("A recept neve")
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            PCRule()
            row("Adag") {
                PRecipeAmount(value: Double(review.servings), unit: "adag", step: 1, label: "Adagok száma", range: 1...12) { v in
                    model.review?.servings = min(12, max(1, Int(v.rounded())))
                }
            }
            PCRule()
            row("Étkezés") {
                Menu {
                    ForEach(Self.categories, id: \.key) { c in Button(c.label) { model.review?.category = c.key } }
                } label: {
                    HStack(spacing: 6) {
                        Text(Self.categories.first { $0.key == review.category }?.label ?? "Ebéd").font(PCFont.bodyStrong)
                        Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true)
                    }
                    .foregroundStyle(PC.actionText).padding(.horizontal, 14).frame(minHeight: 44)
                    .background { PCRaised(radius: 22) }
                }
                .accessibilityLabel("Étkezés típusa")
                .accessibilityValue(Self.categories.first { $0.key == review.category }?.label ?? "Ebéd")
            }
        }
    }

    private func row<C: View>(_ title: String, @ViewBuilder _ control: () -> C) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { Text(title).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(); Spacer(minLength: 6); control() }
            VStack(alignment: .leading, spacing: 8) { Text(title).font(PCFont.body).foregroundStyle(PC.ink2); control() }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18).padding(.vertical, 8)
    }

    // MARK: what stays out, allergens

    @ViewBuilder private func leftOut(_ review: RecipeReview) -> some View {
        if let warning = review.leftOutWarning {
            PCSwitchRow("Tudom, így is mentem", line: pRecipeText(warning), symbol: "cabinet.fill",
                        isOn: Binding(get: { review.leftOutAcknowledged }, set: { model.acknowledgeLeftOut($0) }))
        } else if let note = review.leftOutNote {
            PCSheetNote(pRecipeText(note))
        }
    }

    /// What contains something he watches is said on the ingredient itself (`reviewLineBadges`, the same rules); here
    /// only the ingredients with an unknown among his watched allergens, said out loud and never read as „free of".
    @ViewBuilder private func allergens(_ review: RecipeReview) -> some View {
        let silent = reviewNoDataLines(review, profile: profile)
        if !silent.isEmpty {
            PCSheetNote("Nincs teljes allergénadatom ezekről: \(silent.map(pRecipeName).joined(separator: ", ")).")
        }
    }
}

/// The save under the review: why it waits, the save, and where the way in offers it „és rögzítem mára".
struct PRecipeReviewFoot: View {
    @Bindable var model: RecipeImportModel
    let onSaved: (Recipe) -> Void
    var onSavedLog: ((Recipe) -> Void)? = nil

    var body: some View {
        if let review = model.review {
            VStack(spacing: 8) {
                if let why = Self.waits(review) {
                    Text(why).font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                }
                PCStepFoot("Mentem a receptjeim közé", busy: model.saving, disabled: !review.canSave,
                           problem: model.saveProblem.map(pRecipeText),
                           quiet: onSavedLog != nil && review.canSave ? "Mentem, és rögzítem mára" : nil,
                           onQuiet: onSavedLog.map { log in { save(log) } }) { save(onSaved) }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .background { PCSkin.etel.ground.padding(.horizontal, -PC.margin).padding(.top, -10).padding(.bottom, -60) }
        }
    }

    /// Why the save waits, in one short line: the rows that wait have their own cards above, and so has the left-out
    /// share; anything else says the model's own reason.
    static func waits(_ review: RecipeReview) -> String? {
        guard let blocker = review.saveBlocker else { return nil }
        let waiting = review.pendingConfirmation
        if !waiting.isEmpty {
            let more = waiting.count > 3 ? " és még \(waiting.count - 3)" : ""
            return "Átnézésre vár: " + waiting.prefix(3).map { pRecipeName($0.line.name) }.joined(separator: ", ") + more
        }
        if review.needsLeftOutAcknowledgement, !review.leftOutAcknowledged, !review.savedLines.isEmpty { return nil }
        return pRecipeText(blocker)
    }

    private func save(_ then: @escaping (Recipe) -> Void) {
        Task { if let recipe = await model.save() { then(recipe) } }
    }
}

// MARK: - An ingredient that asks

/// What it is and what he said, what it asks, and the one step that answers it. The card opens the ingredient.
private struct PRecipeAskCard: View {
    let line: ReviewLine
    @Bindable var model: RecipeImportModel
    let badges: [DraftBadge]
    let onOpen: () -> Void
    let onOther: () -> Void

    private var asksAmount: Bool { line.line.amountDoubt && !line.needsAmount && reviewRowFace(line).actions.contains(.confirm) }

    var body: some View {
        let face = reviewRowFace(line)
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                // the buttons ask „ez az?"; that saving also puts it on his shelf is on the ingredient's sheet
                PRecipeLineHead(line: line, face: face, pills: face.pills.filter { !["ez az?", "felveszem a kamrádba", "mennyiség?"].contains($0.text) },
                                badges: badges, showsAmount: !asksAmount)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityHint("Megnyitja: mennyiség, másik étel, kivétel")
            if let problem = model.addProblems[line.id] {
                Text(pRecipeText(problem)).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if asksAmount {   // the amount is the question, so it is answered right here
                PRecipeAmount(value: line.line.amount, unit: face.unit, step: PRecipeAmount.step(face.unit),
                              label: "\(line.line.name) mennyisége") { model.setAmount(line.id, $0) }
            }
            NKFlowRow(spacing: 8, rowSpacing: 8) {
                if face.actions.contains(.confirm) {
                    PCPrimaryButton(asksAmount ? "Ennyi" : "Ez az", symbol: "checkmark", compact: true) { model.confirm(line.id) }
                        .accessibilityLabel("\(line.line.name): \(asksAmount ? "ennyi" : "ez az")")
                } else if line.needsAmount {
                    PCPrimaryButton("Mennyiség", symbol: "pencil", compact: true, action: onOpen)
                        .accessibilityLabel("\(line.line.name): beírom a mennyiséget")
                } else if face.actions.contains(.quickAdd) {
                    PRecipeAddButton(line: line, model: model)
                }
                PCSecondaryButton("Másik", action: onOther).accessibilityLabel("\(line.line.name): másik ételt választok")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCRaised(radius: 24) }
    }
}

/// „Kamrába": the food goes on his shelf with Atlas's estimate, or the pantry form opens when the name is not enough.
private struct PRecipeAddButton: View {
    let line: ReviewLine
    @Bindable var model: RecipeImportModel
    var body: some View {
        let busy = model.adding.contains(line.id)
        PCPrimaryButton(busy ? "Felveszem…" : model.addProblems[line.id] != nil ? "Újra" : "Kamrába", symbol: busy ? nil : "plus", compact: true) {
            Task { await model.quickAdd(line.id) }
        }
        .disabled(busy).opacity(busy ? 0.6 : 1)
        .accessibilityLabel("\(line.line.name) felvétele a kamrába")
    }
}

private struct PRecipeLineHead: View {
    let line: ReviewLine
    let face: ReviewRowFace
    let pills: [ReviewRowFace.Pill]
    let badges: [DraftBadge]
    var showsAmount = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
            layout {
                Text(pRecipeName(line.line.name)).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                if showsAmount, line.line.amount > 0 {
                    Text("\(PRecipeAmount.show(line.line.amount)) \(face.unit)").font(PCFont.number(16, .medium, relativeTo: .body)).foregroundStyle(PC.ink2)
                }
            }
            if let said = face.said {
                Text("„\(said)”").font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true).accessibilityLabel("Amit olvastam: \(said)")
            }
            if !pills.isEmpty || !badges.isEmpty {
                NKFlowRow(spacing: 6, rowSpacing: 6) {
                    ForEach(pills) { PRecipePill(text: $0.text, tone: $0.tone) }
                    ForEach(badges) { PMealBadge(badge: $0) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - An ingredient that is fine

/// The name and the amount; a word only when there is something to know (taken out, an estimate, an allergen).
private struct PRecipeFineRow: View {
    let line: ReviewLine
    let badges: [DraftBadge]
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let face = reviewRowFace(line)
        let pills = face.pills.filter { $0.text != "rendben" && $0.text != "felveszem a kamrádba" }
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 7) {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
                layout {
                    Text(pRecipeName(line.line.name)).font(PCFont.bodyStrong).foregroundStyle(line.removed ? PC.ink3 : PC.ink).strikethrough(line.removed)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(PRecipeAmount.show(line.line.amount)) \(face.unit)").font(PCFont.number(16, .medium, relativeTo: .body)).foregroundStyle(PC.ink2)
                }
                if !pills.isEmpty || !badges.isEmpty {
                    NKFlowRow(spacing: 6, rowSpacing: 6) {
                        ForEach(pills) { PRecipePill(text: $0.text, tone: $0.tone) }
                        if !line.removed { ForEach(badges) { PMealBadge(badge: $0) } }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja: mennyiség, másik étel, kivétel")
    }
}

// MARK: - One ingredient's sheet

/// Everything about one ingredient: how much, whether it is this food, another food in its place, the facts of a food
/// added from here, and taking it out.
private struct PRecipeLineSheet: View {
    let id: UUID
    @Bindable var model: RecipeImportModel
    let profile: SensitivityProfile?
    @State var picking: Bool
    let then: (@escaping () -> Void) -> Void
    let onClose: () -> Void
    @State private var facts: FoodFacts?

    private var line: ReviewLine? { model.review?.lines.first { $0.id == id } }

    var body: some View {
        if let line {
            if picking {
                PRecipeOther(line: line, model: model, onClose: onClose)
            } else {
                page(line)
            }
        }
    }

    private func page(_ l: ReviewLine) -> some View {
        let face = reviewRowFace(l), badges = reviewLineBadges(l, profile: profile)
        return PCSheetPage(pRecipeName(l.line.name), onClose: onClose) {
            if let said = face.said {
                Text("„\(said)”").font(PCFont.display(19, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true).accessibilityLabel("Amit olvastam: \(said)")
            }
            if !face.pills.isEmpty || !badges.isEmpty {
                NKFlowRow(spacing: 6, rowSpacing: 6) {
                    ForEach(face.pills) { PRecipePill(text: $0.text, tone: $0.tone) }
                    ForEach(badges) { PMealBadge(badge: $0) }
                }
            }
            if !l.removed {
                HStack {
                    Spacer(minLength: 0)
                    PRecipeAmount(value: l.line.amount, unit: face.unit, step: PRecipeAmount.step(face.unit),
                                  label: "\(l.line.name) mennyisége") { model.setAmount(l.id, $0) }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                if face.factsLink != nil { factsCard(l) }
                NKFlowRow(spacing: 8, rowSpacing: 8) {
                    PCSecondaryButton("Másik étel", symbol: "magnifyingglass") { picking = true }
                    PCSecondaryButton("Kiveszem", symbol: "minus.circle", destructive: true) { model.remove(l.id); onClose() }
                        .accessibilityLabel("\(l.line.name) kivétele")
                }
            }
        } foot: {
            if l.removed {
                PCStepFoot("Visszateszem") { model.restore(l.id); onClose() }
            } else if !l.isMatched {
                PCStepFoot("Kamrába") { then { Task { await model.quickAdd(l.id) } } }
            } else if face.actions.contains(.confirm) {
                PCStepFoot("Ez az", busy: model.savingFacts.contains(l.id)) { done(l) { model.confirm(l.id) } }
            } else {
                PCStepFoot("Kész", busy: model.savingFacts.contains(l.id)) { done(l) }
            }
        }
        .onAppear { if face.factsLink != nil { facts = facts ?? model.facts(of: l.id) } }
        // „Kamrába" may finish while this sheet is open: the facts come then
        .onChange(of: face.factsLink != nil) { _, has in facts = has ? model.facts(of: l.id) : nil }
    }

    /// The typed food facts are saved only when he changed one; a failed save keeps the sheet open with its reason.
    private func done(_ l: ReviewLine, also: @escaping () -> Void = {}) {
        guard let facts, facts != model.facts(of: l.id) else { also(); onClose(); return }
        Task { if await model.saveFacts(l.id, facts) { also(); onClose() } }
    }

    private func factsCard(_ l: ReviewLine) -> some View {
        let row = model.added[l.id]
        let basis = (row?.unit ?? "g").lowercased() == "ml" ? "ml-ben" : "g-ban"
        return VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Tápérték \(huNumber(row?.per ?? 100)) \(basis)")
            PCFieldTray {
                fact("Kalória", "kcal", \.kcal); PCRule()
                fact("Szénhidrát", "g", \.carbsG); PCRule()
                fact("Fehérje", "g", \.proteinG); PCRule()
                fact("Zsír", "g", \.fatG)
            }
            PCSheetNote(l.ownFacts ? "A saját adatod áll a kamrában." : "Ezt Atlas becsülte. Írd át, ha a csomagoláson más áll.")
            if let problem = model.factsProblems[l.id] {
                Text(pRecipeText(problem)).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
            }
            if let row {
                PCSecondaryButton("Minden adat a kamrában", symbol: "cabinet.fill") { then { model.foodForm = .replace(line: l.id, row: row) } }
                    .accessibilityLabel("\(l.line.name) minden adata a kamrában")
            }
        }
        .disabled(model.savingFacts.contains(l.id))
    }

    private func fact(_ name: String, _ unit: String, _ key: WritableKeyPath<FoodFacts, Double>) -> some View {
        PRecipeFactField(name: name, unit: unit, value: facts?[keyPath: key] ?? 0) { facts?[keyPath: key] = $0 }
    }
}

/// One typed fact: its name, the number, the unit. A comma or a point both work.
private struct PRecipeFactField: View {
    let name: String
    let unit: String
    let value: Double
    let onChange: (Double) -> Void
    @State private var text = ""
    @State private var before = 0.0
    @FocusState private var typing: Bool
    var body: some View {
        HStack(spacing: 8) {
            Text(name).font(PCFont.body).foregroundStyle(PC.ink2).accessibilityHidden(true)
            Spacer(minLength: 8)
            TextField("", text: $text).keyboardType(.decimalPad).focused($typing).multilineTextAlignment(.trailing)
                .font(PCFont.number(18, .semibold, relativeTo: .body)).foregroundStyle(PC.ink).tint(PC.action).frame(maxWidth: 110)
                .accessibilityLabel(name)
            Text(unit).font(PCFont.body).foregroundStyle(PC.ink3)
        }
        .padding(.horizontal, 18).frame(minHeight: 50).contentShape(Rectangle()).onTapGesture { typing = true }
        .onAppear { text = PRecipeAmount.show(value) }
        .onChange(of: value) { _, v in if !typing { text = PRecipeAmount.show(v) } }
        .onChange(of: text) { _, t in
            guard typing, t != PRecipeAmount.show(value), let v = PRecipeAmount.typed(t, before: before, in: 0...100_000) else { return }
            onChange(v)
        }
        .onChange(of: typing) { _, now in if now { before = value } else { text = PRecipeAmount.show(value) } }
    }
}

// MARK: - Another food

/// „Másik": the foods it could be, then a search of his shelf and the shared list; each its own raised card.
private struct PRecipeOther: View {
    let line: ReviewLine
    @Bindable var model: RecipeImportModel
    let onClose: () -> Void
    @State private var query = ""
    @State private var hits: [PantryRow] = []
    @State private var searching = false
    @State private var problem = false
    @FocusState private var typing: Bool

    private var typed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        PCSheetPage("Melyik étel?", onClose: onClose) {
            Text("„\(line.line.sourceText ?? line.line.name)”").font(PCFont.display(19, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            PRecipeSearchField(query: $query, prompt: "Étel neve", label: "Keresés a kamrában és a katalógusban", typing: $typing)
            LazyVStack(spacing: 12) {
                if typed.count >= 2 {
                    if searching && hits.isEmpty { note("Keresem…") }
                    else if problem { note("Most nem érem el a kamrádat. Próbáld újra egy kicsit később.") }
                    else if hits.isEmpty { note("Ilyet nem találok. Ha új étel, vedd fel a „Kamrába” gombbal.") }
                    else {
                        ForEach(hits, id: \.rowKey) { r in
                            card(r.name, brand: r.brand, category: r.category, tag: r.onShelf ? "a polcodon" : "katalógus", row: r) { model.relink(line.id, to: r); onClose() }
                        }
                    }
                } else {
                    ForEach(line.line.alternatives.filter { $0.id != line.line.catalogId }) { a in
                        card(a.name, brand: a.brand, category: nil, tag: nil, row: nil) { model.relink(line.id, to: a); onClose() }
                    }
                }
            }
        }
        .task(id: typed) { await run() }
    }

    private func note(_ t: String) -> some View {
        Text(t).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(_ name: String, brand: String?, category: String?, tag: String?, row: PantryRow?, _ pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    PMealGroupArt(category: category)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        if brand != nil || tag != nil || row?.estimated == true {
                            NKFlowRow(spacing: 6, rowSpacing: 6) {
                                if let brand { PRecipePill(text: brand) }
                                if row?.estimated == true { PRecipePill(text: "becsült", tone: .warn) }
                                if let tag { PRecipePill(text: tag, tone: row?.onShelf == true ? .hue : .plain) }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let row, let kcal = row.kcal {
                    PMealMacroTiles(kcal: kcal, p: row.proteinG ?? 0, c: row.carbsG ?? 0, f: row.fatG ?? 0)
                }
            }
            .padding(14).background { PCRaised(radius: 24) }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ezt választom")
    }

    private func run() async {
        guard typed.count >= 2 else { hits = []; problem = false; searching = false; return }
        searching = true; problem = false
        try? await Task.sleep(for: .milliseconds(350))
        if Task.isCancelled { return }
        do {
            let found = try await model.search(typed)
            if Task.isCancelled { return }
            hits = found
        } catch {
            if Task.isCancelled { return }
            hits = []; problem = true
        }
        searching = false
    }
}

// MARK: - Details

/// What does not ask anything of him: the weight, the method, where it came from.
private struct PRecipeDetails: View {
    let review: RecipeReview
    let onClose: () -> Void

    var body: some View {
        PCSheetPage("Részletek", onClose: onClose) {
            VStack(alignment: .leading, spacing: 10) {
                PCGroupHead("Súly")
                PCWell {
                    Text(review.cookedWeightIsEstimate
                         ? "Nyersen \(huInt(Int(review.rawWeightG.rounded()))) g. Amit nem lehet grammban mérni (darab, csokor), az nincs benne."
                         : "A forrás szerint az elkészült étel \(huInt(Int(review.cookedWeightG.rounded()))) g.")
                        .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !review.steps.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    PCGroupHead("Elkészítés")
                    PCWell {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(review.steps.enumerated()), id: \.offset) { i, s in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text("\(i + 1)").font(PCFont.number(16, .semibold, relativeTo: .body)).foregroundStyle(PCHue.food.text)
                                    Text(s).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
            if let url = review.sourceUrl {
                VStack(alignment: .leading, spacing: 10) {
                    PCGroupHead("Forrás")
                    PCWell { Text(url).font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(3).truncationMode(.middle).textSelection(.enabled) }
                }
            }
        }
    }
}
