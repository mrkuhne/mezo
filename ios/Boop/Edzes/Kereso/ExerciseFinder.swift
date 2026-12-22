import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The shared exercise finder (mezo-r36n9.372)

// One finder for Egyedi edzés, the mezociklus day and the swap during a workout (spec
// `2026-12-10-boop-gyakorlatkereso-design.md`, approved spike `spike/boop-gyakorlatkereso`). The sheets that open it
// feed it data and turn its picks into their own add / replace / swap calls; it ranks nothing — the order of the
// Ajánlom cards is the server's, the rest is `finderSections`.

struct FinderConfig {
    let mode: FinderMode
    let eyebrow: String
    let title: String
    /// Replace modes: the row being replaced, pinned under the title.
    var outgoing: FinderItem? = nil
    /// „Ma terv: 3 × 8 · legutóbb 80 kg × 8".
    var outgoingLine: String? = nil
    /// Muscle groups the week is short of: a „kevés" badge on their chip (mezociklus add).
    var underBandGroups: Set<String> = []
    var suggestedHeader: String = "Ajánlom"
}

struct ExerciseFinder<Top: View>: View {
    let config: FinderConfig
    let items: [FinderItem]
    let history: FinderHistory
    let suggestions: [FinderSuggestion]
    let suggestionsFailed: Bool
    let loading: Bool
    let excludedIds: Set<UUID>
    let excludedNames: Set<String>
    let lacks: (FinderItem) -> Bool
    /// The server said it hurt last time: a quiet „legutóbb fájt" on the row (never hidden).
    let hurt: (FinderItem) -> Bool
    /// The catalogue could not be read (offline, server error): a note instead of the endless spinner.
    let unreachable: Bool
    /// A line that must stay in sight while a pick is being saved or after it failed („Cserélem…", the problem).
    let notice: String?
    @Binding var filters: FinderFilters
    let busy: Bool
    /// Single modes: one id. Add mode: the selection in pick order.
    let onPick: ([UUID]) -> Void
    let top: Top

    /// Which face shows: the app-wide switch; a test hosts the Porcelán one without flipping it.
    var porcelain = PorcelanLook.on
    @State var selection = FinderSelection()
    @State var path: [UUID] = []
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 176
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    init(config: FinderConfig, items: [FinderItem], history: FinderHistory, suggestions: [FinderSuggestion],
         suggestionsFailed: Bool, loading: Bool = false, excludedIds: Set<UUID> = [], excludedNames: Set<String> = [],
         lacks: @escaping (FinderItem) -> Bool = { _ in false }, hurt: @escaping (FinderItem) -> Bool = { _ in false },
         unreachable: Bool = false, notice: String? = nil, filters: Binding<FinderFilters>, busy: Bool = false,
         initialSelection: [UUID] = [], onPick: @escaping ([UUID]) -> Void, @ViewBuilder top: () -> Top) {
        self.config = config; self.items = items; self.history = history; self.suggestions = suggestions
        self.suggestionsFailed = suggestionsFailed; self.loading = loading; self.excludedIds = excludedIds
        self.excludedNames = excludedNames; self.lacks = lacks; self.hurt = hurt; self.unreachable = unreachable
        self.notice = notice; _filters = filters; self.busy = busy
        self.onPick = onPick; self.top = top()
        _selection = State(initialValue: FinderSelection(initialSelection))
    }

