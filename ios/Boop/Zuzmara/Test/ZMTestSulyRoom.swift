import SwiftUI
import BoopCore
import BoopDesign

/// The Súly room in Atlas · Zúzmara (mezo-r36n9.439) — the metric page the Test page's Súly tile opens. Same store
/// (`SulyStore`), same tabs (Ma · Test · Napló, the same scene storage), same actions (log a weigh-in from the corner
/// and from the tabs, the two information sheets, the goal row, ask Atlas, pull to refresh, read on open) and the same
/// states; laid out with the frost kit: the Ütem dial in the slate focus tile, hairline curves, milk lists.
/// Mounted by `SulyRoom` when `ZMLook.isOn`.
struct ZMTestSulyRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openPick) private var openPick
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(SulyStore.self) private var store: SulyStore?
    @SceneStorage("suly.tab") private var selected: String = "Ma"
    @State private var toast: String?
    @State private var info: SulyInfo?

    private static let tabs = ["Ma", "Test", "Napló"]

    init() {
        #if DEBUG
        // Simulator review: `-sulyTab Test|Napló` opens the room on that tab.
        let preview = UserDefaults.standard.string(forKey: "sulyTab")
        _selected = SceneStorage(wrappedValue: preview ?? "Ma", "suly.tab")
        #endif
    }

    /// Simulator review: `-zmScroll 0.5` opens the room scrolled too (as every `ZMPage`). Nil in use.
    private static var debugAnchor: UnitPoint? {
        #if DEBUG
        let v = UserDefaults.standard.double(forKey: "zmScroll")
        return v > 0 ? UnitPoint(x: 0.5, y: v) : nil
        #else
        return nil
        #endif
    }

    private var tabIndex: Binding<Int> {
        Binding(get: { Self.tabs.firstIndex(of: selected) ?? 0 }, set: { selected = Self.tabs[$0] })
    }

    private var head: (headline: String, sentence: String) {
        if let store, store.snapshot != nil { let h = store.head; return (h.headline, h.sentence) }
        if let p = store?.problem {
            return ("A súlyodat most nem érem el", p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        }
        return ("A súlyod", "Töltöm a trendedet…")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ATLAS").font(.caption.weight(.bold)).tracking(4).foregroundStyle(ZM.glacier)
                        .accessibilityLabel("Atlas")
                    Text("Súly").font(.system(.largeTitle, weight: .light)).foregroundStyle(ZM.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 58)
                focus.zmReveal(0)
                ZMPillToggle(Self.tabs, selection: tabIndex)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Nézet")
                Group {
                    switch selected {
                    case "Test": ZMTestSulyBody(store: store, openInfo: { info = $0 }, ask: { openDestination(.chat) })
                    case "Napló": ZMTestSulyLog(store: store, capture: { openPick(.quick(.weight)) })
                    default:
                        ZMTestSulyToday(store: store, openInfo: { info = $0 },
                                        openEvad: { openDestination(.room(RoomEntry(.evad, tab: "Terv"))) },
                                        capture: { openPick(.quick(.weight)) }, ask: { openDestination(.chat) })
                    }
                }
                .zmReveal(1)
            }
            .padding(.horizontal, ZM.margin)
            // the shell's floating „+" hangs over a room (raised): the last row's end scrolls clear of it
            .padding(.bottom, ZM.bottomClearance + 24)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(Self.debugAnchor)
        .background { ZMGround() }
        .refreshable { await store?.load(force: true) }
        .overlay(alignment: .top) {
            HStack {
                ZMCoinButton(.back, label: "Vissza") { if let closeRoom { closeRoom() } else { dismiss() } }
                Spacer()
                ZMCoinButton(.plus, label: "Súly rögzítése") { openPick(.quick(.weight)) }
            }
            .padding(.horizontal, ZM.margin).padding(.top, 6)
        }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .vkToast($toast)
        // Opening the room reads again (as `SulyRoom`): the scale's morning weigh-in bumps no tick.
        .task { await store?.load(force: true) }
        // page-level presentation (boop-ios.md §9)
        .sheet(item: Binding(get: { [i = info] in i }, set: { info = $0 })) { i in ZMTestSulyInfoSheet(info: i) }
        .vkScheme()
    }

    /// The Ütem (how well the weight follows the season's plan) as the tick dial, with the head's words.
    private var focus: some View {
        let h = head
        let score = store?.score
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        return ZMTile(.slate, padding: 18) {
            layout {
                ZMDial(value: score.map(Double.init), max: 100, text: score.map { "\($0)" } ?? "–", word: "ütem", size: 124)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(score.map { "Ütem: \($0) a százból — mennyire tartod az évad tervét" } ?? "Ütem: nincs évad vagy kevés a mérés")
                VStack(alignment: .leading, spacing: 6) {
                    ZMLabel("Ütem")
                    Text(h.headline).font(.title3.weight(.semibold)).zmInk(.primary).fixedSize(horizontal: false, vertical: true)
                    if !h.sentence.isEmpty {
                        Text(h.sentence).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            }
        }
    }
}

// MARK: - Ma

/// Ma: what today says, the three numbers, the curve against the plan, this week's weigh-ins, the goal, the rule.
private struct ZMTestSulyToday: View {
    let store: SulyStore?
    let openInfo: (SulyInfo) -> Void
    let openEvad: () -> Void
    let capture: () -> Void
    let ask: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        VStack(spacing: ZM.gap) {
            if let store, let s = store.snapshot {
                let today = sulyTodayString(calendar)
                let week = sulyThisWeek(s.logs, today: today, calendar: calendar)
                highlight(s, week: week, store: store)
                ZMTestFigures(stats(s))
                curveBlock(s)
                if week.isEmpty {
                    ZMTile(.milk, padding: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("A hét mérései").font(.subheadline.weight(.semibold)).zmInk(.secondary)
                            Text("Ezen a héten még nincs mérés. A trend a múlt hét méréseiből él tovább.")
                                .font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    ZMTestLogList(title: "A hét mérései", trailing: "\(week.count) mérés", logs: week, calendar: calendar)
                }
                goalRow(s.season)
                ZMTile(.milk, padding: 6) {
                    ZMRowLink(sulyRuleInfo.title, glyph: .book) { openInfo(sulyRuleInfo) }.padding(.horizontal, 10)
                }
            } else if let store, let problem = store.problem {
                ZMErrorTile(problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                            offline: problem == .offline) { Task { await store.load(force: true) } }
            } else {
                ZMTestSulyLoading()
            }
            ZMTestAskAtlas("Kérdezd meg Atlast a súlyodról", action: ask)
        }
    }

    private func highlight(_ s: SulySnapshot, week: [SulyLog], store: SulyStore) -> some View {
        let today = sulyTodayString(calendar)
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let direction = rate.map { $0 < -0.05 ? "a trend tovább csúszik lefelé" : ($0 > 0.05 ? "a trend felfelé megy" : "a trend áll") } ?? "a trendhez még kevés a mérés"
        let text: String
        let sub: String
        if let todays = sulyToday(s.logs, today: today) {
            text = trend.map { "Ma \(sulyKg(todays.kg)) kg — a trend \(sulyKg($0))." } ?? "Ma \(sulyKg(todays.kg)) kg."
            sub = "\(week.count) mérés a héten; \(direction)."
        } else if week.isEmpty {
            text = "A héten még nem mértél"
            sub = trend.map { "A trended \(sulyKg($0)) kg; \(direction)." } ?? "Lépj a mérlegre: a trend a mérésekből él."
        } else {
            text = "Ma még nem mértél"
            sub = "\(week.count) mérés a héten; \(direction)."
        }
        return ZMTile(.tinted, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    ZMGlyphView(.weight, size: 16).foregroundStyle(ZM.glacier)
                    ZMLabel("Ami ma számít")
                    Spacer(minLength: 4)
                    if let age = store.ageText { Text("\(age) frissítve").font(.caption).zmInk(.tertiary) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(text).font(.title3.weight(.semibold)).zmInk(.primary).fixedSize(horizontal: false, vertical: true)
                    Text(sub).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                if store.offline, let age = store.ageText {
                    HStack(spacing: 7) {
                        Circle().fill(ZM.watch).frame(width: 7, height: 7)
                        Text("Nincs net — a \(age) elmentett adatot látod.").font(.footnote).zmInk(.secondary)
                    }
                }
                ZMButton("Súly rögzítése", glyph: .plus) { capture() }
                    .accessibilityHint("Megnyitja a súly rögzítését")
                    .padding(.top, 4)
            }
        }
    }

    private func stats(_ s: SulySnapshot) -> [ZMTestStat] {
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        var out = [ZMTestStat(value: trend.map(sulyKg), unit: "kg", label: "most (trend)",
                              trend: rate.map { $0 < -0.05 ? -1 : ($0 > 0.05 ? 1 : 0) } ?? 0, hot: true)]
        if let season = s.season {
            if course == .maintain, let band = season.weight.band ?? season.pillars.weight.band {
                out.append(ZMTestStat(value: "\(sulyKg(band.lowKg))–\(sulyKg(band.highKg))", unit: "kg", label: "a sáv"))
            } else if let target = season.weight.targetKg {
                out.append(ZMTestStat(value: sulyKg(target), unit: "kg",
                                      label: sulyDateText(season.pillars.weight.targetDate).map { "a cél · \($0)" } ?? "a cél"))
            }
            // The word follows the trend's own direction; a plan going the other way says where it points.
            let what = rate.map { $0 > 0 ? "heti hízás" : "heti fogyás" } ?? (course == .bulk ? "heti hízás" : "heti fogyás")
            let planned = season.weight.kgPerWeek.map { p in
                let wrongWay = rate.map { ($0 > 0) != (p > 0) } ?? false
                return "terv \(sulyKg(abs(p)))" + (wrongWay ? (p > 0 ? " felfelé" : " lefelé") : "")
            }
            out.append(ZMTestStat(value: rate.map { sulyKg(abs($0)) }, unit: "kg",
                                  label: [what, planned].compactMap { $0 }.joined(separator: " · ")))
        } else {
            out.append(ZMTestStat(value: rate.map { sulyKg(abs($0)) }, unit: "kg",
                                  label: rate.map { $0 < 0 ? "heti fogyás" : "heti hízás" } ?? "heti változás"))
            out.append(ZMTestStat(value: s.logs.isEmpty ? nil : "\(s.logs.count)", unit: "", label: "mérés eddig"))
        }
        return out
    }

    @ViewBuilder private func curveBlock(_ s: SulySnapshot) -> some View {
        if let c = sulyCurve(s.season, trend: s.trend) {
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("A súlyod").font(.subheadline.weight(.semibold)).zmInk(.secondary)
                        Spacer()
                        Text(sulyCurveTrailing(s.season)).font(.footnote).zmInk(.tertiary)
                    }
                    ZMTestCurve(values: c.values, labels: c.labels, target: c.target, now: c.now, planAfterNow: s.season != nil)
                        .frame(height: 150)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(curveLabel(c, season: s.season != nil))
                    if let season = s.season, let target = season.weight.targetKg,
                       let trend = s.trend?.latestTrendKg ?? season.weight.trendKg, let start = season.weight.series.first?.kg {
                        let done = start - trend, left = trend - target
                        let rate = s.trend?.last4wRateKgPerWeek ?? 0
                        let weeks = abs(rate) > 0.01 && (left * rate) < 0 ? Int((abs(left) / abs(rate)).rounded(.up)) : nil
                        ZMTestFigures([
                            ZMTestStat(value: sulyKg(abs(done)), unit: "kg", label: done < 0 ? "eddig feljött" : "eddig lement", hot: true),
                            ZMTestStat(value: sulyKg(abs(left)), unit: "kg", label: "van még hátra"),
                            ZMTestStat(value: weeks.map { "\($0)" }, unit: "hét", label: "ennyi kell még ezen az ütemen"),
                        ], bare: true)
                    }
                }
            }
        } else {
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("A súlyod").font(.subheadline.weight(.semibold)).zmInk(.secondary)
                    Text("Két mérés után megjelenik a trended vonala.").font(.subheadline).zmInk(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func curveLabel(_ c: SulyCurve, season: Bool) -> String {
        let now = c.values.indices.contains(c.now) ? c.values[c.now] : c.values.last
        var parts = ["A súlyod vonala"]
        if let first = c.values.first { parts.append("kezdet \(sulyKg(first)) kg") }
        if let now { parts.append("most \(sulyKg(now)) kg") }
        if season, let last = c.values.last, c.now < c.values.count - 1 { parts.append("a terv vége \(sulyKg(last)) kg") }
        if let t = c.target { parts.append("cél \(sulyKg(t)) kg") }
        return parts.joined(separator: ", ")
    }

    /// The goal as one row: the target and its date (or the band), the planned pace, and where it is changed.
    @ViewBuilder private func goalRow(_ season: EvadOverview?) -> some View {
        // Évad is hidden (`mezo-r36n9.288.3`): the row shows the goal but points nowhere
        let evadShown = !HiddenAreas.isHidden(HiddenArea.evad)
        if let season {
            let course = SulyCourse(trajectory: season.head.trajectory)
            if course == .maintain, let band = season.weight.band ?? season.pillars.weight.band {
                ZMTestGoalRow(title: "Tartás · \(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kg",
                              sub: evadShown ? "az évad súlyának tartása · az évadban módosítod" : "az évad súlyának tartása",
                              action: evadShown ? openEvad : nil)
            } else {
                let title = [season.weight.targetKg.map { "\(sulyKg($0)) kg" }, sulyDateText(season.pillars.weight.targetDate)]
                    .compactMap { $0 }.joined(separator: " · ")
                let sub = [season.weight.kgPerWeek.map { "heti \(sulyKg(abs($0))) kg" }, evadShown ? "az évadban módosítod" : nil]
                    .compactMap { $0 }.joined(separator: " · ")
                ZMTestGoalRow(title: title.isEmpty ? season.head.title : title, sub: sub, action: evadShown ? openEvad : nil)
            }
        } else if !evadShown {
            ZMTestGoalRow(title: "Nincs évad", sub: "", action: nil)
        } else {
            ZMTestGoalRow(title: "Nincs Rutin", sub: "a súlycélt a Rutinban állítod", action: openEvad)
        }
    }
}

// MARK: - Test

/// Test: the body as the Feelfit scale sees it — fat %, lean mass, the BMI — and the 90-day lines behind them.
private struct ZMTestSulyBody: View {
    let store: SulyStore?
    let openInfo: (SulyInfo) -> Void
    let ask: () -> Void

    var body: some View {
        VStack(spacing: ZM.gap) {
            if let store, let s = store.snapshot {
                let now = Date()
                let fat = sulyLatest(s.fatPct, now: now), lean = sulyLatest(s.leanKg, now: now)
                ZMTestFigures([
                    ZMTestStat(value: fat.map { sulyKg($0) }, unit: "%", label: "testzsír", trend: trendOf(s.fatPct), hot: true),
                    ZMTestStat(value: lean.map { sulyKg($0) }, unit: "kg", label: "izomtömeg", trend: trendOf(s.leanKg)),
                    ZMTestStat(value: store.bmi.map { sulyKg($0) }, unit: "", label: s.heightCm == nil ? "BMI · nincs magasság" : "BMI"),
                ])
                if let age = store.ageText {
                    HStack(spacing: 7) {
                        if store.offline { Circle().fill(ZM.watch).frame(width: 7, height: 7) }
                        Text(store.offline ? "Nincs net — a \(age) elmentett adatot látod." : "Frissítve: \(age)")
                            .font(.footnote).zmInk(store.offline ? .secondary : .tertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }
                line("Testzsír", samples: s.fatPct, unit: "%")
                line("Izomtömeg", samples: s.leanKg, unit: "kg")
                if s.fatPct.isEmpty && s.leanKg.isEmpty {
                    ZMEmptyTile(glyph: .weight, title: "A Feelfit mérleg",
                                text: "A testzsír és az izomtömeg a Feelfit mérlegről, az Apple Egészségen át jön ide. Még nincs mérés az elmúlt 90 napból.")
                }
                ZMTile(.milk, padding: 6) {
                    ZMRowLink(sulyBodyInfo.title, glyph: .book) { openInfo(sulyBodyInfo) }.padding(.horizontal, 10)
                }
            } else if let store, let problem = store.problem {
                ZMErrorTile(problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                            offline: problem == .offline) { Task { await store.load(force: true) } }
            } else {
                ZMTestSulyLoading()
            }
            ZMTestAskAtlas("Kérdezd meg Atlast a testedről", action: ask)
        }
    }

    private func trendOf(_ samples: [SulyBodySample]) -> Int {
        guard samples.count >= 2, let first = samples.first?.value, let last = samples.last?.value else { return 0 }
        return last < first - 0.05 ? -1 : (last > first + 0.05 ? 1 : 0)
    }

    @ViewBuilder private func line(_ label: String, samples: [SulyBodySample], unit: String) -> some View {
        if samples.count >= 2 {
            ZMTile(.milk, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(label).font(.subheadline.weight(.semibold)).zmInk(.secondary)
                        Spacer()
                        Text("90 nap").font(.footnote).zmInk(.tertiary)
                    }
                    let values = samples.map(\.value)
                    ZMTestCurve(values: values, labels: lineLabels(samples), target: nil, now: values.count - 1, planAfterNow: false)
                        .frame(height: 120)
                    Text("\(samples.count) mérés · a Feelfit mérlegről, az Apple Egészségen át.").font(.footnote).zmInk(.tertiary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(label), 90 nap: legutóbb \(sulyKg(samples[samples.count - 1].value)) \(unit)")
        }
    }

    /// The first sample's date under the line's start, „ma" under its end.
    private func lineLabels(_ samples: [SulyBodySample]) -> [String] {
        var labels = Array(repeating: "", count: samples.count)
        labels[0] = shortDate(samples[0].date)
        labels[samples.count - 1] = "ma"
        return labels
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = Calendar.current.timeZone
        return sulyShortDate(f.string(from: d))
    }
}

// MARK: - Napló

/// Napló: every weigh-in, by week, this week first, with the week's average.
private struct ZMTestSulyLog: View {
    let store: SulyStore?
    let capture: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        VStack(spacing: ZM.gap) {
            if let store, let s = store.snapshot {
                let weeks = sulyWeeks(s.logs, today: sulyTodayString(calendar), calendar: calendar)
                if weeks.isEmpty {
                    ZMEmptyTile(glyph: .weight, title: "Mérések",
                                text: "Még nincs mérés az elmúlt tizenkét hétből. Lépj a mérlegre, vagy rögzíts egyet kézzel.",
                                action: ("Súly rögzítése", capture))
                }
                ForEach(weeks, id: \.label) { w in
                    ZMTestLogList(title: vkSentence(w.label), trailing: w.averageKg.map { "átlag \(sulyKg($0)) kg" },
                                  logs: w.logs, calendar: calendar)
                }
                if !weeks.isEmpty, s.logs.count > weeks.reduce(0, { $0 + $1.logs.count }) {
                    Text("A régebbi méréseid a trendben élnek tovább.").font(.subheadline).zmInk(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }
            } else if let store, let problem = store.problem {
                ZMErrorTile(problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                            offline: problem == .offline) { Task { await store.load(force: true) } }
            } else {
                ZMTestSulyLoading()
            }
        }
    }
}

// MARK: - pieces

/// One figure of a row: the value as a thin numeral with its unit, a direction mark, the caption under it.
struct ZMTestStat: Identifiable {
    let id = UUID()
    let value: String?
    var unit: String = ""
    let label: String
    var trend: Int = 0
    var hot: Bool = false
}

/// Two or three figures side by side in a milk tile (stacked at accessibility sizes); `bare` = without the tile.
private struct ZMTestFigures: View {
    let stats: [ZMTestStat]
    var bare = false
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ stats: [ZMTestStat], bare: Bool = false) { self.stats = stats; self.bare = bare }

    var body: some View {
        if bare { row } else { ZMTile(.milk, padding: 14) { row } }
    }

    private var row: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return layout {
            ForEach(stats) { s in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(s.value ?? "–").font(.system(.title2, weight: .light).monospacedDigit())
                            .foregroundStyle(s.hot ? ZM.glacier : ZM.ink).lineLimit(1).minimumScaleFactor(0.6)
                        if s.value != nil, !s.unit.isEmpty { Text(s.unit).font(.caption.weight(.medium)).zmInk(.secondary) }
                        if s.trend != 0 { ZMTestArrow(up: s.trend > 0, size: 10).zmInk(.secondary) }
                    }
                    Text(s.label).font(.caption).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s.label): \(s.value.map { "\($0) \(s.unit)" } ?? "nincs adat")"
                                    + (s.trend > 0 ? ", emelkedik" : (s.trend < 0 ? ", csökken" : "")))
            }
        }
    }
}

