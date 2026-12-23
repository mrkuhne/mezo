import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Aznapi mozgás" (Átépítés 17b, `mezo-r36n9.421.75`): `NapiMozgasPage`'s new face.
//
// A chart-and-facts page. In front: the day on the one rose card (the date, three facts in a line each, the two loads as
// bars), then one raised card per workout with its values, the muscles, and what the day meant for eating. Each workout
// opens its own page (`PNapiMozgasBlockPage`), built from the closing page's parts (row 19, #300), where its records,
// the last time, the exercises and the heart live. The week strip is gone as on every page of the new look (#267): the
// head's calendar picks the day. How the loads are counted sits behind the „i".
//
// One store with the old face (`NapiMozgasStore`): the cached day at once, the fresh read behind it.

/// The store-bound page: what `NapiMozgasPage` shows with the switch on.
struct PNapiMozgasPage: View {
    let store: NapiMozgasStore
    let marks: Set<String>
    let onBack: () -> Void
    let onPick: (String) -> Void

    var body: some View {
        PNapiMozgasView(date: store.date, state: store.state, marks: marks, onBack: onBack, onPick: onPick,
                        onRetry: { Task { await store.load() } })
            .task(id: store.date) {
                // Coming back from a workout's page starts this again: a day that is already fresh is not read twice
                // (the read would first show it as „a legutóbb látott adat").
                if case .loaded(_, stale: false) = store.state { return }
                await store.load()
            }
    }
}

/// A workout's own page over the day's page.
struct PNapiMozgasRoute: Hashable, Identifiable {
    let id: String
}

/// The page as a pure view of the store's state.
struct PNapiMozgasView: View {
    let date: String
    let state: NapiMozgasStore.State
    let marks: Set<String>
    let onBack: () -> Void
    let onPick: (String) -> Void
    let onRetry: () -> Void

    @State private var calendar = false
    @State private var info = false
    @State private var route: PNapiMozgasRoute?
    private var title: String { PTobbiText.dayTitle(date, today: EdzesFulBuild.ymd(Date())) }

    private var day: DayMovement? {
        if case .loaded(let d, _) = state { return d }
        return nil
    }

