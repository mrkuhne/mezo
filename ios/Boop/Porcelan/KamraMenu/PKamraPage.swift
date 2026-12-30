import SwiftUI
import BoopCore
import BoopDesign

/// **Kamra** in Porcelán (Átépítés 15, `mezo-r36n9.421.64`): his shelf as cards, one per food, with the search and the
/// groups above them. The „+" in the head opens the four ways of adding, the chart button what the shelf is like as a
/// whole. While he searches, the shared catalog's hits come under his own. The filters, the catalog rule and the states
/// are the old tab's (`EtelKamra`).
struct PKamraPage: View {
    let store: EtelStore
    let onClose: () -> Void
    let onOpen: (PantryRow) -> Void
    let onToast: (String) -> Void
    @Environment(\.foodClient) private var food
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var category: String?
    @State private var hits: [PantryRow] = []
    @State private var searching = false
    @State private var catalogDown = false
    @State private var adding = false
    @State private var overview = false
    @State private var asked = false
    @FocusState private var typing: Bool

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        PEOPage(onClose: onClose) {
            if store.shelfLoaded, !store.shelf.isEmpty {
                PCRoundButton("chart.bar.fill", label: "Milyen a kamrád", size: 40) { overview = true }
            }
            PCRoundButton("plus", label: "Új étel a kamrába", filled: true, size: 40) { adding = true }
        } content: {
            head
            if !store.shelfLoaded {
                PKMBones()
            } else if let problem = store.shelfProblem, store.shelf.isEmpty {
                PKMNote(text: "Most nem érem el a kamrádat. \(etelProblemLine(problem))", action: "Újra", symbol: "arrow.clockwise") {
                    Task { await reload() }
                }
            } else {
                shelf
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await reload() }
        // Always read on opening: a food added from the search marks the shelf loaded with that one food in it. In its own
        // task, so covering or leaving the page cannot cut the read off (its marks would be missing, or an error left).
        .onAppear {
            guard !asked || store.profile == nil else { return }
            asked = true
            Task { await reload() }
        }
        .task(id: query) { await searchCatalog() }
        .sheet(isPresented: $adding) {
            PKMAddSheet(profile: store.profile) { added in
                store.shelfAdded(added)
                adding = false
                onToast("\(added.name) a kamrádban")
                Task { await reload() }
            }
            .pcSheetStyle([.large])
        }
        .sheet(isPresented: $overview) {
            PKMShelfOverview(rows: store.shelf, profile: store.profile).pcSheetStyle([.medium, .large])
        }
        #if DEBUG
        // `-previewKamra add|overview` opens the sheet, `-previewKamraQuery <text>` types into the search
        .task {
            let d = UserDefaults.standard
            if let q = d.string(forKey: "previewKamraQuery") { query = q }
            guard let what = d.string(forKey: "previewKamra") else { return }
            try? await Task.sleep(for: .seconds(1))
            if what == "add" { adding = true } else if what == "overview" { overview = true }
        }
        #endif
    }

    @ViewBuilder private var head: some View {
        if typing || !query.isEmpty {
            Text("Kamra").font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
        } else {
            PCPageLead("Kamra", scene: "kamra")
        }
    }

    // MARK: The shelf

    @ViewBuilder private var shelf: some View {
        let rows = store.shelf
        let groups = shelfCategories(rows)
        PKMSearch(prompt: "Étel vagy márka", query: $query, focus: $typing)
        if groups.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    PCChip("Mind", selected: category == nil) { category = nil }.accessibilityLabel("Mind, \(rows.count) étel")
                    ForEach(groups) { g in PCChip(g.label, selected: category == g.key) { category = g.key }.accessibilityLabel("\(g.label), \(g.count) étel") }
                }
            }
            .scrollClipDisabled()
        }
        let shown = filterShelf(rows, query: query, category: category)
        if rows.isEmpty {
            PKMNote(text: "A kamrád még üres. Vegyél fel egy ételt vonalkóddal, címkefotóval, linkkel vagy kézzel.", action: "Felveszek egyet", symbol: "plus") { adding = true }
        } else if shown.isEmpty {
            PKMNote(text: "Ilyet nem találok a kamrádban.")
        } else {
            LazyVStack(spacing: 14) { ForEach(shown, id: \.rowKey) { card($0) } }
        }
        if trimmed.count >= 2 { catalog }
    }

    // MARK: The shared catalog

    @ViewBuilder private var catalog: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("A közös katalógusból")
            if catalogDown {
                PKMNote(text: "A katalógust most nem érem el, csak a kamrád találatait látod.")
            } else if searching, catalogOnly(hits, shelf: store.shelf).isEmpty {
                PKMBones(count: 2)
            } else {
                let found = catalogOnly(hits, shelf: store.shelf)
                if found.isEmpty {
                    PKMNote(text: "A katalógusban sincs ilyen, de felveheted.", action: "Felveszek egyet", symbol: "plus") { adding = true }
                } else {
                    LazyVStack(spacing: 14) { ForEach(found, id: \.rowKey) { card($0) } }
                }
            }
        }
    }

    private func searchCatalog() async {
        let q = trimmed
        guard q.count >= 2, let food = store.currentFood ?? food else { hits = []; searching = false; catalogDown = false; return }
        searching = true; catalogDown = false
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do {
            let rows = try await food.pantry(query: q)
            guard !Task.isCancelled else { return }
            hits = rows.filter { $0.kind == "food" }
        } catch {
            guard !Task.isCancelled else { return }
            hits = []; catalogDown = true
        }
        searching = false
    }

    private func reload() async {
        guard let food = store.currentFood ?? food else { return }
        await store.loadShelf(food: food)
    }

    // MARK: A food

    private func card(_ r: PantryRow) -> some View {
        PKMFoodCard(row: r, points: store.shelfPoints(r), profile: store.profile) { typing = false; onOpen(r) }
    }
}