/// A week of weigh-ins (or this week's) as a milk list: weekday · date, the source, the kilograms.
private struct ZMTestLogList: View {
    let title: String
    let trailing: String?
    let logs: [SulyLog]
    let calendar: Calendar

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.subheadline.weight(.semibold)).zmInk(.secondary).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let trailing { Text(trailing).font(.footnote).zmInk(.tertiary) }
                }
                ForEach(Array(logs.enumerated()), id: \.element.id) { i, log in
                    if i > 0 { Rectangle().fill(ZM.hairline).frame(height: 1) }
                    HStack(spacing: 12) {
                        ZMGlyphView(log.note == nil ? .weight : .naplo, size: 17).foregroundStyle(ZM.glacier)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(sulyLogTitle(log, calendar: calendar)) · \(sulyShortDate(log.date))").font(.subheadline).zmInk(.primary)
                            Text(log.note ?? "mérés").font(.caption).zmInk(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(sulyKg(log.kg)).font(.system(.title3, weight: .light).monospacedDigit()).zmInk(.primary)
                            Text("kg").font(.caption).zmInk(.secondary)
                        }
                    }
                    .frame(minHeight: 48)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(sulyLogTitle(log, calendar: calendar)), \(sulyShortDate(log.date)): \(sulyKg(log.kg)) kilogramm, \(log.note ?? "mérés")")
                }
            }
        }
    }
}

