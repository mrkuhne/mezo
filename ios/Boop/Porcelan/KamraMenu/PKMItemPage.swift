import SwiftUI
import BoopCore
import BoopDesign

/// **A pantry or catalog food's own page** in Porcelán: the food group's drawing, the name and Atlas's verdict, the four
/// values, its actions, what the score is made of, and two doors (the label, the allergens). An estimated food offers the
/// three readers that make it exact. Opened from the shared door `PantryItemDetailSheet`; no
/// character on it, as on a recipe (`kanon.md` §6).
struct PKMItemPage: View {
    let row: PantryRow
    let store: EtelStore
    let onEat: (LookupItem) -> Void
    let onToast: (String) -> Void
    let onRefine: (PantryAddRoute) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var adding = false
    @State private var breakdown: MealBreakdown?
    @State private var sheet: Detail?

    enum Detail: Identifiable {
        case label, allergens, dimension(DimensionEntry)
        var id: String {
            switch self { case .label: "label"; case .allergens: "allergens"; case .dimension(let e): "dim-\(e.id)" }
        }
    }

    private var points: Int? {
        store.shelfPoints(row) ?? breakdown.flatMap { $0.dimensions.isEmpty ? nil : Int(($0.value * 100).rounded()) }
    }
    private var flags: [DraftBadge] { if case .flagged(let b) = pantrySensitivity(row, profile: store.profile) { b } else { [] } }

    var body: some View {
        PEOPage(onClose: { dismiss() }) {
            EmptyView()
        } content: {
            lead
            VStack(alignment: .leading, spacing: 12) {
                PMealMacroTiles(kcal: row.kcal, p: row.proteinG, c: row.carbsG, f: row.fatG, big: true)
                if row.servingFacts == nil {
                    PEONote(text: "Ehhez nincs mértékegység-adat, ezért a mennyiséget most nem tudom kiszámolni.", symbol: "exclamationmark.circle")
                }
                actions
            }
            if kamraShowsEstimate(row) && row.onShelf { refine }
            if let b = breakdown, !b.dimensions.isEmpty {
                PEOScoreTiles(entries: recipeBreakdownRows(b), extremes: dimensionExtremes(b.dimensions), subject: .food) { sheet = .dimension($0) }
            }
            VStack(spacing: PC.gap) {
                PEODoor(symbol: "doc.text.fill", title: "A címke adatai", spoken: novaLine(row.nova, profile: store.profile),
                        hint: "Megnyitja a címke többi sorát, a feldolgozottságot és az adatok forrását") { sheet = .label }
                PEODoor(symbol: "heart.fill", title: "Allergének", spoken: allergenWord,
                        hint: "Megnyitja, mit mond a termék arról, amire figyelsz") { sheet = .allergens }
            }
        }
        .task(id: row.rowKey) { breakdown = await store.shelfBreakdown(row) }
        .sheet(item: $sheet) { which in
            Group {
                switch which {
                case .label: PKMLabelSheet(row: row, profile: store.profile)
                case .allergens: PKMAllergenSheet(row: row, profile: store.profile)
                case .dimension(let e):
                    let ex = dimensionExtremes(breakdown?.dimensions ?? [])
                    PEODimensionSheet(entry: e, subject: .food, isWeak: e.id == ex.weakest, isStrong: e.id == ex.strongest,
                                      tips: (breakdown?.improve ?? []).filter { $0.dimension == e.id }, note: e.dimension?.note,
                                      confidence: breakdown?.confidence, close: { sheet = nil })
                }
            }
            .pcSheetStyle([.large])
        }
        #if DEBUG
        // `-previewKamraItem label|allergens` opens that sheet of the food's page
        .task {
            guard let what = UserDefaults.standard.string(forKey: "previewKamraItem") else { return }
            try? await Task.sleep(for: .seconds(1))
            sheet = what == "label" ? .label : what == "allergens" ? .allergens : nil
        }
        #endif
    }

    private var allergenWord: String { pkmAllergenWord(row, profile: store.profile) }

    // MARK: The top

