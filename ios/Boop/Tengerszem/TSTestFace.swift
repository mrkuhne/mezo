import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Tengerszem — the Test page face (design experiment `mezo-r36n9.432`). The host (`TestTab`) keeps every
// store, loader, sheet and cover; this file only draws. The long view of the body: the Egészségfigyelő verdict in
// the mist pane over the lake; then Alvás (fourteen nights as stones against the usual band), Súly (the trend as a
// ridge), Testadatok és célok; then the nine trend series as ridges under three folds (`TSTestTrends.swift`).

extension TestTab {
    /// What the Test tab draws when `TSLook.on`. Every closure is the host's own route or loader.
    var tsFace: some View {
        TSTestFace(
            state: state,
            marks: Dictionary(uniqueKeysWithValues: weighIns.map { ($0, TSDayMark.check) }),
            testadatok: testadatok,
            sulyWaiting: (suly?.loading ?? false) && suly?.snapshot == nil,
            sulyProblem: suly?.problem != nil,
            showNudge: showNudge,
            onCalendar: { calendarOpen = true },
            onSleep: onSleep,
            onSleepLog: { openPick(.quick(.sleep)) },
            onWeight: onWeight,
            onWeightLog: { openPick(.quick(.weight)) },
            onConnect: { connecting = true },
            onTestadatok: onTestadatok,
            onWizard: { wizard = true },
            onNudgeStart: { answerNudge(); wizard = true },
            onNudgeLater: { answerNudge() },
            retrySuly: { Task { await suly?.load(force: true) } },
            retryTestadatok: { Task { await testadatok?.load() } })
    }
}

/// The Test page in the Tengerszem look: a pure view of the host's built state and routes. Its own state is only
/// presentation (the first rise of the sections; the folds live in `TSTestTrends`).
struct TSTestFace: View {
    let state: TestState
    /// The week strip's marks: a check on the days with a weigh-in (the old strip's mark).
    let marks: [String: TSDayMark]
    let testadatok: TestadatokStore?
    /// The Súly snapshot is still on its way and nothing is cached.
    let sulyWaiting: Bool
    let sulyProblem: Bool
    let showNudge: Bool
    let onCalendar: () -> Void
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onConnect: () -> Void
    let onTestadatok: () -> Void
    let onWizard: () -> Void
    let onNudgeStart: () -> Void
    let onNudgeLater: () -> Void
    let retrySuly: () -> Void
    let retryTestadatok: () -> Void

    @State private var shown = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var still

