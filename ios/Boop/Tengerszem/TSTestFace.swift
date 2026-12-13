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
                    bodySection.id("body").tsRise(3, shown: shown)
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
        return TSPanel("Egészség") {
            VStack(alignment: .center, spacing: 14) {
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
        let flagged = flaggedMetrics(h.off)
        return VStack(spacing: 12) {
            // the ring says it: n/n in sage when all is in band; the count of what is off, in blush, otherwise
            TSGauge(value: Double(normal), range: 0...Double(max(checked, 1)),
                    tint: h.off.isEmpty ? TS.sage : TS.blushText, size: 104) {
                if h.off.isEmpty {
                    Text("\(normal)/\(checked)").font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(TS.ink).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                } else {
                    Text("\(h.off.count)").font(.system(size: 30, weight: .semibold, design: .rounded))
                        .foregroundStyle(TS.blushText).monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            if !h.off.isEmpty {
                // what is off: one mark per topic (the metric's own symbol), no sentence
                HStack(spacing: 10) {
                    ForEach(flagged, id: \.self) { TSMark($0, tint: TS.blushText, size: 36) }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészség. " + h.headline + ". " + h.sentence
                            + " \(normal) a \(checked) értékből normál.")
    }

    /// The symbols of the flagged kinds: each name in `Hero.off` is a metric title, so its own icon is the topic mark
    /// (a name without a metric falls back to one exclamation mark); duplicates are dropped.
    private func flaggedMetrics(_ names: [String]) -> [String] {
        let all = state.groups.flatMap(\.metrics)
        var out: [String] = []
        for n in names {
            let sym = all.first { $0.title == n }?.icon ?? "exclamationmark"
            if !out.contains(sym) { out.append(sym) }
        }
        return out
    }

    // MARK: - Alvás: the reference's progress card

    private var sleepSection: some View {
        let s = state.sleep
        let measured = s.nights.contains { $0 != nil }
        let waiting = state.hero.loading && s.lastNight == nil && !measured
        return TSPanel("Alvás") {
            VStack(alignment: .leading, spacing: 14) {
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
                    Button(action: onSleep) { sleepFacts(s, measured: measured) }
                        .buttonStyle(TSPressStyle())
                        .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: TS.rInner)
                        .accessibilityLabel(sleepSpoken(s, measured: measured))
                        .accessibilityHint("Megnyitja az éjszaka részleteit")
                        .transition(.opacity)
                }
                actions(log: "Alvás rögzítése", logHint: "Megnyitja az alvás rögzítését", onLog: onSleepLog,
                        detailsLabel: "Alvás részletei", detailsHint: "Megnyitja az éjszaka részleteit", onDetails: onSleep)
            }
            .animation(still ? nil : TSMotion.fog, value: waiting)
        }
    }

    private func sleepFacts(_ s: TestState.Sleep, measured: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(s.lastNight ?? "Nincs éjszaka").font(TSType.hero)
                        .foregroundStyle(s.lastNight == nil ? TS.ink2 : TS.ink)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                        .animation(still ? nil : TSMotion.component, value: s.lastNight)
                    if let t = s.times { sleepTimes(t) }
                }
                Spacer(minLength: 8)
                if !typeSize.isAccessibilitySize {
                    TSIllustration(.moon, radius: 14).frame(width: 56, height: 56)
                        .tsMark(sleepWorse(s) ? "moon.zzz.fill" : nil, tint: TS.blushText, size: 22)
                }
                if let sc = s.score {
                    TSGauge(value: Double(sc), tint: sleepWorse(s) ? TS.blushText : TS.dusk, size: 48,
                            figure: "\(sc)")
                }
                chevron.padding(.top, 4)
            }
            if measured { softNights(s) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .contentShape(Rectangle())
    }

    private func sleepWorse(_ s: TestState.Sleep) -> Bool { s.status?.icon == "exclamationmark.circle.fill" }

    /// „23:10 – 06:22" as a tiny moon → sun pair with the two clock times (the host's string is split on its dash).
    @ViewBuilder private func sleepTimes(_ t: String) -> some View {
        let parts = t.components(separatedBy: "–").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2 {
            HStack(spacing: 6) {
                Image(systemName: "moon.fill").font(TSType.small).foregroundStyle(TS.dusk).accessibilityHidden(true)
                Text(parts[0]).font(TSType.label).monospacedDigit().foregroundStyle(TS.ink2)
                Image(systemName: "arrow.right").font(.caption2).foregroundStyle(TS.ink3).accessibilityHidden(true)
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
                    .fill(TS.dusk.opacity(0.16))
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
        return TSPanel("Súly") {
            VStack(alignment: .leading, spacing: 14) {
                if sulyWaiting {
                    TSSkeleton("Súly") {
                        VStack(alignment: .leading, spacing: 12) {
                            TSBone(130, height: 30)
                            TSBone(170, height: 14)
                            TSBone(height: 84, radius: 12)
                        }
                    }
                    .transition(.opacity)
                } else if sulyProblem, w.kg == nil, let n = w.note {
                    TSProblem(n, retry: retrySuly)
                        .transition(.opacity)
                } else {
                    Button(action: onWeight) { weightFacts(w) }
                        .buttonStyle(TSPressStyle())
                        .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: TS.rInner)
                        .accessibilityLabel(weightSpoken(w))
                        .accessibilityHint("Megnyitja a Súly részleteit")
                        .transition(.opacity)
                    if w.series.count > 1 { weightRidge(w.series) }
                    if let n = w.note {
                        Text(n).font(TSType.small).foregroundStyle(TS.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                actions(log: "Mérés rögzítése", logHint: "Megnyitja a súlymérés rögzítését", onLog: onWeightLog,
                        detailsLabel: "Súly részletei", detailsHint: "Megnyitja a Súly részleteit", onDetails: onWeight)
            }
            .animation(still ? nil : TSMotion.fog, value: sulyWaiting)
        }
    }

    private func weightFacts(_ w: TestState.Weight) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(w.kg ?? "–").font(TSType.hero).foregroundStyle(TS.ink)
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .contentTransition(.numericText())
                    .animation(still ? nil : TSMotion.component, value: w.kg)
                if w.kg != nil { Text("kg").font(TSType.label).foregroundStyle(TS.ink2) }
                Spacer(minLength: 8)
                chevron
            }
            // icon + number rows on one grid (the goal text, the weigh-in day and its delta are in the spoken label)
            if let p = w.pace {
                HStack(spacing: 6) {
                    Image(systemName: w.paceUp.map { $0 ? "arrow.up.right" : "arrow.down.right" } ?? "arrow.right")
                        .font(TSType.small.weight(.semibold)).frame(width: 20).accessibilityHidden(true)
                    Text(p).monospacedDigit()
                }
                .font(TSType.labelStrong)
                .foregroundStyle(w.paceColor)   // the course's verdict, answered in the look (sage / blush / ink)
            }
            if let kg = w.latestKg {
                HStack(spacing: 6) {
                    Image(systemName: "scalemass").font(TSType.small).foregroundStyle(TS.ink2)
                        .frame(width: 20).accessibilityHidden(true)
                    Text("\(kg) kg").font(TSType.bodyStrong).monospacedDigit().foregroundStyle(TS.ink)
                }
            }
            if let t = w.toGoal {
                HStack(spacing: 6) {
                    Image(systemName: "flag.checkered").font(TSType.small).foregroundStyle(TS.ink2)
                        .frame(width: 20).accessibilityHidden(true)
                    Text(t).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .contentShape(Rectangle())
    }

    /// The 30-day trend the host already builds (`Weight.series`) as a ridge, and where today's value sits in its
    /// 30-day range as a thin soft track with a white knob; tap or hold the ridge to read a day.
    private func weightRidge(_ series: [Double]) -> some View {
        let lo = series.min() ?? 0, hi = series.max() ?? 1
        let at = hi > lo ? (series.last ?? lo) - lo : 0
        let frac = hi > lo ? at / (hi - lo) : 0.5
        return VStack(alignment: .leading, spacing: 8) {
            TSRidge(series.map { Optional($0) }, tint: TS.rose, highlight: series.count - 1, height: 84,
                    valueText: { i in "\(testNum(series[i])) kg" })
            VStack(spacing: 4) {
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
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Súlytrend, 30 nap: \(testNum(series.first ?? 0)) kilogrammról \(testNum(series.last ?? 0)) kilogrammra; a mai érték a 30 napos sávod \(testNum(lo)) és \(testNum(hi)) kg közötti tartományában")
    }

    private func weightSpoken(_ w: TestState.Weight) -> String {
        var parts = ["Súly"]
        if let g = w.goal { parts.append(g) }
        parts.append(w.kg.map { "Trend \($0) kg" } ?? "Nincs trendsúly")
        if let p = w.pace { parts.append("Trend, \(p)") }
        if let when = w.latestWhen, let kg = w.latestKg { parts.append("\(when): \(kg) kg") }
        if let d = w.latestDelta { parts.append(d) }
        if let t = w.toGoal { parts.append(t) }
        return parts.joined(separator: ". ")
    }

    // MARK: - Testadatok és célok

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
        return TSPanel("Testadatok") {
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
                } else {
                    Button(action: onTestadatok) { bodyFacts(m, goal: goal, series: series, hasData: hasData) }
                        .buttonStyle(TSPressStyle())
                        .vkZoomSource(ShellPage.testadatok(.page), radius: TS.rInner)
                        .accessibilityLabel(bodySpoken(m, goal: goal, series: series, hasData: hasData))
                        .accessibilityHint("Megnyitja a testadatokat és a célokat")
                        .transition(.opacity)
                }
                TSButton(m.primaryLabel, kind: m.wizard ? .primary : .secondary, icon: "arrow.right",
                         action: m.wizard ? onWizard : onTestadatok)
                    .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
            }
            .animation(still ? nil : TSMotion.fog, value: waiting)
        }
    }

    private func bodyFacts(_ m: TestBodyScene, goal: TDGoalSummary?, series: [Double], hasData: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if hasData {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "flame").font(TSType.label).foregroundStyle(TS.ink2)
                        .frame(width: 20).accessibilityHidden(true)
                    Text(m.base).font(TSType.number).foregroundStyle(TS.ink)
                        .contentTransition(.numericText())
                        .animation(still ? nil : TSMotion.component, value: m.base)
                    Text("kcal").font(TSType.label).foregroundStyle(TS.ink2)
                    Spacer(minLength: 8)
                    chevron
                }
                if let goal { goalPill(goal) }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    TSAtlasNote("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                    chevron.padding(.top, 4)
                }
            }
            if series.count > 1 {
                // the learned base week by week; read-only here (a tap opens the page)
                TSRidge(series.map { Optional($0) }, tint: TS.mossLight, highlight: series.count - 1, height: 56)
                    .allowsHitTesting(false)
                    .padding(.top, 4)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .contentShape(Rectangle())
    }

    private func goalPill(_ goal: TDGoalSummary) -> some View {
        HStack(spacing: 6) {
            Image(systemName: goal.trajectory.symbol).font(TSType.small.weight(.semibold)).accessibilityHidden(true)
            Text(goal.pill).font(TSType.labelStrong).monospacedDigit()
        }
        .foregroundStyle(TS.ink)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background { Capsule().fill(TS.sky.opacity(0.28)) }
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

    // MARK: - Shared pieces

    /// The log button (one tap, the shell's quick sheet) and the way into the room.
    private func actions(log: String, logHint: String, onLog: @escaping () -> Void,
                         detailsLabel: String, detailsHint: String, onDetails: @escaping () -> Void) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                actionButtons(log: log, logHint: logHint, onLog: onLog, detailsLabel: detailsLabel,
                              detailsHint: detailsHint, onDetails: onDetails)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 8) {
                actionButtons(log: log, logHint: logHint, onLog: onLog, detailsLabel: detailsLabel,
                              detailsHint: detailsHint, onDetails: onDetails)
            }
        }
    }

    @ViewBuilder private func actionButtons(log: String, logHint: String, onLog: @escaping () -> Void,
                                            detailsLabel: String, detailsHint: String,
                                            onDetails: @escaping () -> Void) -> some View {
        TSButton(log, kind: .secondary, icon: "plus", wide: false, action: onLog)
            .accessibilityHint(logHint)
        TSButton("Részletek", kind: .ghost, wide: false, action: onDetails)
            .accessibilityLabel(detailsLabel)
            .accessibilityHint(detailsHint)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(TSType.small.weight(.semibold)).foregroundStyle(TS.ink2)
            .accessibilityHidden(true)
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
