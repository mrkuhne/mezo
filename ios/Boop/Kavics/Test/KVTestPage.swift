import SwiftUI
import BoopCore
import BoopDesign

/// **Test** in the Kavics look (`mezo-r36n9.435`): the health watch as the one hero, then Alvás · Súly · Testadatok as
/// three raised scene cards, the setup nudge, and the nine body values as raised trend tiles that each open a metric
/// page. It is fed by the SAME `TestState` and the same action closures as the old `TestPage`; the stores, the sheets
/// and the covers stay on `TestTab`.
struct KVTestPage: View {
    let state: TestState
    let head: KVHead
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
    var onCalendar: () -> Void = {}
    var onToday: () -> Void = {}
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onConnect: () -> Void
    var testadatok: TestadatokStore? = nil
    var showNudge = false
    var onTestadatok: () -> Void = {}
    var onWizard: () -> Void = {}
    var onNudgeStart: () -> Void = {}
    var onNudgeLater: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The metric page that is open (a sheet on the page, outside the scroll content).
    @State private var openMetric: String?

    private var hue: KVHue { .lavender }

    var body: some View {
        ScrollViewReader { proxy in
            KVPage(head: head, onPickDay: onPickDay, onWeek: onWeek, onCalendar: onCalendar, onToday: onToday) {
                VStack(alignment: .leading, spacing: 0) {
                    heroCard.padding(.horizontal, KV.margin).padding(.top, KV.s8).kvArrive(0).id("summary")
                    scenes.kvArrive(1).id("sleep")
                    if showNudge {
                        nudge.padding(.horizontal, KV.margin).padding(.top, KV.s28)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    ForEach(Array(state.groups.enumerated()), id: \.element.id) { i, g in
                        group(g, index: i + 2).kvArrive(i + 2).id(g.id)
                    }
                }
            }
            #if DEBUG
            // Simulator review: `-testScroll sleep|comp|heart|other|summary`, `-testMetric restingHr|…` opens a metric page.
            .task {
                if let id = UserDefaults.standard.string(forKey: "testMetric") {
                    try? await Task.sleep(for: .milliseconds(1500))
                    openMetric = id
                }
                guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(to, anchor: .top) }
            }
            #endif
        }
        .sheet(isPresented: Binding(get: { openMetric != nil }, set: { if !$0 { openMetric = nil } })) {
            if let m = state.groups.flatMap(\.metrics).first(where: { $0.id == openMetric }) {
                KVMetricPage(metric: m).kvSheetStyle([.large])
            }
        }
    }

    // MARK: 0 · the hero — Egészségfigyelő