    /// `-testScroll summary|sleep|weight|body|comp|heart|other` (simulator review).
    private var focus: String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "testScroll")
        #else
        return nil
        #endif
    }

    var body: some View {
        let day = TSDay.shared
        ScrollViewReader { proxy in
            TSPage(weather: .test, title: "Test", compactDate: day.compact, onCompactDate: onCalendar,
                   hour: day.plateHour, refresh: nil) {
                TSMainHeader(tab: .test, marks: marks, markHint: "Pipa: aznap volt mérés", onCalendar: onCalendar)
            } content: {
                VStack(alignment: .leading, spacing: TS.gap) {
                    glance.id("summary").tsRise(0, shown: shown)
                    sleepSection.id("sleep").tsRise(1, shown: shown)
                    weightSection.id("weight").tsRise(2, shown: shown)
                    if bodyVisible { bodySection.id("body").tsRise(3, shown: shown) }
                    if showNudge {
                        // embedded unchanged (it follows the look through the old kit)
                        TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    TSTestTrends(groups: state.groups, loading: state.hero.loading, focus: focus)
                        .tsRise(4, shown: shown)
                }
                .padding(.horizontal, TS.margin)
                .padding(.top, TS.gap)
            }
            .onAppear { shown = true }
            #if DEBUG
            .task {
                guard let to = focus else { return }
                try? await Task.sleep(for: .milliseconds(900))
                proxy.scrollTo(to, anchor: .top)
            }
            #endif
        }
    }

    // MARK: - Glance: the Egészségfigyelő verdict as the reference's success modal

    private var glance: some View {
        let h = state.hero
        return TSPanel {
            VStack(alignment: .center, spacing: TS.stack) {
                if h.loading {
                    TSSkeleton("Egészség") {
                        VStack(alignment: .leading, spacing: 10) {
                            TSBone(210, height: 22)
                            TSBone(height: 14)
                            TSBone(160, height: 14)
                        }
                    }
                    .transition(.opacity)
                } else if let d = h.dial {
                    verdict(h, normal: d.normal, checked: d.checked)
                        .transition(.opacity)
                } else {
                    // learning, no fresh measurement, or no Health: what is missing, and the one thing to do
                    TSEmpty(h.headline, line: h.sentence)
                        .transition(.opacity)
                    if h.connect {
                        TSButton("Kapcsold össze", kind: .primary, action: onConnect)
                            .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .animation(still ? nil : TSMotion.fog, value: h.loading)
        }
    }

    private func verdict(_ h: TestState.Hero, normal: Int, checked: Int) -> some View {
        let strip = metricStrip(h.off)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: TS.stack))
            : AnyLayout(HStackLayout(alignment: .center, spacing: TS.stack))
        return layout {
            // the ring says it: n/n in sage when all is in band; the count of what is off, in blush, otherwise
            TSGauge(value: Double(normal), range: 0...Double(max(checked, 1)),
                    tint: h.off.isEmpty ? TS.sage : TS.blushText, size: 64) {
                if h.off.isEmpty {
                    Text("\(normal)/\(checked)").font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(TS.ink).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                } else {
                    Text("\(h.off.count)").font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(TS.blushText).monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            // one small symbol per measured metric (its own icon): the flagged ones in rose, the rest quiet
            if !strip.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 28), spacing: 6, alignment: .center)],
                          alignment: .leading, spacing: 8) {
                    ForEach(Array(strip.enumerated()), id: \.offset) { _, m in
                        Image(systemName: m.symbol).font(.system(size: 17, weight: .regular))
                            .foregroundStyle(m.flagged ? TS.rose : TS.ink3)
                            .frame(width: 28, height: 28)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészség. " + h.headline + ". " + h.sentence
                            + " \(normal) a \(checked) értékből normál.")
    }

    /// The measured metrics' own symbols (flagged ones by their title in `Hero.off`); a flagged name without a metric
    /// falls back to one exclamation mark. Duplicates are dropped, a flagged one wins.
    private func metricStrip(_ off: [String]) -> [(symbol: String, flagged: Bool)] {
        let all = state.groups.flatMap(\.metrics)
        var out: [(symbol: String, flagged: Bool)] = []
        func add(_ sym: String, _ flagged: Bool) {
            if let i = out.firstIndex(where: { $0.symbol == sym }) {
                if flagged { out[i].flagged = true }
            } else { out.append((sym, flagged)) }
        }
        for m in all where m.measured { add(m.icon, off.contains(m.title)) }
        for n in off where !all.contains(where: { $0.title == n }) { add("exclamationmark", true) }
        return out
    }

    // MARK: - Alvás: the reference's progress card

    private var sleepSection: some View {
        let s = state.sleep
        let measured = s.nights.contains { $0 != nil }
        let waiting = state.hero.loading && s.lastNight == nil && !measured
        return TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                if waiting {
                    TSSkeleton("Alvás") {
                        VStack(alignment: .leading, spacing: 12) {
                            TSBone(150, height: 30)
                            TSBone(120, height: 14)
                            TSBone(height: 88, radius: 12)
                        }
                    }
                    .transition(.opacity)
                } else {
                    sleepFacts(s, measured: measured)
                        .transition(.opacity)
                }
            }
            .animation(still ? nil : TSMotion.fog, value: waiting)
        }
    }

    /// The card: head (duration leading, score gauge trailing), the times row with the record „+" as its trailing
    /// anchor, then the bars. Head, times and bars open the night; the „+" opens the logger.
    private func sleepFacts(_ s: TestState.Sleep, measured: Bool) -> some View {
        VStack(alignment: .leading, spacing: TS.stack) {
            Button(action: onSleep) {
                HStack(alignment: .center, spacing: TS.stack) {
                    Text(s.lastNight ?? "Nincs éjszaka").font(TSType.hero)
                        .foregroundStyle(s.lastNight == nil ? TS.ink2 : TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .animation(still ? nil : TSMotion.component, value: s.lastNight)
                    Spacer(minLength: 8)
                    if let sc = s.score {
                        TSGauge(value: Double(sc), tint: TSDirection(good: TSDirection.isGood(s.status)).tint(neutral: TS.dusk), size: 64,
                                figure: "\(sc)")
                            .tsMark(sleepWorse(s) ? "moon.zzz.fill" : nil, tint: TS.rose, size: 22)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: TS.rInner)
            .accessibilityLabel(sleepSpoken(s, measured: measured))
            .accessibilityHint("Megnyitja az éjszaka részleteit")

            HStack(alignment: .center, spacing: TS.stack) {
                if let t = s.times {
                    Button(action: onSleep) {
                        sleepTimes(t).frame(minHeight: TS.touch, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(TSPressStyle())
                    .accessibilityHidden(true)
                }
                Spacer(minLength: 8)
                TSRoundButton("plus", label: "Alvás rögzítése", size: 44, action: onSleepLog)
                    .accessibilityHint("Megnyitja az alvás rögzítését")
            }

            if measured {
                Button(action: onSleep) { softNights(s).contentShape(Rectangle()) }
                    .buttonStyle(TSPressStyle())
                    .accessibilityHidden(true)
            }
        }
        .padding(TS.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }

    private func sleepWorse(_ s: TestState.Sleep) -> Bool { s.status?.icon == "exclamationmark.circle.fill" }

    /// „23:10 – 06:22" as a tiny moon and sun pair with the two clock times (the host's string is split on its dash).
    @ViewBuilder private func sleepTimes(_ t: String) -> some View {
        let parts = t.components(separatedBy: "–").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2 {
            HStack(spacing: 6) {
                Image(systemName: "moon.fill").font(TSType.small).foregroundStyle(TS.dusk).accessibilityHidden(true)
                Text(parts[0]).font(TSType.label).monospacedDigit().foregroundStyle(TS.ink2)
                Image(systemName: "sun.max.fill").font(TSType.small).foregroundStyle(TS.ochre).accessibilityHidden(true)
                Text(parts[1]).font(TSType.label).monospacedDigit().foregroundStyle(TS.ink2)
            }
        } else {
            Text(t).font(TSType.label).monospacedDigit().foregroundStyle(TS.ink2)
        }
    }

    /// Fourteen nights as soft bars (last night solid), the usual band as a faint wash behind them.
    private func softNights(_ s: TestState.Sleep) -> some View {
        let values = s.nights.map { $0 ?? 0 }
        let top = max(values.max() ?? 1, 0.0001)
        let h: CGFloat = 88
        return ZStack(alignment: .bottom) {
            if let band = s.band {
                let lo = CGFloat(min(max(band.lowerBound / top, 0), 1))
                let hi = CGFloat(min(max(band.upperBound / top, 0), 1))
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(TS.sage.opacity(0.18))
                    .frame(height: max((hi - lo) * h, 6))
                    .offset(y: -lo * h)
                    .accessibilityHidden(true)
            }
            TSSoftBars(values, highlight: s.nights.count - 1, tint: TS.dusk, height: h)
        }
        .frame(height: h, alignment: .bottom)
        .frame(maxWidth: .infinity)
    }

    private func sleepSpoken(_ s: TestState.Sleep, measured: Bool) -> String {
        var parts = ["Alvás, tegnap éjjel", s.lastNight ?? "Nincs éjszaka"]
        if let t = s.times { parts.append(t) }
        if let st = s.status { parts.append(st.text) }
        if let sc = s.score { parts.append("\(sc) pont") }
        if measured {
            parts.append("Az utolsó \(s.nights.count) éjszaka oszlopokban"
                         + (s.band.map { ", a szokásos hosszod \(Self.hm($0.lowerBound)) és \(Self.hm($0.upperBound)) között" } ?? ""))
        }
        return parts.joined(separator: ". ")
    }

    /// Minutes in the page's sleep wording: „7 ó 12 p".
    static func hm(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        return "\(m / 60) ó \(m % 60) p"
    }

    // MARK: - Súly: the trend, its pace, the latest weigh-in, the goal — and the trend as a ridge

    private var weightSection: some View {
        let w = state.weight
        let goal = TDGoalSummary(season: testadatok?.season)
        let g = TSWeightGoal(w, goal: goal)
        return TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                if sulyWaiting {
                    TSSkeleton("Súly") {
                        VStack(alignment: .leading, spacing: 12) {
                            TSBone(130, height: 30)
                            TSBone(170, height: 14)
                            TSBone(height: 84, radius: 12)
                        }
                    }
                    .transition(.opacity)
                    weightLogRow
                } else if sulyProblem, w.kg == nil, let n = w.note {
                    TSProblem(n, retry: retrySuly)
                        .transition(.opacity)
                    weightLogRow
                } else {
                    weightCard(w, g: g, goal: goal)
                        .transition(.opacity)
                    if w.series.count > 1 { weightRidge(w.series, g: g) }
                    if let n = w.note {
                        Text(n).font(TSType.small).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .animation(still ? nil : TSMotion.fog, value: sulyWaiting)
        }
    }

    /// Only where the weight card (which carries the „+" in its last row) is not there: loading or a problem.
    private var weightLogRow: some View {
        HStack {
            Spacer(minLength: 0)
            weightLogButton
        }
    }

    private var weightLogButton: some View {
        TSRoundButton("plus", label: "Mérés rögzítése", size: 44, action: onWeightLog)
            .accessibilityHint("Megnyitja a súlymérés rögzítését")
    }

    /// One strong card: the trend kg big, the goal drawn as a target on a track, and under it ONE row — the daily
    /// base kcal (the tap opens Testadatok és célok) and the weight pace, coloured by the user's own goal direction.
    private func weightCard(_ w: TestState.Weight, g: TSWeightGoal, goal: TDGoalSummary?) -> some View {
        let kcal = testadatok?.energy.map { tdKcal($0.baseKcal) }
        let verdict = g.pace(w.paceUp)
        let kcalSpoken: String = {
            guard let k = kcal else { return "Testadatok és célok" }
            return "Napi alap \(k) kcal" + (goal.map { ". " + $0.pill } ?? "")
        }()
        return VStack(alignment: .leading, spacing: TS.stack) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: TS.stack) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(w.kg ?? "–").font(TSType.hero).foregroundStyle(TS.ink)
                            .minimumScaleFactor(0.6).lineLimit(1)
                            .contentTransition(.numericText())
                            .animation(still ? nil : TSMotion.component, value: w.kg)
                        if w.kg != nil { Text("kg").font(TSType.label).foregroundStyle(TS.ink2) }
                        Spacer(minLength: 8)
                    }
                    if g.goal != nil, g.current != nil { goalTrack(g) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: TS.rInner)
            .accessibilityLabel(weightSpoken(w, g: g))
            .accessibilityHint("Megnyitja a Súly részleteit")

            // one row, one grid: flame + base kcal | pace arrow + figure
            HStack(spacing: 12) {
                Button(action: onTestadatok) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "flame").font(TSType.label).foregroundStyle(TS.ink2)
                            .frame(width: 20).accessibilityHidden(true)
                        Text(kcal ?? "–").font(TSType.numberS).foregroundStyle(TS.ink).monospacedDigit()
                            .contentTransition(.numericText())
                        Text("kcal").font(TSType.small).foregroundStyle(TS.ink2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TSPressStyle())
                .vkZoomSource(ShellPage.testadatok(.page), radius: TS.rInner)
                .accessibilityLabel(kcalSpoken)
                .accessibilityHint("Megnyitja a testadatokat és a célokat")

                if let p = w.pace {
                    Button(action: onWeight) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: w.paceUp.map { $0 ? "arrow.up.right" : "arrow.down.right" } ?? "arrow.right")
                                .font(TSType.label.weight(.semibold)).foregroundStyle(verdict.fill)
                                .frame(width: 20).accessibilityHidden(true)
                            Text(p.replacingOccurrences(of: " / ", with: "/"))
                                .font(TSType.numberS).monospacedDigit().foregroundStyle(verdict.text)
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: TS.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TSPressStyle())
                    .accessibilityLabel("Súlytrend tempó, \(p)" + verdict.spoken)
                    .accessibilityHint("Megnyitja a Súly részleteit")
                }
                weightLogButton
            }
        }
        .padding(TS.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }

    /// The goal as a target on a track between where the course started and the goal: a knob where the trend is now,
    /// the stretch walked in sage when it went toward the goal (rose when away), a sage flag + figure at the goal.
    private func goalTrack(_ g: TSWeightGoal) -> some View {
        let cur = g.current ?? 0, goal = g.goal ?? 0
        let start = g.start ?? cur
        let lo = min(start, cur, goal), hi = max(start, cur, goal)
        let span = max(hi - lo, 0.1)
        let walked = g.progress
        return GeometryReader { geo in
            let w = geo.size.width
            let pad: CGFloat = 14
            let usable = max(w - 2 * pad, 1)
            let px: (Double) -> CGFloat = { pad + CGFloat(($0 - lo) / span) * usable }
            let y: CGFloat = 38
            let flagX = min(max(px(goal), 30), max(w - 30, 30))
            ZStack(alignment: .topLeading) {
                Capsule().fill(TS.track).frame(width: w, height: 6).position(x: w / 2, y: y)
                Capsule().fill(walked.fill)
                    .frame(width: max(abs(px(cur) - px(start)), 6), height: 6)
                    .position(x: (px(cur) + px(start)) / 2, y: y)
                Circle().fill(TS.ink3).frame(width: 8, height: 8).position(x: px(start), y: y)
                Capsule().fill(TS.sage).frame(width: 3, height: 18).position(x: px(goal), y: y)
                HStack(spacing: 4) {
                    Image(systemName: "flag.checkered").font(TSType.small.weight(.semibold)).foregroundStyle(TS.sageText)
                    Text(testNum(goal)).font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.sageText)
                }
                .fixedSize()
                .position(x: flagX, y: 10)
                Circle().fill(.white).frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                    .position(x: px(cur), y: y)
            }
        }
        .frame(height: 52)
        .accessibilityHidden(true)
    }

    /// The 30-day trend the host already builds (`Weight.series`) as a ridge, and where today's value sits in its
    /// 30-day range as a thin soft track with a white knob; tap or hold the ridge to read a day.
    private func weightRidge(_ series: [Double], g: TSWeightGoal) -> some View {
        let lo = series.min() ?? 0, hi = series.max() ?? 1
        let at = hi > lo ? (series.last ?? lo) - lo : 0
        let frac = hi > lo ? at / (hi - lo) : 0.5
        return VStack(alignment: .leading, spacing: 8) {
            TSRidge(series.map { Optional($0) }, tint: g.progress == .neutral ? TS.dusk : g.progress.fill,
                    highlight: series.count - 1, height: 84,
                    valueText: { i in "\(testNum(series[i])) kg" })
            if g.goal == nil { VStack(spacing: 4) {
                GeometryReader { g in
                    let x = g.size.width * CGFloat(frac)
                    ZStack(alignment: .leading) {
                        Capsule().fill(TS.sage.opacity(0.22)).frame(height: 6)
                        Circle().fill(.white).frame(width: 20, height: 20)
                            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                            .offset(x: min(max(x - 10, 0), max(g.size.width - 20, 0)))
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 22)
            }
            .accessibilityHidden(true) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Súlytrend, 30 nap: \(testNum(series.first ?? 0)) kilogrammról \(testNum(series.last ?? 0)) kilogrammra; a mai érték a 30 napos sávod \(testNum(lo)) és \(testNum(hi)) kg közötti tartományában")
    }

    private func weightSpoken(_ w: TestState.Weight, g: TSWeightGoal) -> String {
        var parts = ["Súly"]
        if let goal = w.goal { parts.append(goal) }
        parts.append(w.kg.map { "Trend \($0) kg" } ?? "Nincs trendsúly")
        if let p = w.pace { parts.append("Trend, \(p)" + g.pace(w.paceUp).spoken) }
        if let when = w.latestWhen, let kg = w.latestKg { parts.append("\(when): \(kg) kg") }
        if let d = w.latestDelta { parts.append(d) }
        if let t = w.toGoal { parts.append(t) }
        return parts.joined(separator: ". ")
    }

    // MARK: - Testadatok és célok

    /// The base kcal and the goal moved into the weight card; this panel stays for its week-by-week curve, the missing-data
    /// setup button, and while loading / unreachable / empty.
    private var bodyVisible: Bool {
        guard let store = testadatok else { return true }
        let hasData = store.profile != nil || store.energy != nil
        let weeks = store.history?.weeks.count ?? 0
        let missing = store.profile.map { tdMissing(profile: $0, hasGoal: store.hasGoal, sleep: store.sleep) } ?? []
        return !hasData || store.loading || store.problem != nil || weeks > 1 || !missing.isEmpty
    }

    private var bodySection: some View {
        let store = testadatok
        // the same inputs the old scene hands `testBodyScene` (TestScenes.swift, bodyTile)
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        let waiting = !hasData && (store?.loading ?? false)
        let problem = !hasData && !waiting && store?.problem != nil
        return TSPanel {
            VStack(alignment: .leading, spacing: 14) {
                if waiting {
                    TSSkeleton("Testadatok") {
                        VStack(alignment: .leading, spacing: 12) {
                            TSBone(90, height: 12)
                            TSBone(height: 54, radius: 12)
                        }
                    }
                    .transition(.opacity)
                } else if problem {
                    TSProblem("A testadataidat most nem érem el.", retry: retryTestadatok)
                        .transition(.opacity)
                } else if hasData {
                    // the base kcal and the goal live in the weight card; here only its week-by-week curve remains
                    Button(action: onTestadatok) { bodyFacts(m, goal: goal, series: series, hasData: hasData) }
                        .buttonStyle(TSPressStyle())
                        .accessibilityLabel(bodySpoken(m, goal: goal, series: series, hasData: hasData))
                        .accessibilityHint("Megnyitja a testadatokat és a célokat")
                        .transition(.opacity)
                } else {
                    TSAtlasNote("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                }
                // the card itself opens the page; the button stays for the guided setup, or when the card is not there
                if m.wizard || waiting || problem {
                    TSButton(m.primaryLabel, kind: m.wizard ? .primary : .secondary,
                             action: m.wizard ? onWizard : onTestadatok)
                        .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
                }
            }
            .animation(still ? nil : TSMotion.fog, value: waiting)
        }
    }

    private func bodyFacts(_ m: TestBodyScene, goal: TDGoalSummary?, series: [Double], hasData: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "flame").font(TSType.label).foregroundStyle(TS.ink2)
                .frame(width: 20).accessibilityHidden(true)
            // the learned base week by week; read-only here (a tap opens the page)
            TSRidge(series.map { Optional($0) }, tint: TS.mossLight, highlight: series.count - 1, height: 56)
                .allowsHitTesting(false)
        }
        .padding(TS.pad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .contentShape(Rectangle())
    }

    private func bodySpoken(_ m: TestBodyScene, goal: TDGoalSummary?, series: [Double], hasData: Bool) -> String {
        var parts = ["Testadatok és célok"]
        if hasData {
            parts.append("Napi alap \(m.base) kcal")
            if let goal { parts.append(goal.pill) }
            if let l = m.sourceLine { parts.append(l) }
        } else {
            parts.append("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
        }
        if series.count > 1, let first = series.first, let last = series.last {
            parts.append("A napi alap \(series.count) hét alatt: az első héten \(tdKcal(Int(first))), a legutóbbin \(tdKcal(Int(last))) kcal")
        }
        if hasData, let f = m.footnote { parts.append(f) }
        return parts.joined(separator: ". ")
    }

}

/// A reading's status line in the look: the old status (text, colour, glyph) with an outline glyph; the quiet
/// statuses (learning, stale, none) in `ink2` so small text on the ground stays AA.
struct TSTestStatus: View {
    let status: TestStatus

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.icon.replacingOccurrences(of: ".fill", with: ""))
                .font(TSType.small.weight(.semibold)).accessibilityHidden(true)
            Text(status.text).font(TSType.labelStrong).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Self.quiet.contains(status.icon) ? TS.ink2 : status.color)
    }

    /// The glyphs of the grey statuses (`TestStatus.learning`, `.stale`, `.none` and "Ma nincs mérés").
    static let quiet: Set<String> = ["clock", "clock.arrow.circlepath", "minus.circle"]
}

/// Which way a value moved against what the user wants: toward the goal / the good side is sage, away is rose, and
/// without a known direction nothing is judged (owner round 5b: green toward the reach, red toward the limit).
enum TSDirection {
    case toward, away, neutral

    /// `true` = the good way, `false` = the bad way, `nil` = no judgement.
    init(good: Bool?) { self = good.map { $0 ? .toward : .away } ?? .neutral }

    var fill: Color { tint(neutral: TS.ink3) }
    func tint(neutral n: Color) -> Color {
        switch self { case .toward: TS.sage; case .away: TS.rose; case .neutral: n }
    }
    /// For numbers and text on the glass (the AA-safe tints).
    var text: Color { switch self { case .toward: TS.sageText; case .away: TS.blushText; case .neutral: TS.ink } }
    /// Spoken, so the colour is never the only carrier.
    var spoken: String {
        switch self { case .toward: ", a cél felé"; case .away: ", a céltól távolodva"; case .neutral: "" }
    }

    /// The host's existing status as a judgement: normal / better = good, the "worse" glyph = bad, the rest none.
    static func isGood(_ st: TestStatus?) -> Bool? {
        guard let st else { return nil }
        if st.icon == "exclamationmark.circle.fill" { return false }
        if st.icon == "checkmark.circle.fill" || st.text == TestStatus.better.text { return true }
        return nil
    }
}

/// The weight goal read from the data: the trend now, the target kg and the start of the course. Direction is
/// sign(goal − current); no goal (or a maintain course) means no direction and no colour judgement.
struct TSWeightGoal {
    let current: Double?
    let goal: Double?
    let start: Double?

    init(_ w: TestState.Weight, goal g: TDGoalSummary?) {
        current = w.kg.flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) } ?? w.series.last
        goal = g?.targetKg
        start = g?.startKg ?? w.series.first
    }

    /// +1 the goal is above (bulking), −1 below (cutting), 0 reached / none.
    var sign: Int? {
        guard let c = current, let t = goal else { return nil }
        let d = t - c
        return abs(d) < 0.05 ? 0 : (d > 0 ? 1 : -1)
    }

    /// Is the pace (up = gaining) moving toward the goal?
    func pace(_ up: Bool?) -> TSDirection {
        guard let s = sign, s != 0, let up else { return .neutral }
        return (up ? 1 : -1) == s ? .toward : .away
    }

    /// The stretch walked since the start, toward or away from the goal.
    var progress: TSDirection {
        guard let c = current, let t = goal, let st = start else { return .neutral }
        if sign == 0 { return .toward }
        let d = c - st
        if abs(d) < 0.05 { return .neutral }
        return d * (t - st) > 0 ? .toward : .away
    }
}