    private var lead: some View {
        VStack(alignment: .leading, spacing: 14) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
            layout {
                PMealGroupArt(category: row.category, size: 104)
                VStack(alignment: .leading, spacing: 8) {
                    Text(row.name).font(PCFont.display(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    NKFlowRow(spacing: 6, rowSpacing: 6) {
                        PCStatusPill(NewPantryFood.categoryLabel(row.category) ?? "Egyéb", hue: .neutral)
                        if let brand = row.brand, !brand.isEmpty { PCStatusPill(brand, hue: .neutral) }
                        PCStatusPill(pkmBasis(row), hue: .neutral)
                        PCStatusPill(row.onShelf ? "a kamrádban" : "a katalógusból", hue: row.onShelf ? .neutral : .sky)
                        if kamraShowsEstimate(row) { PCStatusPill("becsült", hue: .food) }
                        ForEach(flags) { PMealBadge(badge: $0) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            verdict
        }
    }

    /// Atlas's score and what it says about the food; without a score the plain reason.
    private var verdict: some View {
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            layout {
                PEtelScoreSeal(score: points, size: 62)
                    .accessibilityHidden(false).accessibilityElement(children: .ignore)
                    .accessibilityLabel(points.map { "Az étel pontszáma \($0)" } ?? "Még nincs pontszáma")
                VStack(alignment: .leading, spacing: 4) {
                    if let points, let b = breakdown, !b.dimensions.isEmpty {
                        Text(foodVerdict(b, points: points)).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        if let s = firstNonBlank(b.summary) {
                            Text(s).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text(points == nil ? "Ehhez az ételhez még kevés az adat a pontszámhoz."
                             : "Ennyire jó választás önmagában: ezt a feldolgozottsága, a rostja és a cukor-, só- és zsírtartalma dönti el.")
                            .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: What he can do with it

    @ViewBuilder private var actions: some View {
        if let facts = row.servingFacts {
            PCPrimaryButton("Megeszem belőle", symbol: "fork.knife") { dismiss(); onEat(facts) }
                .accessibilityHint("Megnyitja a mennyiség megadását, és rögzíti")
        }
        if !row.onShelf {
            PCSecondaryButton(adding ? "Felveszem…" : "Felveszem a kamrámba", symbol: "plus") { Task { await addToShelf() } }.disabled(adding)
        }
    }

    /// An estimate: say so, and the three readers that replace it on this same food.
    private var refine: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Pontosítom")
            Text("Ezeket a számokat én becsültem. Ha beolvasod a csomagolást, itt és a receptjeidben is a pontosakkal számolok.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                reader(PMealDoorRow.barcode, "Vonalkód", "Pontosítom vonalkóddal", .barcode)
                reader(PMealDoorRow.photo, "Címkefotó", "Pontosítom címkefotóval", .label)
                reader("pencil", "Kézzel", "Pontosítom kézzel", .manual)
            }
        }
    }

    private func reader(_ symbol: String, _ title: String, _ label: String, _ route: PantryAddRoute) -> some View {
        Button { onRefine(route) } label: {
            VStack(spacing: 8) {
                PCGlyphSeat(symbol, hue: .food, size: 44, centered: true)
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.vertical, 14).padding(.horizontal, 6).frame(maxWidth: .infinity)
            .background { PCRaised(radius: PC.tileRadius) }
            .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(label)
    }

    private func addToShelf() async {
        guard let food = store.currentFood else { onToast("Most nem tudom felvenni"); return }
        adding = true; defer { adding = false }
        do {
            let shelf = try await food.addFromCatalog(row)
            store.shelfAdded(shelf)
            dismiss()
            onToast("\(row.name) a kamrádban")
        } catch FoodFetchError.offline {
            onToast("Nincs net — ehhez kell")
        } catch {
            onToast("Most nem sikerült felvenni")
        }
    }
}

/// The label beyond the four values, how processed the food is, and where its facts came from.
struct PKMLabelSheet: View {
    let row: PantryRow
    let profile: SensitivityProfile?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage("A címke adatai", closeLabel: "Kész", onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 12) {
                PCStatusPill(pkmBasis(row), hue: .neutral)
                PCWell(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(factRows(row).dropFirst(4).enumerated()), id: \.element.name) { k, f in
                            if k > 0 { PCRule(inset: 16) }
                            HStack {
                                Text(f.name).font(PCFont.body).foregroundStyle(PC.ink)
                                Spacer(minLength: 8)
                                Text(f.value).font(PCFont.number(16, .semibold, relativeTo: .body)).monospacedDigit()
                                    .foregroundStyle(f.value == "nincs adat" ? PC.ink3 : PC.ink)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 13)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                PCCalmCard("Mennyire feldolgozott", icon: "leaf.fill", hue: .food, pressed: true, inset: true) { PKMNova(nova: row.nova, limit: profile.flatMap { $0.novaRule.enabled ? $0.novaRule.maxLevel : nil }) }
            }
            VStack(alignment: .leading, spacing: 12) {
                PCCalmCard("Honnan vannak az adatok", icon: "doc.text.fill", hue: .food, pressed: true, inset: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(pkmProvenance(row), id: \.self) {
                            Text($0).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

/// What the product says about each thing he watches; a gap reads „nincs adat", never „free of".
struct PKMAllergenSheet: View {
    let row: PantryRow
    let profile: SensitivityProfile?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let watched = etelAllergenFacts(row.allergens, profile: profile)
        let declared = declaredAllergens(row)
        PCSheetPage("Allergének", closeLabel: "Kész", onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 12) {
                if profile == nil {
                    PCCalmCard("Amire figyelsz", icon: "target", hue: .food, pressed: true, inset: true) {
                        Text("A szabályaidat most nem érem el, ezért nem tudom összevetni ezzel az étellel.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                } else if watched.isEmpty {
                    PCCalmCard("Amire figyelsz", icon: "target", hue: .food, pressed: true, inset: true) {
                        Text("Nincs megadva allergén, amire figyelnem kellene.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    PCCalmCard("Amire figyelsz", icon: "target", hue: .food, pressed: true) {
                        VStack(spacing: 0) {
                            ForEach(Array(watched.enumerated()), id: \.element.id) { k, f in
                                if k > 0 { PCRule(inset: 16) }
                                let layout = typeSize.isAccessibilitySize
                                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
                                layout {
                                    Text(f.name).font(PCFont.body).foregroundStyle(f.state == .noData ? PC.ink2 : PC.ink)
                                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                                    switch f.state {
                                    case .contains: PCStatusPill("tartalmazza", hue: .load)
                                    case .traces: PCStatusPill("nyomokban", hue: .food)
                                    case .noData: PCStatusPill("nincs adat", hue: .neutral)
                                    }
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                    if watched.contains(where: { $0.state == .noData }) { PCSheetNote("A „nincs adat” nem azt jelenti, hogy nincs benne.") }
                }
            }
            if !declared.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    PCCalmCard("A termék szerint", icon: "doc.text.fill", hue: .food, pressed: true, inset: true) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(declared, id: \.self) { Text($0).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else if row.allergens.isEmpty {
                PCSheetNote("Ennél a terméknél nincs allergén-adat.")
            }
        }
    }
}