    private var heroCard: some View {
        let h = state.hero
        let tint = hue.tint
        let content = VStack(alignment: .leading, spacing: KV.s16) {
            HStack(alignment: .top, spacing: KV.s12) {
                VStack(alignment: .leading, spacing: KV.s8) {
                    if h.loading {
                        VStack(alignment: .leading, spacing: 10) { KVBone(width: 200, height: 22); KVBone(width: 150, height: 22) }
                            .padding(.top, 2)
                    } else {
                        Text(h.headline).font(h.headline.count > 40 ? .kv(21, .semibold, relativeTo: .title2) : KVType.title).foregroundStyle(KV.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize {
                    KVHeroArt(name: "kv-hero-test", hue: hue, height: 84).frame(maxWidth: 92)
                }
            }
            if h.loading {
                VStack(alignment: .leading, spacing: 10) { KVBone(height: 12); KVBone(width: 170, height: 12) }
            } else {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: KV.s16))
                                                          : AnyLayout(HStackLayout(alignment: .center, spacing: KV.s16))
                layout {
                    if let d = h.dial {
                        KVRing(value: Double(d.normal) / Double(max(d.checked, 1)), hue: h.off.isEmpty ? hue : .brick, size: 92, line: 10) {
                            Text("\(d.normal)/\(d.checked)").font(KVType.numM).foregroundStyle(h.off.isEmpty ? KV.ink : KVHue.brick.ink)
                        }
                    }
                    // „9 mért érték, mind a szokásos sávodban” restates the ring: the sentence stays only where it
                    // says something the ring does not (what to do, how to connect, still learning).
                    if h.dial == nil || !h.off.isEmpty {
                        Text(h.sentence).font(KVType.body).foregroundStyle(KV.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            if !h.off.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { ForEach(h.off, id: \.self) { KVChip(text: $0, hue: .brick) } }
                    VStack(alignment: .leading, spacing: 8) { ForEach(h.off, id: \.self) { KVChip(text: $0, hue: .brick) } }
                }
                .accessibilityHidden(true)
            }
            if h.connect {
                KVPillButton(title: "Kapcsold össze", kind: .primary, symbol: "link", action: onConnect)
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: h.connect ? .contain : .ignore)
        .accessibilityLabel(h.loading ? "Egészségfigyelő. Betöltöm. Az Egészség adataidat olvasom."
                            : "Egészségfigyelő. " + h.headline + ". " + h.sentence
                            + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
        .accessibilityAddTraits(.isHeader)
        return Group {
            if h.connect { content.kvRaised(tint: tint) } else { content.kvFlat(radius: KV.rCard, tint: tint) }
        }
    }

    // MARK: 1 · Alvás, Súly, Célok

    private var scenes: some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: 1, title: "Alvás, súly, célok", hue: hue)
            VStack(alignment: .leading, spacing: KV.s16) {
                sleepCard
                weightCard
                bodyCard
            }
            .padding(.horizontal, KV.margin)
        }
    }

    private var sleepCard: some View {
        let s = state.sleep
        let off = s.status.map(kvTestIsOff) ?? false
        let ringHue: KVHue = off ? .brick : hue
        let hasFoot = s.score != nil || !s.nights.compactMap({ $0 }).isEmpty
        var spoken = "Alvás, tegnap éjjel. " + (s.lastNight ?? "Nincs éjszaka") + "."
        if let t = s.times { spoken += " \(t)." }
        if let st = s.status { spoken += " \(st.text)." }
        if let sc = s.score { spoken += " \(sc) pont a százból." }
        return VStack(alignment: .leading, spacing: KV.s12) {
            Button(action: onSleep) {
                HStack(alignment: .top, spacing: KV.s12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "moon.zzz.fill").font(.system(size: 12, weight: .semibold))
                            Text("Alvás").kvLabel(hue.ink)
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(KV.ink3)
                        }
                        .foregroundStyle(hue.ink)
                        if let n = s.lastNight {
                            HStack(alignment: .center, spacing: 8) {
                                Text(n).font(KVType.numL).foregroundStyle(off ? KVHue.brick.ink : KV.ink).lineLimit(1).minimumScaleFactor(0.6)
                                if let st = s.status { KVTestStatusMark(status: st, size: 16) }
                            }
                        } else {
                            Text("Nincs éjszaka").font(KVType.headline).foregroundStyle(KV.ink2)
                        }
                        if let t = s.times { Text(t).font(KVType.callout).foregroundStyle(KV.ink2) }
                        if let st = s.status, kvTestNeedsWords(st) { KVTestStatusLine(status: st) }
                    }
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize {
                        KVHeroArt(name: "kv-hero-alvas", hue: hue, height: 64).frame(maxWidth: 72)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            HStack(alignment: .center, spacing: KV.s12) {
                if hasFoot {
                    Button(action: onSleep) {
                        HStack(alignment: .center, spacing: KV.s12) {
                            if let sc = s.score {
                                KVRing(value: Double(sc) / 100, hue: ringHue, size: 56, line: 7) {
                                    Text("\(sc)").font(KVType.numS).foregroundStyle(off ? KVHue.brick.ink : KV.ink)
                                }
                            }
                            if !s.nights.compactMap({ $0 }).isEmpty {
                                KVTestNights(nights: s.nights, band: s.band, hue: hue).frame(height: 56)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.kvPress)
                    .accessibilityHidden(true)
                } else {
                    Spacer(minLength: 0)
                }
                KVRoundButton(symbol: "plus", label: "Rögzítés", hint: "Új alvás rögzítése", action: onSleepLog)
            }
        }
        .padding(KV.s20)
        .kvRaised(tint: hue.tint)
        .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: KV.rCard)
    }

    private var weightCard: some View {
        let w = state.weight
        var spoken = "Súly. " + (w.kg.map { "\($0) kilogramm." } ?? "Nincs adat.")
        if let g = w.goal { spoken += " \(g)." }
        if let p = w.pace { spoken += " Trend \(p)." }
        if let when = w.latestWhen, let kg = w.latestKg { spoken += " \(when): \(kg) kilogramm." }
        if let d = w.latestDelta { spoken += " \(d)." }
        if let t = w.toGoal { spoken += " \(t)." }
        if let n = w.note { spoken += " \(n)" }
        return VStack(alignment: .leading, spacing: KV.s12) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: KV.s12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "scalemass.fill").font(.system(size: 12, weight: .semibold))
                            Text("Súly").kvLabel(hue.ink)
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(KV.ink3)
                        }
                        .foregroundStyle(hue.ink)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(w.kg ?? "–").font(KVType.numL).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.6)
                            if w.kg != nil { Text("kg").font(KVType.callout).foregroundStyle(KV.ink2) }
                        }
                    }
                    if let p = w.pace {
                        HStack(spacing: 6) {
                            if let up = w.paceUp {
                                KVTrend(way: up ? .up : .down, good: kvPaceGood(w.paceColor), size: 13)
                            }
                            Text(p).font(KVType.bodyStrong)
                        }
                        .foregroundStyle(paceInk(w.paceColor))
                    }
                    if w.goal != nil || w.toGoal != nil {
                        HStack(spacing: 8) {
                            Image(systemName: "flag.checkered").font(.system(size: 13, weight: .medium))
                                .foregroundStyle(hue.ink)
                            if let g = w.goal {
                                Text(g.replacingOccurrences(of: "Cél: ", with: "")).font(KVType.callout).foregroundStyle(KV.ink2)
                            }
                            if let t = w.toGoal {
                                Text(kvShortToGoal(t)).font(KVType.bodyStrong).foregroundStyle(KV.ink)
                            }
                        }
                    }
                    if let when = w.latestWhen, let kg = w.latestKg {
                        HStack(spacing: 8) {
                            Text("\(when.replacingOccurrences(of: " mérve", with: "")): \(kg) kg").font(KVType.body).foregroundStyle(KV.ink)
                            if let d = w.latestDelta {
                                Text(d.replacingOccurrences(of: " a trendhez", with: "")).font(KVType.callout).foregroundStyle(KV.ink2)
                            }
                        }
                    }
                    if let n = w.note { Text(n).font(KVType.callout).foregroundStyle(KV.ink3) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint("Megnyitja a Súly részleteit")
            HStack(alignment: .center, spacing: KV.s12) {
                if w.series.count > 1 {
                    Button(action: onWeight) {
                        KVSparkline(values: w.series.map { Optional($0) }, hue: hue).frame(height: 56).contentShape(.rect)
                    }
                    .buttonStyle(.kvPress)
                    .accessibilityHidden(true)
                } else {
                    Spacer(minLength: 0)
                }
                KVRoundButton(symbol: "plus", label: "Mérés", hint: "Új súlymérés rögzítése", action: onWeightLog)
            }
        }
        .padding(KV.s20)
        .kvRaised(tint: hue.tint)
        .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: KV.rCard)
    }

    private var bodyCard: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return VStack(alignment: .leading, spacing: KV.s16) {
            Button(action: onTestadatok) {
                VStack(alignment: .leading, spacing: KV.s12) {
                    HStack(spacing: 6) {
                        Image(systemName: "figure.stand").font(.system(size: 12, weight: .semibold))
                        Text("Testadatok").kvLabel(hue.ink)
                        if !m.wizard { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(KV.ink3) }
                    }
                    .foregroundStyle(hue.ink)
                    if hasData {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "flame.fill").font(.system(size: 14, weight: .medium)).foregroundStyle(hue.ink)
                            Text(m.base).font(KVType.numL).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.6)
                            Text("kcal").font(KVType.callout).foregroundStyle(KV.ink2)
                        }
                        if let goal { KVChip(text: goal.pill, hue: hue, symbol: goal.trajectory.symbol) }
                        if let line = m.sourceLine {
                            Text(line.components(separatedBy: " · ").last ?? line).font(KVType.callout).foregroundStyle(KV.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if series.count > 1 {
                            KVSparkline(values: series.map { Optional($0) }, hue: hue).frame(height: 56).padding(.top, 2)
                        }
                        if let f = m.footnote {
                            Text(f).font(KVType.caption).foregroundStyle(KV.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    } else if store?.loading ?? false {
                        KVBone(height: 38, radius: 12).accessibilityLabel("Betöltés").accessibilityHidden(false)
                    } else {
                        Text("Itt állítod be a testadataidat és a célodat.")
                            .font(KVType.body).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.kvPress)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            if m.wizard {
                HStack {
                    Spacer(minLength: 0)
                    KVRoundButton(symbol: "arrow.right", label: m.primaryLabel, hint: "Elindítja a vezetett beállítást",
                                  primary: true, action: onWizard)
                }
            }
        }
        .padding(KV.s20)
        .kvRaised(tint: hue.tint)
        .vkZoomSource(ShellPage.testadatok(.page), radius: KV.rCard)
    }

    /// The trend's colour: the old state says better (green) or worse (red); anything else is a calm grey.
    private func paceInk(_ c: Color) -> Color {
        if c == VK.worse { return KVHue.brick.ink }
        if c == VK.better { return KVHue.sage.ink }
        return KV.ink2
    }

    // MARK: Nudge

    private var nudge: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            Text("Pontosabb napi keret pár perc alatt").font(KVType.headline).foregroundStyle(KV.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHint("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
            HStack(spacing: KV.s12) {
                Spacer(minLength: 0)
                KVRoundButton(symbol: "xmark", label: "Most nem", hint: "Elrejti ezt a kérdést", action: onNudgeLater)
                KVRoundButton(symbol: "checkmark", label: "Beállítom", hint: "Elindítja a vezetett beállítást",
                              primary: true, action: onNudgeStart)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised()
    }

    // MARK: 2–4 · the metric groups

    @ViewBuilder private func group(_ g: TestState.Group, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            KVSectionLabel(index: index, title: g.title, hue: hue)
            Group {
                if g.metrics.contains(where: \.measured) {
                    tiles(g.metrics)
                } else {
                    Text(g.empty).font(KVType.body).foregroundStyle(KV.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(KV.s20).frame(maxWidth: .infinity, alignment: .leading)
                        .kvFlat(radius: KV.rCard, tint: KV.well.opacity(0.55))
                }
            }
            .padding(.horizontal, KV.margin)
        }
    }

    @ViewBuilder private func tiles(_ ms: [TestState.Metric]) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: KV.s12) { ForEach(ms) { tile($0) } }
        } else {
            VStack(spacing: KV.s12) {
                ForEach(Array(stride(from: 0, to: ms.count, by: 2)), id: \.self) { i in
                    HStack(alignment: .top, spacing: KV.s12) {
                        tile(ms[i])
                        if i + 1 < ms.count { tile(ms[i + 1]) } else { Color.clear.frame(maxWidth: .infinity) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func tile(_ m: TestState.Metric) -> some View {
        Button { openMetric = m.id } label: {
            KVTestTileFace(metric: m, hue: hue)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .kvRaised(radius: KV.rTile, lift: 0.8)
                .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
        .accessibilityHint("Megnyitja a mérés részleteit")
    }
}

// MARK: - Parts

/// What a trend tile shows. Words are kept for the name and the value; „in range” is a small mark, „off” a brick value
/// with an arrow, „no measurement” a dash.
struct KVTestTileFace: View {
    let metric: TestState.Metric
    let hue: KVHue

    var body: some View {
        let parts = kvTestSplitTitle(metric.title)
        let off = metric.status.map(kvTestIsOff) ?? false
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: metric.icon).font(.system(size: 14, weight: .medium)).foregroundStyle(hue.ink)
                    .frame(width: 30, height: 30).background(Circle().fill(hue.tint))
                    .accessibilityHidden(true)
                Text(parts.name).font(KVType.callout).foregroundStyle(KV.ink).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if metric.value != nil, let s = metric.status { KVTestStatusMark(status: s, size: 13) }
            }
            if let v = metric.value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(v).font(KVType.numM).foregroundStyle(off ? KVHue.brick.ink : KV.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Text(metric.unit).font(KVType.caption).foregroundStyle(KV.ink2).lineLimit(1).minimumScaleFactor(0.7)
                }
            } else {
                Text("–").font(KVType.numM).foregroundStyle(KV.ink3)
            }
            if metric.value != nil, let s = metric.status, kvTestNeedsWords(s) { KVTestStatusLine(status: s, small: true) }
            Spacer(minLength: 0)
            if metric.series.compactMap({ $0 }).count > 1 {
                KVSparkline(values: metric.series, band: metric.band, hue: off ? .brick : hue).frame(height: 40)
            }
        }
        .padding(14)
    }
}

/// „Nyugalmi pulzus · 30 nap” → name and period.
func kvTestSplitTitle(_ t: String) -> (name: String, period: String?) {
    let p = t.components(separatedBy: " · ")
    return (p[0], p.count > 1 ? p[1] : nil)
}

/// In range (or better than usual) — a good state that colour and a small mark say without words.
func kvTestIsFine(_ s: TestStatus) -> Bool { s.icon == "checkmark.circle.fill" || s.icon == "arrow.up.circle.fill" }
/// Out of the person's usual band.
func kvTestIsOff(_ s: TestStatus) -> Bool { s.icon == "exclamationmark.circle.fill" }

/// The direction an „off” status words: „Magasabb a szokásosnál” up, „Rövidebb a szokásosnál” down; nil = not said.
func kvTestWay(_ s: TestStatus) -> KVTrend.Way? {
    let t = s.text.lowercased()
    if t.contains("magasabb") || t.contains("hosszabb") || t.contains("több") { return .up }
    if t.contains("alacsonyabb") || t.contains("rövidebb") || t.contains("kevesebb") || t.contains("kisebb") { return .down }
    return nil
}

/// Words stay only where a mark cannot say it: still learning, a stale value, or an off value with no direction.
func kvTestNeedsWords(_ s: TestStatus) -> Bool {
    if kvTestIsFine(s) { return false }
    if kvTestIsOff(s) { return kvTestWay(s) == nil }
    return s.icon != "minus.circle"      // „Nincs mérés” is the dash
}

/// The words-free mark of a status: a check for „in range”, a better-than-usual arrow, a brick arrow for „off”.
struct KVTestStatusMark: View {
    let status: TestStatus
    var size: CGFloat = 13

    var body: some View {
        Group {
            if status.icon == "arrow.up.circle.fill" {
                KVTrend(way: .up, good: true, size: size)
            } else if kvTestIsFine(status) {
                Image(systemName: "checkmark").font(.system(size: size, weight: .bold)).foregroundStyle(KVHue.sage.strong)
            } else if kvTestIsOff(status) {
                if let way = kvTestWay(status) { KVTrend(way: way, good: false, size: size) }
                else { Image(systemName: "exclamationmark").font(.system(size: size, weight: .bold)).foregroundStyle(KVHue.brick.strong) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The pace colour as good / bad for `KVTrend`.
func kvPaceGood(_ c: Color) -> Bool? {
    if c == VK.worse { return false }
    if c == VK.better { return true }
    return nil
}

/// „Még 2,1 kg a célig” → „2,1 kg”; „Elérted a célt” stays.
func kvShortToGoal(_ t: String) -> String {
    var r = t
    if r.hasPrefix("Még ") { r.removeFirst(4) }
    if r.hasSuffix(" a célig") { r.removeLast(8) }
    return r
}

/// A status line with words, for the states a mark cannot carry: learning, stale, off without a direction.
struct KVTestStatusLine: View {
    let status: TestStatus
    var small = false

    private var ink: Color {
        switch status.icon {
        case "checkmark.circle.fill", "arrow.up.circle.fill": KVHue.sage.ink
        case "exclamationmark.circle.fill": KVHue.brick.ink
        default: KV.ink3
        }
    }

    /// „Még tanulom · 2/7 nap” → the count only; the clock glyph says „learning”.
    private var shown: String {
        status.icon == "clock" ? (status.text.components(separatedBy: " · ").last ?? status.text) : status.text
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.icon).font(.system(size: small ? 10 : 12, weight: .semibold)).accessibilityHidden(true)
            Text(shown).font(small ? KVType.caption : KVType.callout).lineLimit(2)
        }
        .foregroundStyle(ink)
    }
}

/// Fourteen nights as small bars with your usual length as a faint strip behind them; the last night is the
/// strong one, a missing night is a dashed stub.
struct KVTestNights: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?
    var hue: KVHue = .lavender

    var body: some View {
        let top = max(nights.compactMap { $0 }.max() ?? 1, 0.0001)
        ZStack(alignment: .bottom) {
            if let band {
                GeometryReader { geo in
                    let lo = geo.size.height * CGFloat(min(1, max(0, band.lowerBound / top)))
                    let hi = geo.size.height * CGFloat(min(1, max(0, band.upperBound / top)))
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(hue.strong.opacity(0.22))
                        .frame(height: max(4, hi - lo))
                        .offset(y: geo.size.height - hi)
                }
            }
            KVMiniBars(values: nights, highlight: nights.count - 1, hue: hue)
        }
        .accessibilityHidden(true)
    }
}
