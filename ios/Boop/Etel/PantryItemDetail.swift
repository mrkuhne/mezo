import SwiftUI
import BoopCore
import BoopDesign

// A shelf or catalog food, opened (a full page from Kaja, a sheet in Étel; laid out like the logged meal's page): what it is per 100 g, its NOVA level, what it says
// about the owner's allergens (a gap reads "nincs adat", never "free of") and where its facts came from. No prices, stock
// or expiry. Two actions: eat some of it (the serving confirmation) and, for a catalog food, put it on the shelf.

struct PantryItemDetailSheet: View {
    let row: PantryRow
    let store: EtelStore
    let onEat: (LookupItem) -> Void
    let onToast: (String) -> Void
    /// „Pontosítom" on an estimated food: the room opens that reader on this same food.
    var onRefine: (PantryAddRoute) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The room look it was opened with (Étel or Kaja); its drawer keeps it.
    @Environment(\.nkRoomLook) private var look
    @State private var adding = false
    @State private var breakdown: MealBreakdown?
    /// The dimension whose explanation is open (a drawer over the blurred page).
    @State private var openDim: DimensionEntry?

    var body: some View {
        if PorcelanLook.on { PKMItemPage(row: row, store: store, onEat: onEat, onToast: onToast, onRefine: onRefine) } else { old }   // mezo-r36n9.421.64
    }

    // The logged meal's page, in the same order (mezo-r36n9.298): what it is and its numbers → Boop's evaluation → the
    // eight dimensions → the rest of the label; the actions sit at the bottom.
    private var old: some View {
        NKAreaSubPage(hue: .fuel, crumb: "Kamra", eyebrow: row.onShelf ? "A kamrádból" : "A katalógusból", title: row.name,
                      onBack: { dismiss() }) {
            VStack(spacing: 12) {
                header
                if kamraShowsEstimate(row) && row.onShelf { refine }
                score
                facts
                nova
                sensitivity
                provenance
                // no spacer for the action bar: `NKAreaSubPage` already ends in 320 pt of padding
            }
        }
        .overlay(alignment: .bottom) { actionBar }
        .geometryGroup()   // one container under the blur, as on the meal page (mezo-r36n9.245)
        .blur(radius: openDim == nil ? 0 : 14)
        .animation(reduceMotion ? nil : .snappy, value: openDim == nil)
        .task(id: row.rowKey) { breakdown = await store.shelfBreakdown(row) }
        .sheet(item: Binding(get: { [d = openDim] in d }, set: { openDim = $0 })) { e in
            let ex = dimensionExtremes(breakdown?.dimensions ?? [])
            ScoreDimensionDetail(entry: e, subject: .food, isWeak: e.id == ex.weakest, isStrong: e.id == ex.strongest,
                                 tips: (breakdown?.improve ?? []).filter { $0.dimension == e.id }, note: e.dimension?.note,
                                 close: { openDim = nil })
                .environment(\.nkRoomLook, look)
        }
    }

