import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — Heti tanulás (map row 26, `mezo-r36n9.421.34`), the Porcelán face of `HetiTanulasClassicPage`.
// The same `TestadatokStore` / `SulyStore`, the same day tiles (`tdDayTiles`), marks and words; only the face changes.
// Top to bottom: the title, the week and the base before → after beside the figure; the week's seven days (a raised day
// opens its mark sheet); Atlas's „Miért". The last weeks sit on their own page behind the head's history button
// (`PHTHistoryPage`), „Hogyan számolok?" behind the „i" (the score-page rule, `kanon.md` §10). „Mennyi kell a
// tanuláshoz" was removed on the owner's word (round 2, 2026-12-21: it repeated the Miért rows).

struct PHetiTanulasPage: View {
    let store: TestadatokStore
    let suly: SulyStore?
    let onClose: () -> Void

    /// The picked week (`weekStart`); nil = the latest.
    @State private var picked: String?
    @State private var days: [TDIntakeDay] = []
    /// The week `days` belong to.
    @State private var daysWeek: String?
    @State private var daysLoading = false
    @State private var daySheet: TDDayTile?
    @State private var info = false
    @State private var history = false
    @State private var usable28: Int?
    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tab: PCTab { PHT.tab }
    private var hue: PCHue { tab.skin.hue }
    private var weeks: [TDWeek] { store.history?.weeks ?? [] }
    private var latest: TDWeek? { weeks.last }
    private var week: TDWeek? { picked.flatMap { p in weeks.first { $0.weekStart == p } } ?? latest }
    private var isLatest: Bool { week?.weekStart == latest?.weekStart }
    private var weighIns: Set<String> { Set(suly?.snapshot?.logs.map(\.date) ?? []) }
    private var tiles: [TDDayTile] { tdDayTiles(week: days, weighIns: weighIns, today: store.today) }
    private var cardForWeek: TDWeeklyCard? { store.card.flatMap { $0.weekStart == week?.weekStart ? $0 : nil } }