/// The goal's row: a button when it leads somewhere, a plain line when the Évad is hidden.
private struct ZMTestGoalRow: View {
    let title: String
    let sub: String
    let action: (() -> Void)?

    var body: some View {
        ZMTile(.milk, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("A cél").font(.subheadline.weight(.semibold)).zmInk(.secondary).accessibilityAddTraits(.isHeader)
                if let action {
                    Button(action: action) { row(chevron: true) }
                        .buttonStyle(ZMPressStyle(tick: false))
                        .accessibilityHint("Megnyitja az évadot")
                } else {
                    row(chevron: false)
                }
            }
        }
    }

    private func row(chevron: Bool) -> some View {
        HStack(spacing: 12) {
            ZMGlyphView(.target, size: 18).foregroundStyle(ZM.glacier)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).zmInk(.primary)
                if !sub.isEmpty { Text(sub).font(.caption).zmInk(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 4)
            if chevron { ZMGlyphView(.chevron, size: 13, weight: 1.8).zmInk(.tertiary) }
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// „Kérdezd meg Atlast…": opens the conversation (the room's ask row).
private struct ZMTestAskAtlas: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        ZMTile(.milk, padding: 6) {
            ZMRowLink(title, glyph: .atlas, action: action).padding(.horizontal, 10)
        }
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
    }
}

