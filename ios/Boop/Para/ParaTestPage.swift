import SwiftUI
import BoopCore
import BoopDesign

/// **Test in the mist** — what the body's data and its long trends say.
///
/// Glance: the Egészségfigyelő dial (how many values sit in your own usual range). Explore: last night and the
/// weight trend side by side, then the body data behind the day's budget. Deep dive: every measured value as a row
/// that opens its own trend in place. The one porcelain tile is what there is to do now.
///
/// A pure view over `TestState` — the same state, callbacks and wording as `TestPage`; `TestTab` owns the logic.
struct ParaTestPage: View {
    let state: TestState
    var day: PRHeaderDay
    var week: [NaploWeekDay] = []
    var onCalendar: () -> Void = {}
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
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
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var open: Set<String> = []
    @State private var scrollTo: String?

    var body: some View {
        PRPage(tone: .test, title: "Test", day: day,
               week: Para.week(week, yes: "Volt mérlegelés.", no: "Nem volt mérlegelés."), disabledDays: Para.future(week),
               onPickDay: onPickDay, onWeek: onWeek, onCalendar: onCalendar, onToday: onToday, scrollTo: $scrollTo) {
            watch.id("summary").prArrive(0)
            action.prArrive(1)
            pair.id("sleep").prArrive(2)
            bodyTile.id("body").prArrive(3)
            ForEach(state.groups) { g in group(g).id(g.id) }
        }
        #if DEBUG
        // Simulator review: `-testScroll sleep|summary|body|<group id>`.
        .task {
            guard let to = UserDefaults.standard.string(forKey: "testScroll") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            scrollTo = to
        }
        #endif
    }

    // ── glance: the watch ────────────────────────────────────────────────────────────────────────────────