    var body: some View {
        ScrollViewReader { proxy in
            PCPage(tab: tab) {
                ZStack {
                    PCWordmark(compact: true)
                    HStack(spacing: 8) {
                        PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose)
                        Spacer(minLength: 8)
                        // Korábbi hetek live on their own page (owner round 2: „jobb fentre max tegyünk egy history ikont").
                        if !weeks.isEmpty {
                            PCRoundButton("clock.arrow.circlepath", label: "Korábbi hetek", size: 40) { history = true }
                        }
                        PCRoundButton("info", label: "Hogyan számolok?", size: 40) { info = true }
                    }
                }
                .frame(height: 48)
            } content: {
                pageHead.id("top")
                if week == nil { lead } else if !isLatest { olderNote }
                if store.offline {
                    PHTQuietLine(symbol: "wifi.slash",
                                 text: "Nincs internet" + (store.ageText.map { " · \($0)" } ?? "") + ". Jelölni csak nettel lehet.")
                }
                if week != nil {
                    dayGroup
                    if isLatest, let x = store.explanation, x.weekStart == week?.weekStart { whyGroup(x) }
                }
            }
            .onChange(of: picked) { withAnimation(anim) { proxy.scrollTo("top", anchor: .top) } }
            #if DEBUG
            // Stills: `-tdExplainer YES` (the „i" sheet), `-tdWeek N` (N weeks back), `-tdDay N` (that day's sheet),
            // `-tdHistory YES` (the Korábbi hetek page), `-tdScroll <id>`.
            .task {
                let d = UserDefaults.standard
                if d.bool(forKey: "tdExplainer") { info = true }
                try? await Task.sleep(for: .milliseconds(1500))
                if let n = d.string(forKey: "tdWeek").flatMap(Int.init), weeks.count > n { picked = weeks[weeks.count - 1 - n].weekStart }
                if let i = d.string(forKey: "tdDay").flatMap(Int.init) {
                    try? await Task.sleep(for: .milliseconds(800))
                    if tiles.indices.contains(i) { daySheet = tiles[i] }
                }
                if d.bool(forKey: "tdHistory") { history = true }
                if let to = d.string(forKey: "tdScroll") { try? await Task.sleep(for: .milliseconds(300)); proxy.scrollTo(to, anchor: .top) }
            }
            #endif
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $daySheet) { t in
            PHTDaySheet(tile: t, store: store, tab: tab) { await loadDays() }.pcSheetStyle()
        }
        .navigationDestination(isPresented: $history) {
            PHTHistoryPage(weeks: weeks, selected: week?.weekStart, tab: tab, onClose: { history = false }) { s in
                picked = s == latest?.weekStart ? nil : s
                history = false
            }
        }
        .sheet(isPresented: $info) {
            PHTInfoSheet(collecting: weeks.isEmpty, usable28: usable28, tab: tab).pcSheetStyle()
        }
        .task(id: week?.weekStart) { await loadDays() }
        .task {
            if store.history == nil { await store.load() }
            if suly?.snapshot == nil { await suly?.load() }
            if weeks.isEmpty { usable28 = await store.usableLast28() }
        }
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }

    private var anim: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35) }

    private func loadDays() async {
        guard let w = week else { days = []; daysWeek = nil; return }
        // Another week: no tile of the last one stays under the new title while this one loads.
        if daysWeek != w.weekStart { days = [] }
        daysLoading = true
        let d = await store.days(weekStart: w.weekStart)
        guard week?.weekStart == w.weekStart else { return }
        days = d
        daysWeek = w.weekStart
        daysLoading = false
    }

    // MARK: Head — the title, the week, the base before → after under them, the figure beside (owner rounds 1–2: no empty
    // space above the title, no unit text and no status pill; a kcal icon by the new value)

    private var pageHead: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Heti tanulás").font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if let w = week {
                    Text(tdWeekRange(w.weekStart)).font(.system(.headline, design: .rounded).weight(.semibold))
                        .foregroundStyle(PC.ink2).contentTransition(.numericText())
                        .accessibilityLabel((isLatest ? "Legutóbbi hét, " : "Korábbi hét, ") + tdWeekRange(w.weekStart))
                    baseLine(w).padding(.top, 10)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 4)
            PCHeadFigure("merleg", height: 176, maxWidth: 170).padding(.trailing, 6)
        }
        .padding(.top, -24)
    }

    /// The base before → after in one size, the clay kcal flame by the new value; the after drops under the before at the
    /// largest sizes. The status is spoken only.
    private func baseLine(_ w: TDWeek) -> some View {
        let before = w.appliedBaseKcal - w.stepKcal
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) { baseFigures(w, before: before) }
            VStack(alignment: .leading, spacing: 2) { baseFigures(w, before: before) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((w.stepKcal == 0 ? "Alap: \(w.appliedBaseKcal) kilokalória"
                             : "Alap: \(before) helyett \(w.appliedBaseKcal) kilokalória") + ", " + tdStatusWord(w.status).lowercased())
    }

    @ViewBuilder private func baseFigures(_ w: TDWeek, before: Int) -> some View {
        let font = PCFont.number(38, .semibold, relativeTo: .largeTitle)
        if w.stepKcal != 0 {
            HStack(alignment: .center, spacing: 8) {
                Text(tdKcal(before)).font(font).foregroundStyle(PC.ink3).lineLimit(1)
                PCSymbol("arrow.right").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(PC.ink3)
            }
        }
        HStack(alignment: .center, spacing: 6) {
            Text(tdKcal(w.appliedBaseKcal)).font(font).foregroundStyle(PC.ink).lineLimit(1).contentTransition(.numericText())
            PCObject("pc-ico-flame", fallback: "flame.fill", hue: .food, size: 30, plinth: false)
        }
    }

    // MARK: Lead — only without a week: loading, or not learned yet

    @ViewBuilder private var lead: some View {
        if store.history == nil && store.problem == nil {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: hue, lead: true) {
                VStack(alignment: .leading, spacing: 12) { PCBone(width: 200, height: 40); PCBone(width: 140, height: 14) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel("Betöltés")
        } else {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: hue, lead: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Még nem tanultam").font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    Text("Addig a képletből számolom az alapodat. Ha összegyűlik elég jól felírt nap, hétfőnként megmutatom, mit tanultam.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    if let usable28 {
                        PCWaitLine(WaitProgress.collecting(have: usable28, need: 10, .day),
                                   sentence: PTestadatokPage.learnedBaseSentence, hue: hue).padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var olderNote: some View {
        PCWell(padding: PC.tilePadding, radius: PC.wellRadius) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Korábbi hétnél a részletes magyarázat nem érhető el, csak a hét összesítése.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCSecondaryButton("Legutóbbi hét", symbol: "arrow.uturn.backward") { withAnimation(anim) { picked = nil } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: A hét napjai

    private var dayGroup: some View {
        let good = tiles.filter(\.kind.counts).count
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("A hét napjai").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !tiles.isEmpty {
                    Text("\(good) jó nap").font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink3)
                }
            }
            if tiles.isEmpty {
                if daysLoading {
                    PCBone(height: 96, radius: PC.wellRadius).accessibilityLabel("Betöltés")
                } else {
                    PHTQuietLine(symbol: "exclamationmark.circle",
                                 text: store.daysProblem.map(tdErrorText) ?? "Erről a hétről nincs napi adatom.")
                }
            } else {
                PHTDayStrip(tiles: tiles, hue: hue) { daySheet = $0 }
                HStack(spacing: 5) {
                    Circle().fill(PC.ink2).frame(width: 6, height: 6).accessibilityHidden(true)
                    Text("mérés volt").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Miért — Atlas's own surface

    private func whyGroup(_ x: TDExplanation) -> some View {
        let why = PHTWhy(x, card: cardForWeek)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Miért").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCAtlasNote(text: why.method)
            PCWell(padding: 0, radius: PC.wellRadius) {
                VStack(spacing: 0) {
                    ForEach(Array(why.rows.enumerated()), id: \.offset) { i, r in
                        if i > 0 { PCRule(inset: 66) }
                        PHTWhyRow(row: r, hue: hue)
                    }
                }
            }
        }
    }
}

/// The page's hue and the status colours, in one place.
enum PHT {
    /// The main page the page sits under: Test violet (owner, look round 2026-12-21: „mehet a lila").
    static let tab: PCTab = .test

    /// The status pill's hue: a week that moved the base in the page's hue, a held one warm, a learning one quiet.
    static func statusHue(_ status: String, page: PCHue) -> PCHue {
        switch status {
        case "updated", "stable": page
        case "holding": .food
        default: .neutral
        }
    }

    /// A week's bar: updated full, stable softer, holding warm, learning quiet.
    static func barColor(_ status: String, page: PCHue) -> Color {
        switch status {
        case "updated": page.strong
        case "stable": page.strong.opacity(0.5)
        case "holding": PCHue.food.strong
        default: PC.ink3.opacity(0.35)
        }
    }
}
