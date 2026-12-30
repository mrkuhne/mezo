import SwiftUI
import BoopCore
import BoopDesign

/// **Bevásárlólista** in Porcelán (Átépítés 15): how much is left, then one tray per shelf of the shop; a tap ticks an
/// item. What each item is for shows on a tap of the pot in the head; the sharing and the earlier lists are there too.
/// The list, the ticks and the staples are `EvadMenuStore`'s, as in the old page (`EtelListPage`, the shared door).
struct PBevasarlasPage: View {
    let close: @MainActor @Sendable () -> Void
    let openMenu: @MainActor @Sendable () -> Void
    @Environment(EvadStore.self) private var store: EvadStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sub: Sub?
    @State private var showsMeals = false

    enum Sub: String, Identifiable { case past, staples; var id: String { rawValue } }

    var body: some View {
        PEOPage(onClose: close) {
            if let l = store?.menu.list {
                PCRoundButton("fork.knife", label: showsMeals ? "Elrejtem, melyik ételhez kell" : "Megmutatom, melyik ételhez kell",
                              filled: showsMeals, size: 40) { showsMeals.toggle() }
                ShareLink(item: evadShareText(l)) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 16, weight: .semibold)).foregroundStyle(PC.ink)
                        .frame(width: 40, height: 40).background { Circle().fill(.clear).background { PCRaised(radius: 20) } }
                }
                .buttonStyle(PCPlain())
                .accessibilityLabel("Megosztom a listát")
            }
            PCRoundButton("clock.arrow.circlepath", label: "Korábbi listák", size: 40) { sub = .past }
        } content: {
            PCPageLead("Bevásárlólista", scene: "bevasarlas")
            if let menu = store?.menu { content(menu) }
        }
        // On the page, not on its content: a changing state would start (and cut off) a second load.
        .task(id: store == nil) { await store?.menu.loadList() }
        .refreshable { await store?.menu.loadList(force: true) }
        .navigationDestination(item: $sub) { s in
            Group {
                switch s {
                case .past: PKMPastListsPage(close: { sub = nil })
                case .staples: PKMStaplesPage(close: { sub = nil })
                }
            }
            .environment(store)
            .vkPage()
        }
        #if DEBUG
        // `-previewListSub past|staples` opens that page, `-previewListMeals YES` shows what each item is for
        .task {
            let d = UserDefaults.standard
            if d.bool(forKey: "previewListMeals") { showsMeals = true }
            guard let s = d.string(forKey: "previewListSub").flatMap(Sub.init(rawValue:)) else { return }
            try? await Task.sleep(for: .seconds(1)); sub = s
        }
        #endif
    }

    @ViewBuilder private func content(_ menu: EvadMenuStore) -> some View {
        if let l = menu.list {
            if let age = menu.listAgeText { PEONote(text: "Most nincs net, ez a \(age) lista.") }
            lead(l)
            if let problem = menu.actionProblem { PMealProblem(text: problem) }
            let gone = evadChangedItems(l).filter(\.removed)
            if !gone.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    PCCalmCard("Már nem kell", icon: "basket.fill", hue: .food, pressed: true) {
                        VStack(spacing: 0) {
                            ForEach(Array(gone.enumerated()), id: \.element.id) { k, i in
                                if k > 0 { PCRule(inset: 16) }
                                Text(i.name).font(PCFont.body).foregroundStyle(PC.ink3).strikethrough()
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 12)
                                    .accessibilityLabel("\(i.name), már nem kell")
                            }
                        }
                    }
                    PCSheetNote("A hét közbeni módosítás után.")
                }
            }
            ForEach(evadShelfGroups(l), id: \.key) { g in
                VStack(alignment: .leading, spacing: 12) {
                    PCCalmCard(g.title, icon: "basket.fill", hue: .food) {
                        ForEach(Array(g.items.enumerated()), id: \.element.id) { k, item in
                            if k > 0 { PCRule(inset: 58) }
                            row(item, menu)
                        }
                    }
                }
            }
            staples(l, menu)
        } else if menu.listMissing {
            PCTile(tint: .food, lead: true) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Ha jóváhagyod a heti menüt, itt lesz a bevásárlólista.").font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text("Összeadom a hozzávalókat, és a bolt polcai szerint csoportosítom őket.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    PCPrimaryButton("Megnyitom a menüt", symbol: "calendar") { openMenu() }
                }
            }
        } else if let p = menu.listProblem {
            PKMNote(text: evadErrorText(p), action: "Újra", symbol: "arrow.clockwise") { Task { await menu.loadList(force: true) } }
        } else {
            PKMBones(count: 3, tiles: false)
        }
    }

    private func lead(_ l: EvadShoppingList) -> some View {
        let b = pkmBasket(l)
        return PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .food, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                Text(evadWeekRange(l.weekStart)).font(PCFont.group).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(b.done)").font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink).contentTransition(.numericText())
                    Text("/ \(b.all) a kosárban").font(PCFont.number(18, .medium, relativeTo: .title3)).foregroundStyle(PC.ink2)
                    Spacer(minLength: 0)
                }
                PCBar(fraction: b.all == 0 ? 0 : Double(b.done) / Double(b.all), hue: .food, height: 10)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bevásárlólista, \(evadWeekRange(l.weekStart)) \(b.done) a \(b.all) tételből a kosárban. \(pkmBasketLine(done: b.done, all: b.all))")
    }

    private func row(_ item: EvadShoppingItem, _ menu: EvadMenuStore) -> some View {
        Button { Task { await menu.toggle(item) } } label: {
            PKMListRow(item: item, showsMeals: showsMeals)
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PKMListRow.spoken(item))
        .accessibilityValue(item.checked ? "megvan" : "még kell")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Staples

    @ViewBuilder private func staples(_ l: EvadShoppingList, _ menu: EvadMenuStore) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCGroupHead("Szokásos tételek")
            if !l.staples.isEmpty {
                PCSheetNote("Koppints arra, ami kell.")
                NKFlowRow(spacing: 8, rowSpacing: 8) {
                    ForEach(l.staples) { chip in
                        PCChip(chip.name, selected: chip.onList) { Task { await menu.toggleStaple(chip) } }
                            .disabled(menu.busy)
                            .accessibilityValue(chip.onList ? "a listán" : "nincs a listán")
                    }
                }
            }
            PCSecondaryButton("Szerkesztem", symbol: "pencil") { sub = .staples }
                .accessibilityLabel("Szerkesztem a szokásos tételeket")
        }
    }
}

