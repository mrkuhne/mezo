import SwiftUI
import BoopCore
import BoopDesign

/// **The exercise finder in Porcelán** (row 17): the swap during a workout, the mezociklus day's add and swap and the
/// custom workout's add all open it. The canon's long list with search (`PEtelSearchPage`, row 12): the head (title,
/// the gym scene, a round close), the outgoing exercise in a well, then one pinned header (the field in a well, the two
/// filters, the muscle chips) over a lazy list in trays. The server's suggestions lead as swipe cards with their reason
/// (owner: a swap shows why each substitute is offered), the first one the screen's tinted card. Everything is read
/// from the old finder's own inputs (`finder`); the selection and the pushed path are its state.
struct PExerciseFinder<Top: View>: View {
    let finder: ExerciseFinder<Top>
    @Binding var selection: FinderSelection
    @Binding var path: [UUID]
    /// The finder's filters as this view's own binding: read through `finder` alone, a change would not redraw the list.
    @Binding var filters: FinderFilters
    @FocusState private var typing: Bool
    @State private var pinned = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize

    private static var trayRows: Int { 12 }
    private var config: FinderConfig { finder.config }

    var body: some View {
        NavigationStack(path: $path) {
            let r = finder.result(for: filters)
            ZStack(alignment: .bottom) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        head.padding(.bottom, 14)
                        Section {
                            // Heads and trays are the lazy stack's own children, so a tray is built when it comes near.
                            content(r)
                            Color.clear.accessibilityHidden(true)
                                .frame(height: (config.mode.isMulti && !selection.isEmpty ? 120 : 40) + (finder.notice == nil ? 0 : 60))
                        } header: {
                            controls(r)
                        }
                    }
                    .padding(.horizontal, PC.margin).padding(.top, 22)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.immediately)
                .background { PCGround(lean: .pale) }
                VStack(spacing: 0) {
                    if let notice = finder.notice { noticeBar(notice) }
                    if config.mode.isMulti && !selection.isEmpty { selectionBar }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let item = finder.byId[id] {
                    PFinderDetail(item: item, record: finder.history.of(id), mode: config.mode,
                                  selected: selection.contains(id), disabled: finder.busy, notice: finder.notice) {
                        if config.mode.isMulti { toggle(id); if !path.isEmpty { path.removeLast() } } else { finder.onPick([id]) }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .environment(\.pcSkin, .edzes)
        .pcNarrow()   // a picker: its rows and cards keep the margin (`PCWide`)
    }

    // MARK: Head

    /// The title says the job; the old eyebrow („Edzés közben", „Mezociklus végéig") said it again and left.
    private var head: some View {
        let scene: String? = typing || !filters.query.isEmpty ? nil : "terem"
        return VStack(alignment: .leading, spacing: 14) {
            PCSheetHead(config.title, scene: scene, closeLabel: "Bezárás", onClose: { dismiss() })
            if let out = config.outgoing { outgoing(out) }
            finder.top
        }
    }

    private func outgoing(_ item: FinderItem) -> some View {
        PCWell {
            HStack(spacing: 12) {
                PFinderThumb(item: item, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    if let line = config.outgoingLine {
                        Text(line).font(PCFont.number(13, .medium, relativeTo: .footnote)).foregroundStyle(PAloldal.hue.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                PCSymbol("arrow.triangle.2.circlepath").font(.body.weight(.semibold)).foregroundStyle(PC.ink3)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Ezt cseréled: \(item.name)" + (config.outgoingLine.map { ", \($0)" } ?? ""))
    }

    // MARK: The pinned field, filters and muscles

    private func controls(_ r: FinderResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PCWell(padding: 0, radius: 22) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.body.weight(.semibold)).foregroundStyle(PC.ink3)
                        .accessibilityHidden(true)
                    TextField("", text: $filters.query,
                              prompt: Text("Keresés név vagy izom szerint").foregroundStyle(PC.ink3))
                        .foregroundStyle(PC.ink).autocorrectionDisabled().textInputAutocapitalization(.never)
                        .submitLabel(.search).focused($typing)
                        .accessibilityLabel("Keresés")
                        .accessibilityHint("\(r.shownCount) gyakorlat látszik")
                    if !filters.query.isEmpty {
                        Button { filters.query = "" } label: {
                            Image(systemName: "xmark.circle.fill").font(.body).foregroundStyle(PC.ink3)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PCPress(tick: false))
                        .accessibilityLabel("Keresés törlése")
                    }
                }
                .padding(.leading, 16).padding(.trailing, 4).frame(minHeight: 50)
            }
            HStack(spacing: 8) {
                chipRow {
                    PCChip("Ami a termemben van", selected: filters.gymOnly) { filters.gymOnly.toggle() }
                    PCChip("Csináltam már", selected: filters.doneOnly) { filters.doneOnly.toggle() }
                }
                // Beside the scrolling chips, so it is always in sight while something narrows the list.
                .padding(.trailing, filters.isNarrowed ? PC.margin : 0)
                // The chips fade out under the button instead of ending in a hard cut.
                .mask {
                    HStack(spacing: 0) {
                        Color.black.padding(.leading, -PC.margin).padding(.trailing, filters.isNarrowed ? 0 : -PC.margin)
                        if filters.isNarrowed {
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 18)
                        }
                    }
                    .padding(.vertical, -20)
                }
                if filters.isNarrowed {
                    PCRoundButton("xmark", label: "Szűrők törlése", size: 36) {
                        filters.query = ""; filters.groups = []; filters.parts = []; filters.doneOnly = false
                    }
                }
            }
            chipRow {
                ForEach(SubMuscles.groups) { g in
                    PFinderMuscleChip(title: g.name, on: filters.groups.contains(g.id),
                                      badge: config.underBandGroups.contains(g.id) ? "kevés" : nil) { toggleGroup(g) }
                }
            }
            let open = SubMuscles.groups.filter { filters.groups.contains($0.id) && $0.parts.count > 1 }
            if !open.isEmpty {
                chipRow {
                    ForEach(open) { g in
                        ForEach(g.parts) { p in
                            PCChip(g.standalone ? p.short : "\(g.name) · \(p.short)", selected: filters.parts.contains(p.id)) {
                                if filters.parts.contains(p.id) { filters.parts.remove(p.id) } else { filters.parts.insert(p.id) }
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 4).padding(.bottom, 10)
        .background { PCSkin.edzes.ground.padding(.horizontal, -PC.margin).padding(.top, -80).opacity(pinned ? 1 : 0) }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView(axis: .vertical)).minY } action: { y in
            let p = y < 2
            if p != pinned { pinned = p }
        }
    }

    private func chipRow(@ViewBuilder _ chips: () -> some View) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) { chips() }
                .padding(.horizontal, PC.margin).padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -PC.margin)
    }

    private func toggleGroup(_ g: SubMuscles.Group) {
        if filters.groups.contains(g.id) {
            filters.groups.remove(g.id)
            filters.parts.subtract(g.parts.map(\.id))
        } else {
            filters.groups.insert(g.id)
        }
    }

    // MARK: The list

    @ViewBuilder private func content(_ r: FinderResult) -> some View {
        if finder.suggestionsFailed {
            PCWell {
                Text("Most nem érem el az ajánlásokat: a teljes listából választhatsz.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 14)
        }
        if finder.items.isEmpty && (finder.loading || !finder.unreachable) {
            bones.padding(.top, 14)
        } else if finder.items.isEmpty {
            PCWell {
                Text("A gyakorlatlistát most nem érem el. Próbáld újra, ha lesz internet.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 14)
        } else if r.sections.isEmpty {
            emptyState(r).padding(.top, 14)
        } else {
            ForEach(r.sections) { section in sectionView(section, first: section.id == r.sections.first?.id) }
            if filters.gymOnly && r.hiddenByGym > 0 { hiddenLine(r.hiddenByGym).padding(.top, PC.groupGap) }
        }
    }

    @ViewBuilder private func sectionView(_ s: FinderSection, first: Bool) -> some View {
        switch s.kind {
        case .suggested:
            VStack(alignment: .leading, spacing: 10) {
                PCGroupHead(config.suggestedHeader)
                PCCarousel(items: s.items) { item in
                    Button { tapCard(item.id) } label: {
                        PFinderSuggestionCard(item: item, suggestion: finder.suggestions.first { $0.id == item.id },
                                              record: finder.history.of(item.id), mode: config.mode,
                                              selected: selection.contains(item.id), lead: item.id == s.items.first?.id)
                    }
                    .buttonStyle(PCPress())
                    .disabled(finder.busy).opacity(finder.busy ? 0.45 : 1)
                }
            }
            .padding(.top, first ? 14 : PC.groupGap)
        case .recent:
            shelf("Legutóbb csináltad", s.items, first: first)
        case .group(let g):
            shelf(SubMuscles.groups.first { $0.id == g }?.name ?? "Egyéb", s.items, first: first)
        }
    }

    /// A group: its name, then trays of a dozen rows (lazy). The count beside the name left the face; VoiceOver says it.
    @ViewBuilder private func shelf(_ title: String, _ items: [FinderItem], first: Bool) -> some View {
        let trays = stride(from: 0, to: items.count, by: Self.trayRows).map {
            PFinderTray(id: "\(title)-\($0)", items: Array(items[$0..<min($0 + Self.trayRows, items.count)]))
        }
        PCGroupHead(title)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title), \(items.count) gyakorlat")
            .accessibilityAddTraits(.isHeader)
            .padding(.top, first ? 14 : PC.groupGap)
        // All shelves share one lazy stack: a bare offset would repeat, and a repeated identity is not drawn.
        ForEach(trays) { tray in
            PCTray {
                VStack(spacing: 0) {
                    ForEach(Array(tray.items.enumerated()), id: \.element.id) { i, item in
                        if i > 0 { PCRule(inset: 74) }
                        row(item)
                    }
                }
            }
            .padding(.top, 10)
        }
    }

    private func row(_ item: FinderItem) -> some View {
        PFinderRow(item: item, record: finder.history.of(item.id), mode: config.mode, selected: selection.contains(item.id),
                   quiet: finder.lacks(item) ? "nincs hozzá eszközöd" : finder.hurt(item) ? "legutóbb fájt" : nil,
                   disabled: finder.busy,
                   open: { path.append(item.id) },
                   pick: { config.mode.isMulti ? toggle(item.id) : finder.onPick([item.id]) })
    }

    private func tapCard(_ id: UUID) {
        if config.mode.isMulti { toggle(id) } else { finder.onPick([id]) }
    }

    private func hiddenLine(_ n: Int) -> some View {
        PCWell {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    Text("\(n) gyakorlat elrejtve: nincs hozzá eszközöd.").font(PCFont.body).foregroundStyle(PC.ink2)
                    Spacer(minLength: 4)
                    PAloldalPill(title: "Mutasd") { filters.gymOnly = false }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(n) gyakorlat elrejtve: nincs hozzá eszközöd.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    PAloldalPill(title: "Mutasd") { filters.gymOnly = false }
                }
            }
        }
    }

    private func emptyState(_ r: FinderResult) -> some View {
        let groupWords = SubMuscles.groups.filter { filters.groups.contains($0.id) }.map(\.name)
        var why: [String] = []
        if !filters.query.isEmpty { why.append("a „\(filters.query)” keresésre") }
        if !groupWords.isEmpty { why.append("a \(groupWords.joined(separator: ", ")) szűrővel") }
        if filters.doneOnly { why.append("a már csinált gyakorlatok között") }
        let joined = why.joined(separator: ", ")
        let sentence = why.isEmpty ? "Ebben a listában most nincs gyakorlat." : "\(joined.prefix(1).uppercased())\(joined.dropFirst()) nincs gyakorlat."
        return PCWell(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nincs találat").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                Text(sentence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if filters.gymOnly && r.hiddenByGym > 0 {
                    Text("\(r.hiddenByGym) gyakorlatot elrejtettem, mert nincs hozzá eszközöd.").font(PCFont.body)
                        .foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { emptyActions(r) }
                    VStack(alignment: .leading, spacing: 8) { emptyActions(r) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func emptyActions(_ r: FinderResult) -> some View {
        if !filters.groups.isEmpty { PAloldalPill(title: "Izomszűrő ki") { filters.groups = []; filters.parts = [] } }
        if !filters.query.isEmpty { PAloldalPill(title: "Keresés törlése") { filters.query = "" } }
        if filters.doneOnly { PAloldalPill(title: "Csináltam már ki") { filters.doneOnly = false } }
        if filters.gymOnly && r.hiddenByGym > 0 { PAloldalPill(title: "Mutasd az elrejtetteket") { filters.gymOnly = false } }
    }

    private var bones: some View {
        PCTray {
            VStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { i in
                    if i > 0 { PCRule(inset: 74) }
                    HStack(spacing: 12) {
                        PCBone(width: 46, height: 46, radius: 13)
                        VStack(alignment: .leading, spacing: 8) { PCBone(width: 170); PCBone(width: 110, height: 10) }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a gyakorlatokat")
    }

    // MARK: The bottom

    private var selectionBar: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            PCSecondaryButton("Törlés") { withMotion { selection.clear() } }
                .accessibilityLabel("Kijelölések törlése")
                .fixedSize()
            PCPrimaryButton("\(selection.count) hozzáadása", symbol: "plus") { finder.onPick(selection.ids) }
                .disabled(finder.busy).opacity(finder.busy ? 0.45 : 1)
                .accessibilityLabel("\(selection.count) gyakorlat hozzáadása")
        }
        .padding(.horizontal, PC.margin).padding(.top, 12).padding(.bottom, 8)
        .background(PCSkin.edzes.ground.opacity(0.96).ignoresSafeArea())
    }

    private func noticeBar(_ text: String) -> some View {
        Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PC.margin).padding(.vertical, 14)
            .background(PCSkin.edzes.ground.opacity(0.96).ignoresSafeArea(edges: .bottom))
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func toggle(_ id: UUID) { withMotion { selection.toggle(id) } }

    private func withMotion(_ change: () -> Void) {
        if reduceMotion { change() } else { withAnimation(.easeInOut(duration: 0.2)) { change() } }
    }
}

// MARK: - The finder's parts

/// The catalogue photo; without one the worked muscle drawn on a pressed-in tile.
struct PFinderThumb: View {
    let item: FinderItem
    let size: CGFloat
    var body: some View {
        Group {
            if let url = BoopConfig.mediaURL(item.imageStart) {
                NKRemoteThumb(url, size: size, corner: size * 0.28)
            } else {
                VKMuscleMark(muscles: [item.muscle], level: 1, first: PC.load, second: PAloldal.hue.text, firstShare: 1, crop: true)
                    .padding(size * 0.1)
                    .frame(width: size, height: size)
                    .background { PCPressed(radius: size * 0.28) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// „Legutóbb 80 kg × 8" in the room's rose, or a quiet „Még nem csináltad".
struct PFinderLastLine: View {
    let record: FinderRecord?
    var body: some View {
        if let last = record?.last {
            Text("Legutóbb \(finderSetText(last))").font(PCFont.number(13, .semibold, relativeTo: .footnote))
                .foregroundStyle(PAloldal.hue.text)
        } else {
            Text("Még nem csináltad").font(PCFont.footnote).foregroundStyle(PC.ink3)
        }
    }
}

/// A dozen rows of one shelf, with an identity no other shelf has.
private struct PFinderTray: Identifiable {
    let id: String
    let items: [FinderItem]
}

/// A muscle group chip with the week's „kevés" badge (the mezociklus add).
struct PFinderMuscleChip: View {
    let title: String
    let on: Bool
    let badge: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                if let badge {
                    Text(badge).font(.system(.caption2, design: .rounded).weight(.bold))
                        .foregroundStyle(on ? PC.onAction : PAloldal.hue.text)
                }
            }
            .foregroundStyle(on ? PC.onAction : PC.ink2)
            .padding(.horizontal, 16).frame(minHeight: 40)
            .background { if on { Capsule().fill(PC.action) } else { PCPressed(radius: 20) } }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}

/// One row of a tray: the row opens the exercise's page; the round button on the right picks it (or ticks it).
struct PFinderRow: View {
    let item: FinderItem
    let record: FinderRecord?
    let mode: FinderMode
    let selected: Bool
    let quiet: String?
    let disabled: Bool
    let open: () -> Void
    let pick: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        HStack(spacing: 4) {
            Button(action: open) {
                HStack(spacing: 12) {
                    PFinderThumb(item: item, size: 46).opacity(quiet == nil ? 1 : 0.55)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(PCFont.bodyStrong).foregroundStyle(quiet == nil ? PC.ink : PC.ink2)
                            .lineLimit(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(finderRole(item)).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(2)
                        if let quiet {
                            // The pill is one line; the reason must stay whole at the largest sizes.
                            if type.isAccessibilitySize {
                                Text(quiet).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            } else {
                                PCStatusPill(quiet, hue: .neutral)
                            }
                        } else {
                            PFinderLastLine(record: record)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 16).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress(tick: false))
            .accessibilityElement(children: .combine)
            .accessibilityValue(mode.isMulti && selected ? "kijelölve" : "")
            .accessibilityHint("Megnyitja az adatlapot")

            Group {
                if mode.isMulti {
                    Button(action: pick) { PAloldalRadio(on: selected).frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .buttonStyle(PCPress())
                        .accessibilityLabel(selected ? "\(item.name), kijelölés törlése" : "\(item.name), kijelölöm")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                } else {
                    PCRoundButton("checkmark", label: "\(item.name), ezt választom", size: 36, action: pick)
                }
            }
            .disabled(disabled).opacity(disabled ? 0.45 : 1)
            .padding(.trailing, 8)
        }
        .frame(minHeight: 64)
        .background { if selected { PCPressed(radius: 18).padding(4) } }
    }
}

/// An „Ajánlom" card: the picture, the name and role, the server's reason, the last set and its label.
struct PFinderSuggestionCard: View {
    let item: FinderItem
    let suggestion: FinderSuggestion?
    let record: FinderRecord?
    let mode: FinderMode
    let selected: Bool
    let lead: Bool
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 176
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                PFinderThumb(item: item, size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(PCFont.tile).foregroundStyle(PC.ink).lineLimit(2)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(finderRole(item)).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(1)
                }
                Spacer(minLength: 0)
                if mode.isMulti { PAloldalRadio(on: selected) }
            }
            if let reason = suggestion?.reason, !reason.isEmpty {
                Text(reason).font(PCFont.body).foregroundStyle(PC.ink).lineLimit(4)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if type.isAccessibilitySize {
                PFinderLastLine(record: record)
                if let label = suggestion?.label {
                    Text(label).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(spacing: 8) {
                    PFinderLastLine(record: record)
                    if let label = suggestion?.label { PCStatusPill(label, hue: .neutral) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: height, alignment: .topLeading)
        .background {
            if selected { PCPressed(radius: PC.tileRadius) } else { PCRaised(tint: lead ? PAloldal.hue : nil) }
        }
        .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