/// **A shelf food as its own card**: its food group's drawing, its name and brand, Atlas's score, and the four values.
/// Only what asks for a look becomes a mark: an estimate, or one of his allergens. The rest is on the food's page.
struct PKMFoodCard: View {
    let row: PantryRow
    let points: Int?
    let profile: SensitivityProfile?
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var flags: [DraftBadge] { if case .flagged(let b) = pantrySensitivity(row, profile: profile) { b } else { [] } }
    private var hasFacts: Bool { row.kcal != nil || row.proteinG != nil || row.carbsG != nil || row.fatG != nil }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                if typeSize.isAccessibilitySize {
                    HStack { PMealGroupArt(category: row.category, size: 52); Spacer(minLength: 8); seal }
                    title
                } else {
                    HStack(spacing: 12) {
                        PMealGroupArt(category: row.category, size: 52)
                        title.frame(maxWidth: .infinity, alignment: .leading)
                        seal
                    }
                }
                if hasFacts { PMealMacroTiles(kcal: row.kcal, p: row.proteinG, c: row.carbsG, f: row.fatG) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pcCard(padding: 14) { PCRaised(radius: PC.tileRadius).contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)) }
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(row, points: points, profile: profile))
        .accessibilityHint("Megnyitja az étel oldalát")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var seal: some View { if let points { PEtelScoreSeal(score: points, size: 46) } }

    private var title: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(row.name).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
            NKFlowRow(spacing: 6, rowSpacing: 6) {
                PCStatusPill(hasFacts ? shelfBasis(row) : "nincs tápérték-adat", hue: .neutral)
                if let brand = row.brand, !brand.isEmpty { PCStatusPill(brand, hue: .neutral) }
                if kamraShowsEstimate(row) { PCStatusPill("becsült", hue: .food) }
                ForEach(flags) { PMealBadge(badge: pkmPlainMark($0)) }
            }
        }
    }

    /// Everything the old row said, in one sentence: also what the card leaves to the food's page.
    static func spoken(_ r: PantryRow, points: Int?, profile: SensitivityProfile?) -> String {
        var parts = [r.name]
        if let b = r.brand, !b.isEmpty { parts.append(b) }
        parts.append(NewPantryFood.categoryLabel(r.category) ?? "Egyéb")
        if !r.onShelf { parts.append("a közös katalógusból") }
        if kamraShowsEstimate(r) { parts.append("becsült értékekkel") }
        parts.append(r.kcal == nil && r.proteinG == nil && r.carbsG == nil && r.fatG == nil ? "nincs tápérték-adat"
                     : "\(shelfBasis(r)): " + PMealMacroTiles.spoken(kcal: r.kcal, p: r.proteinG, c: r.carbsG, f: r.fatG))
        if let n = r.nova { parts.append("NOVA \(n)") }
        switch pantrySensitivity(r, profile: profile) {
        case .flagged(let badges): parts += badges.map(\.text)
        case .noData: parts.append("allergén: nincs adat")
        case .nothing: break
        }
        if let points { parts.append("pontszám \(points)") }
        return parts.joined(separator: ", ")
    }
}

/// **What the shelf is like as a whole**: how much of it is barely processed, one bar per group, and how many foods carry
/// a mark for him. The numbers are the old hero's (`shelfNovaMix`).
struct PKMShelfOverview: View {
    let rows: [PantryRow]
    let profile: SensitivityProfile?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let mix = shelfNovaMix(rows)
        PCSheetPage("Milyen a kamrád", closeLabel: "Kész", onClose: { dismiss() }) {
            PCWell {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(mix) { part in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(part.label.prefix(1).uppercased() + part.label.dropFirst()).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                Spacer(minLength: 8)
                                Text("\(part.count)").font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            }
                            PCBar(fraction: Double(part.count) / Double(max(1, rows.count)), hue: .food, height: 8)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(part.label): \(part.count) étel")
                    }
                }
            }
            let groups = shelfCategories(rows)
            if groups.count > 1 {
                VStack(alignment: .leading, spacing: 12) {
                    PCGroupHead("Mi van benne")
                    PCWell(padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(groups.enumerated()), id: \.element.id) { k, g in
                                if k > 0 { PCRule(inset: 16) }
                                HStack(spacing: 10) {
                                    Text(g.label).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 8)
                                    Text("\(g.count)").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(g.label): \(g.count) étel")
                            }
                        }
                    }
                }
            }
            PCSheetNote(pkmShelfWord(rows, profile: profile))
        }
    }
}