/// One item of a list: the tick, the name (crossed out once it is in the basket), the amount.
struct PKMListRow: View {
    let item: EvadShoppingItem
    var showsMeals = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            PKMTick(on: item.checked)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(PCFont.bodyStrong).foregroundStyle(item.checked ? PC.ink3 : PC.ink).strikethrough(item.checked)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    if item.changed { PCStatusPill("változott", hue: .load) }
                    if showsMeals, !item.forRecipes.isEmpty {
                        Text(item.forRecipes.joined(separator: ", ")).font(PCFont.footnote).foregroundStyle(PC.ink2)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let a = item.amountText {
                    Text(a).font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(item.checked ? PC.ink3 : PC.ink2)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 54)
        .contentShape(Rectangle())
    }

    static func spoken(_ i: EvadShoppingItem) -> String {
        [i.name, i.amountText, i.changed ? "változott" : nil, i.forRecipes.isEmpty ? nil : "ehhez kell: " + i.forRecipes.joined(separator: ", ")]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// **Korábbi listák**: every approved week's list, newest first; a card opens it to read.
struct PKMPastListsPage: View {
    let close: @MainActor @Sendable () -> Void
    @Environment(EvadStore.self) private var store: EvadStore?
    @State private var lists: [EvadShoppingListSummary]?
    /// Opened by item, never by a flag: this page was itself pushed (`kanon.md` §10, `mezo-r36n9.421.60`).
    @State private var open: Opened?

    struct Opened: Hashable, Identifiable {
        let list: EvadShoppingList
        var id: String { list.weekStart }
        static func == (a: Self, b: Self) -> Bool { a.id == b.id }
        func hash(into h: inout Hasher) { h.combine(id) }
    }
    @State private var problem: String?

    var body: some View {
        PEtelBackPage(title: "Korábbi listák", scene: "naptar", onClose: close) {
            if let problem { PKMNote(text: problem, action: "Újra", symbol: "arrow.clockwise") { Task { await load() } } }
            if let lists {
                if lists.isEmpty {
                    PKMNote(text: "Még nincs korábbi listád. Az első a heti menü jóváhagyásakor készül.")
                } else {
                    VStack(spacing: 12) { ForEach(lists) { card($0) } }
                }
            } else if problem == nil {
                PKMBones(count: 3, tiles: false)
            }
        }
        .task { if lists == nil { await load() } }
        .navigationDestination(item: $open) { o in PKMPastListPage(list: o.list, close: { open = nil }).vkPage() }
    }

    private func card(_ s: EvadShoppingListSummary) -> some View {
        Button { show(s.weekStart) } label: {
            PCTile(padding: 14) {
                HStack(spacing: 14) {
                    PCGlyphSeat("cart.fill", hue: .food, size: 44)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(evadWeekRange(s.weekStart)).font(PCFont.tile).foregroundStyle(PC.ink)
                        PCBar(fraction: s.itemCount == 0 ? 0 : Double(s.checkedCount) / Double(s.itemCount), hue: .food, height: 6)
                    }
                    Text("\(s.checkedCount) / \(s.itemCount)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(evadWeekRange(s.weekStart)) \(s.itemCount) tétel, \(s.checkedCount) megvéve")
        .accessibilityHint("Megnyitja a hét listáját")
        .accessibilityAddTraits(.isButton)
    }

    private func load() async {
        guard let menu = store?.menu else { return }
        problem = nil
        do throws(PlanFetchError) { lists = try await menu.pastLists() } catch { problem = evadErrorText(error) }
    }

    private func show(_ weekStart: String) {
        guard let menu = store?.menu else { return }
        problem = nil
        Task { do throws(PlanFetchError) { open = Opened(list: try await menu.list(weekStart: weekStart)) } catch { problem = evadErrorText(error) } }
    }
}

/// One earlier week's list, to read only: pressed in, nothing to tick.
struct PKMPastListPage: View {
    let list: EvadShoppingList
    let close: () -> Void

    var body: some View {
        PEtelBackPage(title: evadWeekRange(list.weekStart), onClose: close) {
            ForEach(evadShelfGroups(list), id: \.key) { g in
                VStack(alignment: .leading, spacing: 12) {
                    PCCalmCard(g.title, icon: "basket.fill", hue: .food, pressed: true) {
                        VStack(spacing: 0) {
                            ForEach(Array(g.items.enumerated()), id: \.element.id) { k, i in
                                if k > 0 { PCRule(inset: 58) }
                                PKMListRow(item: i)
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel(PKMListRow.spoken(i) + (i.checked ? ", megvetted" : ", nem vetted meg"))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// **Szokásos tételek**: what he always needs at home; offered on every list, joining it only on his tap.
struct PKMStaplesPage: View {
    let close: @MainActor @Sendable () -> Void
    @Environment(EvadStore.self) private var store: EvadStore?
    @State private var names: [String]?
    @State private var draft = ""
    @State private var problem: String?
    @State private var saving = false
    @FocusState private var typing: Bool

    var body: some View {
        PEtelBackPage(title: "Szokásos tételek", scene: typing ? nil : "kamra", onClose: close) {
            if let problem {
                if names == nil { PKMNote(text: problem, action: "Újra", symbol: "arrow.clockwise") { Task { await load() } } } else { PMealProblem(text: problem) }
            }
            if let names {
                HStack(spacing: 10) {
                    PCWell(padding: 0) {
                        TextField("", text: $draft, prompt: Text("Új tétel, például tojás").foregroundStyle(PC.ink3))
                            .font(PCFont.body).foregroundStyle(PC.ink).focused($typing).submitLabel(.done).onSubmit(add)
                            .padding(.horizontal, 16).frame(minHeight: 52).accessibilityLabel("Új tétel")
                    }
                    PCRoundButton("plus", label: "Hozzáadom", filled: pkmStaple(draft, in: names) != nil, size: 50, action: add)
                }
                if names.isEmpty {
                    PKMNote(text: "Még nincs szokásos tételed.")
                } else {
                    PCTray {
                        ForEach(Array(names.enumerated()), id: \.element) { k, n in
                            if k > 0 { PCRule(inset: 18) }
                            HStack(spacing: 10) {
                                Text(n).font(PCFont.bodyStrong).foregroundStyle(PC.ink).frame(maxWidth: .infinity, alignment: .leading)
                                PCRoundButton("xmark", label: "\(n) törlése", size: 34) { self.names?.removeAll { $0 == n } }
                            }
                            .padding(.leading, 18).padding(.trailing, 10).padding(.vertical, 8)
                        }
                    }
                }
                PCPrimaryButton(saving ? "Mentem…" : "Mentem", symbol: "checkmark", action: save).disabled(saving)
            } else if problem == nil {
                PKMBones(count: 2, tiles: false)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await load() }
    }

    private func load() async {
        guard names == nil, let menu = store?.menu else { return }
        problem = nil
        do throws(PlanFetchError) { names = try await menu.staples().names } catch { problem = evadErrorText(error) }
    }

    private func add() {
        if let names, let n = pkmStaple(draft, in: names) { self.names = names + [n] }
        draft = ""
    }

    private func save() {
        guard let menu = store?.menu, let names else { return }
        saving = true; problem = nil
        Task {
            do throws(PlanFetchError) { try await menu.putStaples(names); close() } catch { problem = evadErrorText(error) }
            saving = false
        }
    }
}