    var body: some View {
        PMcPage(title: "Aznapi mozgás", onBack: onBack) {
            if let day, !day.blocks.isEmpty {
                PCRoundButton("info", label: "Hogyan számolunk?", size: 44) { info = true }
            }
            PCRoundButton("calendar", label: "Másik nap", size: 44) { calendar = true }
        } content: {
            content
        } foot: {
            EmptyView()
        }
        .sheet(isPresented: $calendar) {
            PCCalendarSheet(selected: EdzesFulBuild.date(date) ?? Date(), hue: .load, marks: marks, latest: Date()) { picked in
                calendar = false
                let ymd = EdzesFulBuild.ymd(picked)
                if ymd != date { onPick(ymd) }
            }
            .pcSheetStyle()
        }
        .sheet(isPresented: $info) {
            if let day { PNapiMozgasInfo(paragraphs: PTobbiText.formula(day)).pcSheetStyle([.medium]) }
        }
        // by item, never `isPresented:`: this page was itself pushed (`kanon.md` §10, row 20)
        .navigationDestination(item: $route) { r in
            if let block = day?.blocks.first(where: { $0.id == r.id }) {
                PNapiMozgasBlockPage(block: block, dayTitle: title) { route = nil }
                    .vkPage()
            }
        }
        #if DEBUG
        // `-pnmOpen <n>`: the n-th workout's page, `-pnmOpen info` / `naptar`: the sheets, for the stills
        .task(id: day?.blocks.count) {
            guard let what = UserDefaults.standard.string(forKey: "pnmOpen"), let day else { return }
            try? await Task.sleep(for: .milliseconds(700))
            if what == "info" { info = true } else if what == "naptar" { calendar = true }
            else if let n = Int(what), day.blocks.indices.contains(n) { route = PNapiMozgasRoute(id: day.blocks[n].id) }
        }
        #endif
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            PNapiMozgasLoading()
        case .offline:
            lead(nil, scene: "nincsnet", title: title,
                 line: "Most nem érem el ezt a napot. Ha visszajön a net, itt lesz.")
        case .failed:
            lead(nil, scene: "terheles", title: title, line: nil)
            PAloldalRetry(text: "Most nem sikerült betölteni.", action: onRetry)
        case .loaded(let d, let stale):
            if stale { PMcNote(text: "A legutóbb látott adat. Frissítem, ha elérem a szervert.") }
            if d.blocks.isEmpty {
                lead(nil, scene: "piheno", title: title, line: "Ezen a napon nem volt edzés.")
            } else {
                lead(d, scene: "terheles", title: title, line: nil)
                VStack(spacing: PC.gap) {
                    ForEach(d.blocks) { b in
                        PNapiMozgasCard(block: b) { route = PNapiMozgasRoute(id: b.id) }
                    }
                }
                if !d.muscles.isEmpty {
                    PZarasSection("Megdolgoztatott izmok") {
                        PZarasMuscles(heat: d.muscles.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) },
                                      rows: NapiMozgasSummaryCard.lines(d.muscles).prefix(6).map {
                                          .init(name: $0.name, value: $0.sets == 0 ? "sport" : "\($0.sets) szett", level: $0.level)
                                      })
                    }
                }
                let effects = PTobbiText.crossEffects(d)
                if !effects.isEmpty { PNapiMozgasEffects(effects: effects) }
            }
        }
    }

    /// The one rose card: the date, the day's three facts, and the two loads on the white panel. Without a day (offline,
    /// failed, no workout) the date and one sentence.
    private func lead(_ d: DayMovement?, scene: String, title: String, line: String?) -> some View {
        let facts = d.map(PTobbiText.dayFacts) ?? []
        let loads = d.map(PTobbiText.loads) ?? []
        return PCSceneCard(hue: .load, scene: scene, object: "pc-obj-edzes", fallback: "figure.mixed.cardio",
                           height: 178, footShown: !loads.isEmpty) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(PCFont.display(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let line {
                    Text(line).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                if !facts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(facts) { f in PNapiMozgasFactLine(fact: f, size: 19) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(([title, line].compactMap { $0 } + facts.map(\.spoken)).joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
        } foot: {
            VStack(alignment: .leading, spacing: 0) { PZarasBars(rows: loads) }.padding(.vertical, -10)
        }
    }
}

// MARK: - Parts

/// A picture and its value: number, unit and meaning in one line.
struct PNapiMozgasFactLine: View {
    let fact: PTobbiFact
    var size: CGFloat = 17
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        HStack(spacing: 8) {
            PCSymbol(fact.symbol, size: PTobbiText.markSize(fact.symbol, size)).frame(width: size + 8).accessibilityHidden(true)
            Text(fact.text).font(PCFont.number(size, .semibold, relativeTo: .headline)).monospacedDigit().foregroundStyle(PC.ink)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
        }
    }
}

/// One workout of the day, the gym's and the sport's alike: its clay mark in its own hue, its name, and one line of
/// equal values. The card opens the workout's page.
struct PNapiMozgasCard: View {
    let block: MovementBlock
    let open: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let facts = PTobbiText.cardFacts(block)
        Button(action: open) {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        PCGlyphSeat(PTobbiText.symbol(block), hue: PTobbiText.hue(block), size: 44)
                        Text(PTobbiText.name(block)).font(PCFont.tile).foregroundStyle(PC.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if PTobbiText.isGym(block), let stars = block.stars, !typeSize.isAccessibilitySize {
                            PZarasStars(stars: stars, size: 15)
                        }
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 8) { values(facts) }
                    } else {
                        HStack(spacing: 0) { values(facts) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(PTobbiText.cardSpoken(block))
        .accessibilityHint("Megnyitja az edzés részleteit")
        .frameProbe("pnm.card.\(block.kind.rawValue)")
    }

    /// The values in equal columns, so the gym's and the sport's numbers stand under each other.
    @ViewBuilder private func values(_ facts: [PTobbiFact]) -> some View {
        ForEach(facts) { f in
            HStack(spacing: 6) {
                PCSymbol(f.symbol, size: PTobbiText.markSize(f.symbol, 17)).frame(width: 24)
                Text(f.text).font(PCFont.number(16, .semibold, relativeTo: .subheadline)).monospacedDigit().foregroundStyle(PC.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: typeSize.isAccessibilitySize ? nil : .infinity, alignment: .leading)
        }
    }
}

/// What the day meant for eating: facts that only show, so one pressed-in well, an icon and a sentence each.
struct PNapiMozgasEffects: View {
    let effects: [PTobbiFact]
    var body: some View {
        PCWell(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(effects.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { PCRule(inset: PC.tilePadding) }
                    HStack(alignment: .center, spacing: 14) {
                        Group {
                            if e.symbol == "protein" { PEtelMacroIcon(macro: .protein, size: 26) } else { PCSymbol(e.symbol, size: 26) }
                        }
                        .frame(width: 34).accessibilityHidden(true)
                        Text(e.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(e.spoken)
                    }
                    .padding(.horizontal, PC.tilePadding).padding(.vertical, 16)
                }
            }
        }
    }
}

/// The bones of the page while the first answer is on its way.
struct PNapiMozgasLoading: View {
    var body: some View {
        VStack(spacing: PC.groupGap) {
            PCBone(height: 220, radius: PC.tileRadius).pcWide()
            VStack(spacing: PC.gap) {
                PCBone(height: 112, radius: PC.tileRadius).pcWide()
                PCBone(height: 112, radius: PC.tileRadius).pcWide()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm a napot")
    }
}

/// „Hogyan számolunk?" behind the head's „i".
struct PNapiMozgasInfo: View {
    let paragraphs: [String]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    // At the accessibility sizes the mark gives its room to the title, so no word breaks in two.
                    if !typeSize.isAccessibilitySize { PCGlyphSeat("chart.bar.fill", hue: .load, size: 44) }
                    Text("Hogyan számolunk?").font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                ForEach(paragraphs, id: \.self) { t in
                    Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 26).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround().ignoresSafeArea() }
        .environment(\.pcSkin, .edzes)
    }
}