    private var watch: some View {
        let h = state.hero
        return PRTile(.thin) {
            VStack(alignment: .leading, spacing: 14) {
                PRTileTitle("Egészségfigyelő", trailing: h.dial.map { "\($0.checked) érték" })
                if let d = h.dial {
                    ZStack(alignment: .bottom) {
                        PRDial(value: Double(d.normal) / Double(max(d.checked, 1)), hue: h.off.isEmpty ? PR.better : PR.warn) {
                            Image(systemName: "heart.fill").font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(PRTone.test.accentInk)
                        }
                        PRValue("\(d.normal)/\(d.checked)", unit: "normál", font: .prDisplay).padding(.bottom, 4)
                    }
                    .frame(height: 178)
                    .frame(maxWidth: 380).frame(maxWidth: .infinity)
                }
                if h.loading {
                    VStack(alignment: .leading, spacing: 10) { PRSkeleton(width: 210, height: 18); PRSkeleton(); PRSkeleton(width: 160) }
                        .accessibilityElement(children: .ignore).accessibilityLabel(h.sentence)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(h.headline).font(.prHeadline).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                        Text(h.sentence).font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !h.off.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { offChips(h.off) }
                        VStack(alignment: .leading, spacing: 8) { offChips(h.off) }
                    }
                    .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                                + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
        }
    }

    @ViewBuilder private func offChips(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { name in
            HStack(spacing: 6) {
                Circle().fill(PR.worse).frame(width: 7, height: 7)
                Text(name).font(.prLabel).foregroundStyle(PR.ink)
            }
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(Capsule().fill(.white.opacity(0.14)))
        }
    }

    // ── the one thing to do now (porcelain) ──────────────────────────────────────────────────────────────

    @ViewBuilder private var action: some View {
        if state.hero.connect {
            PRTile(.porcelain) {
                VStack(alignment: .leading, spacing: 14) {
                    PRTileTitle("Egészség app")
                    Text("Kapcsold össze, hogy lássam az órád és a mérleged adatait.").font(.prBody).prInk(2)
                        .fixedSize(horizontal: false, vertical: true)
                    PRPill("Kapcsold össze", icon: "arrow.right", wide: true, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
        } else if showNudge {
            PRTile(.porcelain) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Pontosabb napi keret pár perc alatt").font(.prHeadline).prInk(1).fixedSize(horizontal: false, vertical: true)
                        Text("Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.")
                            .font(.prBody).prInk(2).fixedSize(horizontal: false, vertical: true)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { nudgeButtons }
                        VStack(spacing: 8) { nudgeButtons }
                    }
                }
                .accessibilityElement(children: .contain)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        } else {
            let noNight = state.sleep.lastNight == nil
            PRTile(.porcelain) {
                let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                       : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
                row {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Rögzítés").font(.prHeadline).prInk(1)
                        if let last = state.weight.lastWeighIn {
                            Text("Utolsó mérés: \(last)").font(.prLabel).prInk(3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    HStack(spacing: 8) {
                        PRPill(noNight ? "Alvás" : "Mérés", icon: "plus", action: noNight ? onSleepLog : onWeightLog)
                            .accessibilityLabel(noNight ? "Alvás rögzítése" : "Súly mérése")
                        PRPill(noNight ? "Mérés" : "Alvás", icon: "plus", kind: .secondary, action: noNight ? onWeightLog : onSleepLog)
                            .accessibilityLabel(noNight ? "Súly mérése" : "Alvás rögzítése")
                    }
                }
            }
        }
    }

    @ViewBuilder private var nudgeButtons: some View {
        PRPill("Beállítom", wide: true, action: onNudgeStart).accessibilityHint("Elindítja a vezetett beállítást")
        PRPill("Most nem", kind: .secondary, wide: true, action: onNudgeLater)
            .accessibilityHint("Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.")
    }

    // ── explore: last night and the weight trend ─────────────────────────────────────────────────────────

    private var pair: some View {
        let stacked = typeSize >= .xxLarge
        let layout = stacked ? AnyLayout(VStackLayout(spacing: PR.gap)) : AnyLayout(HStackLayout(alignment: .top, spacing: PR.gap))
        return layout {
            sleepTile.vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: PR.radius)
            weightTile.vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: PR.radius)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var sleepTile: some View {
        let s = state.sleep
        return PRTile(.glass, openLabel: "Alvás részletei", onOpen: onSleep, stretch: true) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Alvás").font(.prHeadline).foregroundStyle(PR.ink)
                        Text("tegnap éjjel").font(.prLabel).foregroundStyle(PR.ink3)
                    }
                    .padding(.trailing, 44)
                    PRValue(s.lastNight ?? "Nincs éjszaka", font: s.lastNight == nil ? .prHeadline : .prNumberSmall)
                    if let t = s.times { Text(t).font(.prLabel).foregroundStyle(PR.ink2) }
                    if let st = s.status { ParaStatus(text: st.text, color: Para.status(st.color), icon: st.icon) }
                    if let sc = s.score { Text("\(sc) pont").font(.prLabel).foregroundStyle(PR.ink2) }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                if !s.nights.compactMap({ $0 }).isEmpty {
                    ParaNightBars(nights: s.nights, band: s.band).frame(height: 64).accessibilityHidden(true)
                }
                PRPill("Rögzítés", icon: "plus", kind: .secondary, wide: true, action: onSleepLog)
                    .accessibilityLabel("Alvás rögzítése")
            }
        }
    }

    private var weightTile: some View {
        let w = state.weight
        return PRTile(.glass, openLabel: "Súly részletei", onOpen: onWeight, stretch: true) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Súly").font(.prHeadline).foregroundStyle(PR.ink)
                        if let g = w.goal { Text(g).font(.prLabel).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true) }
                    }
                    .padding(.trailing, 44)
                    if let kg = w.kg { PRValue(kg, unit: "kg", font: .prNumberSmall) } else { PRValue("–", font: .prNumberSmall) }
                    if let p = w.pace {
                        HStack(spacing: 5) {
                            if let up = w.paceUp {
                                Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.system(size: 11, weight: .bold))
                                    .accessibilityHidden(true)
                            }
                            Text("Trend · \(p)").font(.prLabel)
                        }
                        .foregroundStyle(Para.status(w.paceColor) == PR.ink3 ? PR.ink2 : Para.status(w.paceColor))
                    }
                    if let when = w.latestWhen, let kg = w.latestKg {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(when): \(kg) kg").font(.prLabel).foregroundStyle(PR.ink)
                            if let d = w.latestDelta { Text(d).font(.prLabel).foregroundStyle(PR.ink3) }
                        }
                    }
                    if let t = w.toGoal {
                        HStack(spacing: 6) {
                            Image(systemName: "flag.checkered").font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
                            Text(t).font(.prLabel)
                        }
                        .foregroundStyle(PR.ink)
                    }
                    if let n = w.note { Text(n).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                if w.series.count > 1 {
                    PRMistChart(values: w.series.map { Optional($0) }, hue: PR.terheles).frame(height: 44).accessibilityHidden(true)
                }
                PRPill("Mérés", icon: "plus", kind: .secondary, wide: true, action: onWeightLog)
                    .accessibilityLabel("Súly mérése")
            }
        }
    }

    // ── the body data behind the day's budget ────────────────────────────────────────────────────────────

    private var bodyTile: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return PRTile(.glass, openLabel: "Testadatok és célok megnyitása", onOpen: onTestadatok) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Testadatok és célok").font(.prHeadline).foregroundStyle(PR.ink).padding(.trailing, 44)
                    if hasData {
                        HStack(alignment: .bottom, spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Napi alap").font(.prLabel).foregroundStyle(PR.ink3)
                                PRValue(m.base, unit: "kcal")
                            }
                            if series.count > 1 {
                                PRMistChart(values: series.map { Optional($0) }, hue: PR.regeneracio).frame(height: 52)
                                    .frame(maxWidth: .infinity).accessibilityHidden(true)
                            }
                        }
                        if let goal {
                            HStack(spacing: 6) {
                                Image(systemName: goal.trajectory.symbol).font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
                                Text(goal.pill).font(.prLabel)
                            }
                            .foregroundStyle(PR.ink)
                            .padding(.horizontal, 11).padding(.vertical, 7).background(Capsule().fill(.white.opacity(0.14)))
                        }
                        if let line = m.sourceLine { Text(line).font(.prLabel).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true) }
                        if let f = m.footnote { Text(f).font(.prCaption).foregroundStyle(PR.ink3).fixedSize(horizontal: false, vertical: true) }
                    } else if store?.loading ?? false {
                        PRSkeleton(height: 44).accessibilityLabel("Betöltés")
                    } else {
                        Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                            .font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                if m.wizard {
                    PRPill(m.primaryLabel, icon: "arrow.right", kind: .secondary, wide: true, action: onWizard)
                        .accessibilityHint("Elindítja a vezetett beállítást")
                }
            }
        }
        .vkZoomSource(ShellPage.testadatok(.page), radius: PR.radius)
    }

    // ── deep dive: every measured value, opening its own trend in place ──────────────────────────────────

    @ViewBuilder private func group(_ g: TestState.Group) -> some View {
        PRSectionTitle(g.title)
        if g.metrics.contains(where: \.measured) {
            PRTile(.glass, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(g.metrics.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { PRDivider().padding(.horizontal, PR.pad) }
                        metricRow(m)
                    }
                }
            }
        } else {
            PRTile(.glass) {
                Text(g.empty).font(.prBody).foregroundStyle(PR.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func metricRow(_ m: TestState.Metric) -> some View {
        let isOpen = open.contains(m.id)
        let hasSeries = m.series.compactMap { $0 }.count > 1
        return Button {
            guard hasSeries else { return }
            withAnimation(reduce ? PRMotion.still : PRMotion.component) {
                if isOpen { open.remove(m.id) } else { open.insert(m.id) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: m.icon).font(.system(size: 15, weight: .medium)).foregroundStyle(PR.ink2).frame(width: 22)
                        .accessibilityHidden(true)
                    Text(m.title).font(.prBody).foregroundStyle(PR.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if let v = m.value { PRValue(v, unit: m.unit, font: .pr(22, .regular, relativeTo: .title3)) }
                }
                HStack(alignment: .center, spacing: 10) {
                    if let st = m.status { ParaStatus(text: st.text, color: Para.status(st.color), icon: st.icon).padding(.leading, 32) }
                    Spacer(minLength: 8)
                    if hasSeries, !isOpen {
                        PRMistChart(values: m.series, hue: m.hue).frame(width: 84, height: 24).transition(.opacity)
                    }
                    if hasSeries {
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(PR.ink3)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                    }
                }
                if isOpen {
                    PRMistChart(values: m.series, hue: m.hue, band: m.band).frame(height: 120)
                        .padding(.top, 2).transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                    if m.band != nil {
                        Text("A halvány sáv a saját szokásos tartományod.").font(.prCaption).foregroundStyle(PR.ink3)
                    }
                }
            }
            .padding(.horizontal, PR.pad).padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PRPressStyle(scale: 0.985))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
        .accessibilityHint(hasSeries ? (isOpen ? "Bezárja a grafikont" : "Megnyitja a grafikont") : "")
    }
}

/// Fourteen nights as thin bars in the mist; your usual length is a faint strip, the last night is lit, a missing
/// night is a dotted stub (never a zero bar).
struct ParaNightBars: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?

    var body: some View {
        Canvas { ctx, size in
            guard !nights.isEmpty else { return }
            let vs = nights.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
            let hi = (vs.max() ?? 480) * 1.1
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - v / max(hi, 1)) }
            let slot = size.width / CGFloat(nights.count), w = max(min(slot * 0.5, 6), 2.5)
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 3),
                         with: .color(.white.opacity(0.12)))
            }
            for (i, v) in nights.enumerated() {
                let x = slot * CGFloat(i) + (slot - w) / 2
                let last = i == nights.count - 1
                guard let v else {
                    ctx.stroke(Path { p in p.move(to: CGPoint(x: x + w / 2, y: size.height - 1)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 10)) },
                               with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                    continue
                }
                let top = y(v)
                ctx.fill(Path(roundedRect: CGRect(x: x, y: top, width: w, height: max(size.height - top, 2)), cornerRadius: w / 2),
                         with: .color(.white.opacity(last ? 1 : 0.42)))
            }
        }
    }
}