/// The room's first load: two frost skeletons.
private struct ZMTestSulyLoading: View {
    var body: some View {
        VStack(spacing: ZM.gap) { ZMSkeletonTile(height: 150); ZMSkeletonTile(height: 190) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Töltöm a súlyodat")
    }
}

/// A hairline curve with the plan: solid up to `now`, dashed after it (the season's projection), the target as a
/// dashed level, a dot on now, the labels under their points. Draws in once (Reduce Motion: at once).
struct ZMTestCurve: View {
    let values: [Double]
    let labels: [String]
    let target: Double?
    let now: Int
    let planAfterNow: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let xs = values + (target.map { [$0] } ?? [])
                let lo = (xs.min() ?? 0), hi = (xs.max() ?? 1)
                let pad = max((hi - lo) * 0.12, 0.3)
                let r = (lo - pad)...(hi + pad)
                let w = g.size.width, h = g.size.height
                let n = max(values.count - 1, 1)
                let x = { (i: Int) in CGFloat(i) / CGFloat(n) * w }
                let y = { (v: Double) in h - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)) * h }
                let cut = min(max(now, 0), values.count - 1)
                ZStack(alignment: .topLeading) {
                    if let target {
                        Path { p in p.move(to: CGPoint(x: 0, y: y(target))); p.addLine(to: CGPoint(x: w, y: y(target))) }
                            .stroke(ZM.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        Text("cél").font(.caption2.weight(.semibold)).foregroundStyle(ZM.ink3)
                            .position(x: w - 12, y: max(y(target) - 9, 8))
                    }
                    Path { p in
                        for i in 0...cut {
                            let pt = CGPoint(x: x(i), y: y(values[i]))
                            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(ZM.glacier, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    if cut < values.count - 1 {
                        Path { p in
                            p.move(to: CGPoint(x: x(cut), y: y(values[cut])))
                            for i in (cut + 1)..<values.count { p.addLine(to: CGPoint(x: x(i), y: y(values[i]))) }
                        }
                        .stroke(ZM.glacier.opacity(planAfterNow ? 0.55 : 0.3),
                                style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [4, 4]))
                        .opacity(drawn ? 1 : 0)
                    }
                    if values.indices.contains(cut) {
                        Circle().fill(ZM.glacier).frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(ZM.milk, lineWidth: 1.5))
                            .position(x: x(cut), y: y(values[cut]))
                            .opacity(drawn ? 1 : 0)
                    }
                }
            }
            GeometryReader { g in
                let n = max(values.count - 1, 1)
                ZStack {
                    ForEach(Array(labels.enumerated()).filter { !$0.element.isEmpty }, id: \.offset) { i, l in
                        Text(l).font(.caption2).foregroundStyle(ZM.ink3).lineLimit(1).fixedSize()
                            .position(x: min(max(CGFloat(i) / CGFloat(n) * g.size.width, 16), g.size.width - 16), y: 7)
                    }
                }
            }
            .frame(height: 14)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { drawn = true } }
    }
}

/// The room's information sheet in the frost look (the same title and text as the Világos sheet).
private struct ZMTestSulyInfoSheet: View {
    let info: SulyInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        ZMLabel("Súly")
                        Text(info.title).font(.title2.weight(.semibold)).foregroundStyle(ZM.ink)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    }
                    Spacer(minLength: 8)
                    ZMCoinButton(.close, label: "Bezárás") { dismiss() }
                }
                ZMTile(.milk, padding: 18) {
                    ((try? AttributedString(markdown: info.body, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))).map(Text.init)
                     ?? Text(info.body))
                        .font(.body).foregroundStyle(ZM.ink.opacity(0.9)).lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.medium, .large])
        .presentationBackground { ZMGround() }
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
        .vkScheme()
    }
}
