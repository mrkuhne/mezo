import SwiftUI
import BoopCore
import BoopDesign

/// **The food search in Porcelán** (row 12, `mezo-r36n9.421.17`): the same lists, modes, filters and routes as
/// `KajaSearchPage` (results from the shared `KajaSearch`). The typed text sits in a pressed-in well; the four modes
/// are one raised tray with the chosen one pressed in, as the bottom menu; the filters are chips. The field, the modes
/// and the filters stay pinned while the results scroll under them. A row opens the thing itself (recipe page, pantry
/// item), its „+" logs it. The list is lazy, in trays of a dozen rows.
struct PEtelSearchPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let onClose: () -> Void
    let onLog: (MealStart) -> Void
    var onOpenRecipe: (UUID) -> Void = { _ in }
    var onOpenPantry: (PantryRow) -> Void = { _ in }
    @Environment(\.foodClient) private var food
    @State private var mode = KajaSearch.Mode.all
    @State private var query = ""
    @State private var filters: Set<KajaSearch.Filter> = []
    @State private var lists = KajaSearch.Lists()
    @State private var loading = true
    @FocusState private var typing: Bool
    /// The field and its rows have reached the top and stay there: only then do they need a ground behind them.
    @State private var pinned = false

    private static let trayRows = 12

    var body: some View {
        let items = KajaSearch.items(mode: mode, filters: filters, query: query, recipes: lists.recipes, usuals: lists.usuals,
                                     pantry: lists.pantry)
        let trays = stride(from: 0, to: items.count, by: Self.trayRows).map { Array(items[$0..<min($0 + Self.trayRows, items.count)]) }
        // the figure steps out while he types or once there is a query (kanon §6)
        PEtelBackPage(title: "Keresés", scene: typing || !query.isEmpty ? nil : "foto", onClose: onClose) {
            LazyVStack(alignment: .leading, spacing: PC.gap, pinnedViews: [.sectionHeaders]) {
                Section {
                    if loading && items.isEmpty {
                        bones
                    } else if items.isEmpty {
                        Text(KajaSearch.emptyLine(failed: lists.failed, query: query))
                            .font(PCFont.body).foregroundStyle(PC.ink3).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 32)
                    }
                    ForEach(Array(trays.enumerated()), id: \.offset) { _, tray in
                        PCTray {
                            ForEach(Array(tray.enumerated()), id: \.element.id) { i, item in
                                if i > 0 { PCRule(inset: 66) }
                                row(item)
                            }
                        }
                    }
                } header: {
                    controls
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .task {
            let l = await KajaSearch.load(food)
            lists = l
            loading = false
        }
        .task(id: query) {
            guard let food, !query.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            if let p = try? await food.pantry(query: query) { lists.pantry = p }
        }
    }

    // MARK: The pinned field, modes and filters

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCWell(padding: 0, radius: 22) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.body.weight(.semibold)).foregroundStyle(PC.ink3)
                        .accessibilityHidden(true)
                    TextField("", text: $query, prompt: Text("Recept, étel, termék").foregroundStyle(PC.ink3))
                        .foregroundStyle(PC.ink).submitLabel(.search).focused($typing)
                        .accessibilityLabel("Keresés")
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").font(.body).foregroundStyle(PC.ink3)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress(tick: false))
                        .accessibilityLabel("Törlés")
                    }
                }
                .padding(.leading, 16).padding(.trailing, 4).frame(minHeight: 50)
            }
            .pcNarrow()   // a field is a control: it keeps the margin (`PCWide`)
            modes
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(KajaSearch.Filter.allCases, id: \.self) { c in
                        let on = filters.contains(c)
                        PCChip(c.rawValue, selected: on) { if on { filters.remove(c) } else { filters.insert(c) } }
                    }
                }
                .padding(.horizontal, PC.margin).padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -PC.margin)
        }
        .padding(.top, 4).padding(.bottom, 10)
        .background { PCHeadFloor().padding(.horizontal, -PC.margin).padding(.top, -80).opacity(pinned ? 1 : 0).allowsHitTesting(pinned) }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView(axis: .vertical)).minY } action: { y in
            let p = y < 2
            if p != pinned { pinned = p }
        }
    }

    /// One of four, as the bottom menu: one raised tray, the chosen mode pressed in, in the Étel hue. At accessibility
    /// sizes the four stand two by two, so every name reads whole.
    private var modes: some View {
        let all = KajaSearch.Mode.allCases
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 4) {
                    HStack(spacing: 4) { ForEach(all.prefix(2), id: \.self) { modeButton($0) } }
                    HStack(spacing: 4) { ForEach(all.dropFirst(2), id: \.self) { modeButton($0) } }
                }
            } else {
                HStack(spacing: 4) { ForEach(all, id: \.self) { modeButton($0) } }
            }
        }
        .padding(5)
        .background { PCRaised(radius: 25) }
        .sensoryFeedback(.selection, trigger: mode)
    }

    private func modeButton(_ m: KajaSearch.Mode) -> some View {
        let on = mode == m
        return Button { mode = m } label: {
            Text(m.rawValue).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(on ? PCHue.food.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background { if on { PCPressed(radius: 20, tint: .food) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: A result

    private func row(_ item: KajaSearch.Item) -> some View {
        let open: (() -> Void)? = switch item.kind {
        case .recipe(let r): { onOpenRecipe(r.id) }
        case .pantry(let p): { onOpenPantry(p) }
        case .usual: nil
        }
        return HStack(spacing: 4) {
            Button { if let open { open() } else if let s = item.start { onLog(s) } } label: {
                HStack(spacing: 12) {
                    PCGlyphSeat(Self.glyph(item.kind), hue: .food, size: 38)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).multilineTextAlignment(.leading)
                        Text(item.sub).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(2).multilineTextAlignment(.leading)
                        if !item.macros.isEmpty {
                            HStack(spacing: 10) {
                                ForEach(item.macros, id: \.0) { m in macro(m.0, m.1) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 16).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .disabled(open == nil && item.start == nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(KajaSearch.spoken(item))
            .accessibilityHint(open != nil ? "Megnyitja: megnézheted és szerkesztheted" : (item.start != nil ? "Rögzítem" : ""))
            .accessibilityAddTraits(.isButton)
            if let s = item.start {
                PCRoundButton("plus", label: "\(item.title) rögzítése", size: 36) { onLog(s) }
                    .padding(.trailing, 8)
            }
        }
        .frame(minHeight: 56)
    }

    private func macro(_ m: DayMacro, _ amount: Double) -> some View {
        HStack(spacing: 3) {
            PEtelMacroIcon(macro: m, size: 15)
            Text("\(Int(amount.rounded())) \(m.unit)").monospacedDigit().foregroundStyle(PC.ink2)
        }
        .font(.system(.caption, design: .rounded).weight(.semibold))
        .fixedSize()
    }

    static func glyph(_ kind: KajaSearch.Kind) -> String {
        switch kind {
        case .recipe: "text.book.closed.fill"
        case .usual: "clock.arrow.circlepath"
        case .pantry: "cabinet.fill"
        }
    }

    private var bones: some View {
        PCTray {
            ForEach(0..<6, id: \.self) { i in
                if i > 0 { PCRule(inset: 66) }
                HStack(spacing: 12) {
                    PCBone(width: 38, height: 38, radius: 19)
                    VStack(alignment: .leading, spacing: 8) { PCBone(width: 170); PCBone(width: 110, height: 10) }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a listát")
    }
}