    /// What the food is: its drawing and pills, then its macros on its own basis.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                if look.card?.shine == true {
                    Image("food-\(EtelGroup.of(row.category).art)").resizable().scaledToFit().frame(width: 52, height: 52).accessibilityHidden(true)
                } else {
                    EtelGroupTile(category: row.category, size: 56)
                }
                NKFlowRow(spacing: 6, rowSpacing: 6) {
                    EtelPill(text: NewPantryFood.categoryLabel(row.category) ?? "Egyéb", glyph: "bowl-cream", tone: .hue)
                    if kamraShowsEstimate(row) { EtelPill(text: "becsült", tone: .warn) }
                    if let brand = row.brand, !brand.isEmpty { EtelPill(text: brand) }
                    if let n = row.nova { EtelPill(text: "NOVA \(n)", tone: n >= 3 ? .outline : .plain, dot: etelNovaTone(n)) }
                    EtelPill(text: row.onShelf ? "a polcodon" : "katalógus", tone: row.onShelf ? .plain : .muted)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                NKMono(factsHeading(row))
                EtelMacroTiles(kcal: row.kcal, p: row.proteinG, c: row.carbsG, f: row.fatG)
            }
            if row.servingFacts == nil {
                Text("Ehhez nincs mértékegység-adat, ezért a mennyiséget most nem tudom kiszámolni.").nkFont(13.5).foregroundStyle(.etelSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
    }

    /// Megeszem belőle (white) and, for a catalog food, Felveszem a kamrámba — the meal page's Javítás · Törlés bar.
    @ViewBuilder private var actionBar: some View {
        let facts = row.servingFacts
        if facts != nil || !row.onShelf {
            HStack(spacing: 10) {
                if let facts {
                    Button { dismiss(); onEat(facts) } label: {
                        Label("Megeszem belőle", systemImage: "fork.knife").nkFont(15, .semibold).foregroundStyle(NK.ground)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(VK.fg.opacity(0.95)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Megnyitja a mennyiség megadását, és rögzíti")
                }
                if !row.onShelf {
                    Button { Task { await addToShelf() } } label: {
                        Label(adding ? "Felveszem…" : "A kamrámba", systemImage: "plus").nkFont(15, .medium).foregroundStyle(VK.fg)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Capsule().fill(NK.ground).overlay(Capsule().fill(VK.fg.opacity(0.08))).overlay(Capsule().stroke(VK.fg.opacity(0.16))))
                    }
                    .buttonStyle(.plain).disabled(adding)
                    .accessibilityLabel("Felveszem a kamrámba")
                }
            }
            .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)
            .background(LinearGradient(colors: [.clear, NK.ground.opacity(0.9)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        }
    }

    /// An estimated food: say so, and offer the three readers that replace the estimate on this same food.
    private var refine: some View {
        EtelSheetCard(label: "PONTOSÍTOM") {
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                EtelPill(text: "becsült", tone: .warn)
                EtelPill(text: "Boop becslése", glyph: "spark-cream")
                EtelPill(text: "nincs NOVA, nincs allergén-adat", tone: .muted)
            }
            Text("Ezt a tápértéket Boop becsülte. Olvasd be a csomagolást, és a pontos számok ugyanehhez az ételhez kerülnek — a receptjeid is ezzel számolnak tovább.")
                .nkFont(13).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                reader("search-ink", "Vonalkód", primary: true) { onRefine(.barcode) }
                reader("camera-ink", "Címkefotó", tint: .afternoonSnack) { onRefine(.label) }
                reader("plus-ink", "Kézzel", tint: .drink) { onRefine(.manual) }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color(red: 0.96, green: 0.78, blue: 0.38).opacity(0.45)))
    }

    private func reader(_ glyph: String, _ title: String, primary: Bool = false, tint: EtelTone = .base, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                NKGlyph(glyph, primary ? Color(hex: 0x14694B) : tint.bright, size: 19)
                Text(title).nkFont(12.5, .semibold).foregroundStyle(primary ? NK.ground : VK.fg.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 64)
            .background {
                let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                if primary { shape.fill(VK.fg.opacity(0.95)) } else {
                    shape.fill(LinearGradient(colors: tint.paint().fill, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(shape.stroke(tint.bright.opacity(0.55)))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pontosítom: \(title)")
    }

    /// Boop's evaluation of the food by itself: the rosette and its verdict, then the dimensions a single food is judged
    /// by (each opens its drawer). Before the breakdown arrives, or without one, the ring and the plain line.
    @ViewBuilder private var score: some View {
        let points = store.shelfPoints(row)
        if let b = breakdown, !b.dimensions.isEmpty {
            let entries = recipeBreakdownRows(b)
            let ex = dimensionExtremes(b.dimensions)
            let shown = points ?? Int((b.value * 100).rounded())
            ScoreHeroCard(entries: entries, score: shown, verdict: foodVerdict(b, points: shown), confidence: b.confidence,
                          trailing: "önmagában", rosetteLabel: "Az étel pontszáma \(shown)") {
                Text(firstNonBlank(b.summary) ?? foodScoreBasis).nkFont(14.5).lineSpacing(3).foregroundStyle(VK.fg.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ScoreTilesCard(entries: entries, weakest: ex.weakest, strongest: ex.strongest) { openDim = $0 }
        } else {
            EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: "önmagában") {
                let scoreRow = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
                scoreRow {
                    EtelScoreRing(points: points, size: 64)
                    Text(points == nil ? "Ehhez az ételhez még kevés az adat a pontszámhoz." : foodScoreBasis)
                        .nkFont(13).foregroundStyle(.etelSoft).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var foodScoreBasis: String {
        "Az étel saját pontszáma — a feldolgozottság, a cukor-só-telített zsír, a rost, a zsír minősége és az energiasűrűség alapján."
    }

    /// Everything the label says beyond the four macros, on the food's own basis; a gap is a "nincs adat" pill.
    private var facts: some View {
        EtelSheetCard(label: "A CÍMKE TÖBBI SORA", trailing: shelfBasis(row)) {
            VStack(spacing: 0) {
                // the four macros stand in the tiles above; here is what the label says beyond them
                ForEach(Array(factRows(row).dropFirst(4).enumerated()), id: \.element.name) { k, f in
                    if k > 0 { Rectangle().fill(VK.fg.opacity(0.07)).frame(height: 0.5) }
                    HStack {
                        Text(f.name).nkFont(14.5).foregroundStyle(VK.fg.opacity(0.85))
                        Spacer(minLength: 6)
                        if f.value == "nincs adat" {
                            EtelPill(text: "nincs adat", tone: .muted)
                        } else {
                            Text(f.value).font(.custom(Lagy.outfitFamily, size: 15).weight(.medium)).foregroundStyle(VK.fg.opacity(0.95)).monospacedDigit()
                        }
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var nova: some View {
        EtelSheetCard(label: "FELDOLGOZOTTSÁG") {
            EtelNovaScale(nova: row.nova, limit: store.profile.flatMap { $0.novaRule.enabled ? $0.novaRule.maxLevel : nil })
        }
    }

    private var sensitivity: some View {
        EtelSheetCard(label: "AMIRE FIGYELSZ") {
            let watched = etelAllergenFacts(row.allergens, profile: store.profile)
            if store.profile == nil {
                Text("A szabályaidat most nem érem el, ezért az érzékenységet nem tudom vetni a termékhez.").nkFont(14).foregroundStyle(.etelSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else if watched.isEmpty {
                Text("Nincs megadott allergén-szabályod, ezért nincs mihez vetnem.").nkFont(14).foregroundStyle(.etelSoft)
            } else {
                EtelAllergenRows(facts: watched)
                if watched.contains(where: { $0.state == .noData }) {
                    Text("A „nincs adat” nem azt jelenti, hogy nincs benne.").nkFont(12).foregroundStyle(.etelSoft)
                }
            }
            let declared = declaredAllergens(row)
            if declared.isEmpty && row.allergens.isEmpty {
                Text("Ennél a terméknél nincs allergén-adat.").nkFont(13).foregroundStyle(.etelSoft)
            } else if !declared.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    NKMono("A TERMÉK SZERINT")
                    NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(declared, id: \.self) { EtelPill(text: $0) } }
                }
            }
        }
    }

    private var provenance: some View {
        EtelSheetCard(label: "HONNAN VAN") {
            NKFlowRow(spacing: 6, rowSpacing: 6) { ForEach(provenanceLines(row), id: \.self) { EtelPill(text: $0, glyph: "link-deep") } }
        }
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

/// The food's headline: Boop's short line, else the score's band.
func foodVerdict(_ b: MealBreakdown, points: Int) -> String {
    if let t = firstNonBlank(b.tagline), t.count <= 90 { return t }
    return points >= 80 ? "Erős választás." : points >= 60 ? "Jó alap." : "Van rajta mit javítani."
}