    var result: FinderResult { result(for: filters) }
    /// The sections for given filters: the Porcelán face passes its own live binding's value, because a binding read
    /// through a stored copy of this view hands back the value of its last update.
    func result(for filters: FinderFilters) -> FinderResult {
        finderSections(items: items, history: history, filters: filters, excludedIds: excludedIds,
                       excludedNames: excludedNames, suggestions: suggestions, lacks: lacks)
    }
    var byId: [UUID: FinderItem] {
        Dictionary((items + [config.outgoing].compactMap { $0 }).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        // Átépítés 17: the Porcelán face (`Porcelan/EdzesAloldalak/PExerciseFinder.swift`) — the same inputs, the same
        // selection and path, the same `finderSections`; only the face differs.
        if porcelain {
            PExerciseFinder(finder: self, selection: $selection, path: $path, filters: $filters)
        } else {
            classicBody
        }
    }

    private var classicBody: some View {
        NavigationStack(path: $path) {
            let r = result
            ZStack(alignment: .bottom) {
                VK.ground.ignoresSafeArea()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        hero
                        Section {
                            VStack(alignment: .leading, spacing: 0) { content(r) }
                                .padding(.horizontal, 16)
                                .padding(.bottom, (config.mode.isMulti && !selection.isEmpty ? 120 : 40) + (notice == nil ? 0 : 60))
                        } header: {
                            filterBar(r)
                        }
                    }
                }
                .scrollDismissesKeyboard(.immediately)
                VStack(spacing: 0) {
                    if let notice { noticeBar(notice) }
                    if config.mode.isMulti && !selection.isEmpty { selectionBar }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let item = byId[id] {
                    FinderDetail(item: item, record: history.of(id), mode: config.mode,
                                 selected: selection.contains(id), disabled: busy, notice: notice) {
                        if config.mode.isMulti { toggle(id); path.removeLast() } else { onPick([id]) }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(config.eyebrow).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                    Text(config.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PCHeadFigure("terem", height: 120, maxWidth: 120, melts: true).padding(.trailing, 44).padding(.top, -40)
            }
            if let out = config.outgoing {
                outgoingCard(out).padding(.top, 14)
            }
            top.padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 20)
        .padding(.trailing, 0)
        .background { VKHeroPanel(tone: .terheles) }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44).background(Circle().fill(VK.fg.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .padding(.top, 12).padding(.trailing, 14)
            .accessibilityLabel("Bezárás")
        }
    }

    private func outgoingCard(_ item: FinderItem) -> some View {
        HStack(spacing: 12) {
            FinderThumb(item: item, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text("Ezt cseréled").font(.caption.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(item.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let line = config.outgoingLine {
                    Text(line).font(.caption.monospacedDigit()).foregroundStyle(VK.terheles2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.28)))
        .accessibilityElement(children: .combine)
    }

    // MARK: Pinned search + muscle chips

    private func filterBar(_ r: FinderResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(VK.ink3).accessibilityHidden(true)
                TextField("", text: $filters.query, prompt: Text("Keresés név vagy izom szerint").foregroundStyle(VK.ink3))
                    .foregroundStyle(VK.ink).autocorrectionDisabled().textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .accessibilityLabel("Keresés")
                if !filters.query.isEmpty {
                    Button { filters.query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(VK.ink3).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Keresés törlése")
                }
            }
            .padding(.horizontal, 14).frame(minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.fg.opacity(0.09)))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SubMuscles.groups) { g in
                        chip(g.name, on: filters.groups.contains(g.id),
                             badge: config.underBandGroups.contains(g.id) ? "kevés" : nil) { toggleGroup(g) }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)

            let open = SubMuscles.groups.filter { filters.groups.contains($0.id) && $0.parts.count > 1 }
            if !open.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(open) { g in
                            ForEach(g.parts) { p in
                                partChip(g.standalone ? p.short : "\(g.name) · \(p.short)", on: filters.parts.contains(p.id)) {
                                    if filters.parts.contains(p.id) { filters.parts.remove(p.id) } else { filters.parts.insert(p.id) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.horizontal, -16)
            }

            summaryLine(r)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
        .background(VK.ground.opacity(0.97))
        .overlay(alignment: .bottom) { Rectangle().fill(VK.hairline).frame(height: 0.5) }
    }

    private func toggleGroup(_ g: SubMuscles.Group) {
        if filters.groups.contains(g.id) {
            filters.groups.remove(g.id)
            filters.parts.subtract(g.parts.map(\.id))
        } else {
            filters.groups.insert(g.id)
        }
    }

    private func summaryLine(_ r: FinderResult) -> some View {
        let words = SubMuscles.groups.filter { filters.groups.contains($0.id) }.map(\.name)
            + (filters.gymOnly ? ["a termedben"] : []) + (filters.doneOnly ? ["csináltad már"] : [])
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(r.shownCount) gyakorlat" + (words.isEmpty ? "" : " · " + words.joined(separator: ", ")))
                .font(.caption.weight(.medium)).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if filters.isNarrowed {
                Button("Szűrők törlése") {
                    filters.query = ""; filters.groups = []; filters.parts = []; filters.doneOnly = false
                }
                .font(.caption.weight(.semibold)).foregroundStyle(VK.terheles2)
                .frame(minHeight: 44).contentShape(Rectangle())
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func chip(_ title: String, on: Bool, badge: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title).font(.subheadline.weight(.medium))
                if let badge {
                    Text(badge).font(.caption2.weight(.semibold)).foregroundStyle(on ? VK.terheles : VK.terheles2)
                }
            }
            .foregroundStyle(on ? VK.ground : VK.fg)
            .padding(.horizontal, 15).frame(minHeight: 44)
            .background(Capsule().fill(on ? VK.fg : VK.fg.opacity(0.08)))
            .overlay(Capsule().strokeBorder(VK.fg.opacity(on ? 0 : 0.16), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func partChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.footnote.weight(.medium)).lineLimit(1)
                .foregroundStyle(on ? VK.ground : VK.ink2)
                .padding(.horizontal, 12).frame(minHeight: 44)
                .background(Capsule().fill(on ? VK.terheles2 : VK.fg.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func toggleChip(_ title: String, on: Binding<Bool>) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            HStack(spacing: 6) {
                PCSymbol(on.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(on.wrappedValue ? VK.terheles2 : VK.ink3)
                Text(title).font(.footnote.weight(.medium)).foregroundStyle(VK.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(Capsule().fill(VK.fg.opacity(on.wrappedValue ? 0.12 : 0.05)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on.wrappedValue ? .isSelected : [])
    }

    // MARK: Sections

    @ViewBuilder private func content(_ r: FinderResult) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { toggles }
            VStack(alignment: .leading, spacing: 8) { toggles }
        }
        .padding(.top, 14)

        if suggestionsFailed {
            Text("Most nem érem el az ajánlásokat — a teljes listából választhatsz.")
                .font(.footnote).foregroundStyle(VK.ink2).padding(.top, 14)
                .fixedSize(horizontal: false, vertical: true)
        }

        if items.isEmpty && (loading || !unreachable) {
            VKSkeleton("Töltöm a gyakorlatokat") {
                VStack(spacing: 20) {
                    ForEach(0..<6, id: \.self) { _ in
                        HStack(spacing: 12) {
                            VKBone(46, height: 46, radius: 12)
                            VStack(alignment: .leading, spacing: 8) { VKBone(170); VKBone(110, height: 10) }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .vkShimmer()
            }
            .padding(.top, 20)
        } else if items.isEmpty {
            Text("A gyakorlatlistát most nem érem el. Próbáld újra, ha lesz internet.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 28)
        } else if r.sections.isEmpty {
            emptyState(r).padding(.top, 16)
        } else {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(r.sections) { section in sectionView(section) }
                if filters.gymOnly && r.hiddenByGym > 0 { hiddenLine(r.hiddenByGym) }
            }
            .padding(.top, 16)
        }
    }

    @ViewBuilder private var toggles: some View {
        toggleChip("Ami a termemben van", on: $filters.gymOnly)
        toggleChip("Csináltam már", on: $filters.doneOnly)
    }

    @ViewBuilder private func sectionView(_ s: FinderSection) -> some View {
        switch s.kind {
        case .suggested:
            VStack(alignment: .leading, spacing: 10) {
                label(config.suggestedHeader)
                NKCarousel(s.items, hue: .mozgas, height: cardHeight) { item in
                    Button { tapCard(item.id) } label: {
                        FinderSuggestionCard(item: item, suggestion: suggestions.first { $0.id == item.id },
                                             record: history.of(item.id), mode: config.mode,
                                             selected: selection.contains(item.id))
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
                .padding(.horizontal, -16)
            }
        case .recent:
            VStack(alignment: .leading, spacing: 8) {
                label("Legutóbb csináltad")
                ForEach(s.items) { row($0) }
            }
        case .group(let g):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    label(SubMuscles.groups.first { $0.id == g }?.name ?? "Egyéb")
                    Spacer()
                    Text("\(s.items.count)").font(.caption.monospacedDigit()).foregroundStyle(VK.ink3)
                        .accessibilityLabel("\(s.items.count) gyakorlat")
                }
                ForEach(s.items) { row($0) }
            }
        }
    }

    private func label(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).accessibilityAddTraits(.isHeader)
    }

    private func row(_ item: FinderItem) -> some View {
        FinderRowView(item: item, record: history.of(item.id), mode: config.mode, selected: selection.contains(item.id),
                      quiet: lacks(item) ? "nincs hozzá eszközöd" : hurt(item) ? "legutóbb fájt" : nil, disabled: busy,
                      open: { path.append(item.id) },
                      pick: { config.mode.isMulti ? toggle(item.id) : onPick([item.id]) })
    }

    private func tapCard(_ id: UUID) {
        if config.mode.isMulti { toggle(id) } else { onPick([id]) }
    }

    private func hiddenLine(_ n: Int) -> some View {
        Button { filters.gymOnly = false } label: {
            (Text("\(n) gyakorlat elrejtve — nincs hozzá eszközöd ").foregroundStyle(VK.ink2)
             + Text("mutasd").foregroundStyle(VK.terheles2).fontWeight(.semibold))
                .font(.caption)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
    }

    private func emptyState(_ r: FinderResult) -> some View {
        let groupWords = SubMuscles.groups.filter { filters.groups.contains($0.id) }.map(\.name)
        var why: [String] = []
        if !filters.query.isEmpty { why.append("a „\(filters.query)” keresésre") }
        if !groupWords.isEmpty { why.append("a \(groupWords.joined(separator: ", ")) szűrővel") }
        if filters.doneOnly { why.append("a már csinált gyakorlatok között") }
        let sentence = why.isEmpty ? "Ebben a listában most nincs gyakorlat." : "\(why.joined(separator: ", ").prefix(1).uppercased())\(why.joined(separator: ", ").dropFirst()) nincs gyakorlat."
        return VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "magnifyingglass").font(.system(size: 26, weight: .semibold)).foregroundStyle(VK.terheles2)
                .accessibilityHidden(true)
            Text("Nincs találat").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
            Text(sentence).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            if filters.gymOnly && r.hiddenByGym > 0 {
                Text("\(r.hiddenByGym) gyakorlatot elrejtettem, mert nincs hozzá eszközöd.").font(.subheadline)
                    .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { emptyActions(r) }
                VStack(alignment: .leading, spacing: 8) { emptyActions(r) }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(VK.fg.opacity(0.06)))
    }

    @ViewBuilder private func emptyActions(_ r: FinderResult) -> some View {
        if !filters.groups.isEmpty {
            pill("Izomszűrő ki") { filters.groups = []; filters.parts = [] }
        }
        if !filters.query.isEmpty { pill("Keresés törlése") { filters.query = "" } }
        if filters.doneOnly { pill("Csináltam már ki") { filters.doneOnly = false } }
        if filters.gymOnly && r.hiddenByGym > 0 { pill("Mutasd az elrejtetteket") { filters.gymOnly = false } }
    }

    private func pill(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg.opacity(0.12)))
        }
        .buttonStyle(.plain)
    }

    // MARK: Selection bar (add mode)

    private var selectionBar: some View {
        HStack(spacing: 10) {
            Button { withMotion { selection.clear() } } label: {
                Text("Törlés").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 18).frame(minHeight: 54).background(Capsule().fill(VK.fg.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kijelölések törlése")
            Button { onPick(selection.ids) } label: {
                Text("\(selection.count) hozzáadása").font(.headline).foregroundStyle(VK.ground)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(VK.fg))
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityLabel("\(selection.count) gyakorlat hozzáadása")
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
        .background(VK.ground.ignoresSafeArea())
        .overlay(alignment: .top) { Rectangle().fill(VK.hairline).frame(height: 0.5) }
    }

    private func noticeBar(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.medium)).foregroundStyle(VK.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(VK.ground.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Rectangle().fill(VK.hairline).frame(height: 0.5) }
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func toggle(_ id: UUID) { withMotion { selection.toggle(id) } }

    private func withMotion(_ change: () -> Void) {
        if reduceMotion { change() } else { withAnimation(.easeInOut(duration: 0.2)) { change() } }
    }
}

extension ExerciseFinder where Top == EmptyView {
    init(config: FinderConfig, items: [FinderItem], history: FinderHistory, suggestions: [FinderSuggestion],
         suggestionsFailed: Bool, loading: Bool = false, excludedIds: Set<UUID> = [], excludedNames: Set<String> = [],
         lacks: @escaping (FinderItem) -> Bool = { _ in false }, hurt: @escaping (FinderItem) -> Bool = { _ in false },
         unreachable: Bool = false, notice: String? = nil, filters: Binding<FinderFilters>, busy: Bool = false,
         initialSelection: [UUID] = [], onPick: @escaping ([UUID]) -> Void) {
        self.init(config: config, items: items, history: history, suggestions: suggestions,
                  suggestionsFailed: suggestionsFailed, loading: loading, excludedIds: excludedIds,
                  excludedNames: excludedNames, lacks: lacks, hurt: hurt, unreachable: unreachable, notice: notice,
                  filters: filters, busy: busy,
                  initialSelection: initialSelection, onPick: onPick) { EmptyView() }
    }
}
