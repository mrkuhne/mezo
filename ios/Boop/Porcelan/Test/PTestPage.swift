import SwiftUI
import BoopCore
import BoopDesign

/// **Test in Porcelán** (experiment mezo-r36n9.438): „what does my body data say?" — the coolest page. A drop-in face for
/// `TestPage`: the same `TestState`, the same closures; `TestTab` keeps the stores, tasks, calendar, wizard and connect
/// covers. Top to bottom: the shared header and week strip (weigh-in marks), the body figure on its plinth with the
/// key readings, the Egészségfigyelő, Alvás, Súly, Testadatok, the optional nudge, then the measurement groups.
struct PTestPage: View {
    let state: TestState
    var isToday = true
    var week: [VKWeekDay] = []
    var onCalendar: () -> Void = {}
    var onPickDay: (String) -> Void = { _ in }
    var onShift: (Int) -> Void = { _ in }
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

    @Environment(\.openAccount) private var openAccount
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PCPage(tab: .test, lean: nil) {
            PCHeader(isToday: isToday, onCalendar: onCalendar, onSettings: openAccount, onToday: onToday)
        } content: {
            if !week.isEmpty {
                PCWeekStrip(days: week, hue: .recovery, onPick: onPickDay, onShift: onShift)
                    .padding(.bottom, -8)
            }
            hero
            summary
            sleepGroup
            weightGroup
            testadatokGroup
            if showNudge { nudge.transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97))) }
            ForEach(state.groups) { PTMetricGroup(group: $0) }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: state.hero.loading)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: showNudge)
    }

    // MARK: - Hero: the figure on its plinth, the key readings under it

    /// Only the profile's sex field picks the figure — never a name or a photo (nil / anything else = neutral).
    private var figureName: String {
        switch testadatok?.profile?.sex {
        case "F": "pc-body-female"
        case "M": "pc-body-male"
        default: "pc-body-neutral"
        }
    }

    private func metric(_ id: String) -> TestState.Metric? { state.groups.flatMap(\.metrics).first { $0.id == id } }

    private var hero: some View {
        let s = state
        let w = s.weight
        return VStack(spacing: 16) {
            PCObject(figureName, fallback: "figure.stand", hue: .recovery, size: 176)
                .frame(maxWidth: .infinity)
            PCWell(padding: 16, radius: PC.tileRadius) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .topLeading),
                                         count: typeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: 16) {
                    PCStat("Éjszaka", value: s.sleep.lastNight ?? "–", hue: .sleep)
                    PCStat("Súly · trend", value: w.kg ?? "–", unit: w.kg == nil ? nil : "kg", hue: .recovery)
                    PCStat(w.latestWhen ?? "Utolsó mérés", value: w.latestKg ?? "–", unit: w.latestKg == nil ? nil : "kg")
                    PCStat("Testzsír", value: metric("bodyFat")?.value ?? "–", unit: metric("bodyFat")?.value == nil ? nil : "%")
                    PCStat("Nyugalmi pulzus", value: metric("restingHr")?.value ?? "–",
                           unit: metric("restingHr")?.value == nil ? nil : "/perc", hue: .load)
                    PCStat("HRV", value: metric("hrv")?.value ?? "–", unit: metric("hrv")?.value == nil ? nil : "ms")
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Egészségfigyelő

    private var summary: some View {
        let h = state.hero
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Egészségfigyelő")
            PCWell(padding: 18, radius: PC.tileRadius) {
                if h.loading {
                    VStack(alignment: .leading, spacing: 10) {
                        PCBone(width: 180, height: 18)
                        PCBone(height: 14)
                        PCBone(width: 140, height: 14)
                    }
                    .transition(.opacity)
                } else {
                    let texts = VStack(alignment: .leading, spacing: 8) {
                        Text(h.headline).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Text(h.sentence).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        if !h.off.isEmpty {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) { ForEach(h.off, id: \.self) { PCStatusPill($0, hue: .load) } }
                                VStack(alignment: .leading, spacing: 8) { ForEach(h.off, id: \.self) { PCStatusPill($0, hue: .load) } }
                            }
                        }
                    }
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 14) { texts; dial(h) }
                    } else {
                        HStack(alignment: .center, spacing: 16) { texts; Spacer(minLength: 0); dial(h) }
                    }
                }
            }
            .accessibilityElement(children: .combine)
            if h.connect {
                PCPrimaryButton("Kapcsold össze", symbol: "heart.text.square", action: onConnect)
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
        }
    }

    @ViewBuilder private func dial(_ h: TestState.Hero) -> some View {
        if let d = h.dial {
            PCDial(value: Double(d.normal), max: Double(max(d.checked, 1)), hue: .recovery, size: 88,
                   valueText: "\(d.normal)/\(d.checked)", accessibilityName: "Egészségfigyelő")
        }
    }

    // MARK: - Alvás

    private var sleepGroup: some View {
        let s = state.sleep
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Alvás · tegnap éjjel", door: "Részletek", onDoor: onSleep)
            Button(action: onSleep) {
                PCTile {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(s.lastNight ?? "Nincs éjszaka").font(PCFont.number(36, .semibold, relativeTo: .largeTitle))
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 0)
                            if let t = s.times { Text(t).font(PCFont.body).foregroundStyle(PC.ink3).lineLimit(1) }
                        }
                        if s.status != nil || s.score != nil {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) { sleepPills(s) }
                                VStack(alignment: .leading, spacing: 8) { sleepPills(s) }
                            }
                        }
                        if s.nights.contains(where: { $0 != nil }) {
                            PTNightBars(nights: s.nights, band: s.band).frame(height: 96)
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            HStack { PCSecondaryButton("Rögzítés", symbol: "plus", action: onSleepLog); Spacer(minLength: 0) }
        }
    }

    @ViewBuilder private func sleepPills(_ s: TestState.Sleep) -> some View {
        if let st = s.status { PTStatusPill(status: st) }
        if let sc = s.score { PCStatusPill("\(sc) pont", hue: .sleep) }
    }

    // MARK: - Súly

    private var weightGroup: some View {
        let w = state.weight
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Súly", line: w.goal, door: "Részletek", onDoor: onWeight)
            Button(action: onWeight) {
                PCTile {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(w.kg ?? "–").font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.6)
                            if w.kg != nil { Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                            Spacer(minLength: 0)
                            if let up = w.paceUp {
                                Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.headline.weight(.bold))
                                    .foregroundStyle(paceColor(w)).accessibilityHidden(true)
                            }
                        }
                        if let pace = w.pace {
                            Text("Trend · \(pace)").font(PCFont.bodyStrong).foregroundStyle(paceColor(w))
                        }
                        if w.series.count > 1 {
                            PCSpark(values: w.series.map { Optional($0) }, hue: .recovery).frame(height: 84)
                        }
                        if let kg = w.latestKg, let when = w.latestWhen {
                            Text("\(when): \(kg) kg" + (w.latestDelta.map { " · \($0)" } ?? ""))
                                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        if let g = w.toGoal {
                            Label(g, systemImage: "flag.checkered").font(PCFont.bodyStrong).foregroundStyle(PC.coolDeep)
                        }
                        if let n = w.note {
                            Text(n).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a Súly részleteit")
            HStack { PCSecondaryButton("Mérés", symbol: "plus", action: onWeightLog); Spacer(minLength: 0) }
        }
    }

    /// The old verdict colours (better / worse / quiet) onto the Porcelán ones.
    private func paceColor(_ w: TestState.Weight) -> Color {
        if w.paceColor == VK.better { return PC.better }
        if w.paceColor == VK.worse { return PC.worse }
        return PC.ink2
    }

    // MARK: - Testadatok és célok

    private var testadatokGroup: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Testadatok és célok", door: "Megnyitom", onDoor: onTestadatok)
            Button(action: onTestadatok) {
                PCTile {
                    VStack(alignment: .leading, spacing: 12) {
                        if hasData {
                            Text("Napi alap").pcLabel()
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(m.base).font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                if m.base != "–" { Text("kcal").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                            }
                            if let goal { PCStatusPill(goal.pill, hue: .load) }
                            if let line = m.sourceLine { Text(line).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                        } else if store?.loading ?? false {
                            PCBone(height: 44, radius: 10).accessibilityLabel("Betöltés")
                        } else {
                            Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        if series.count > 1 { PCSpark(values: series.map { Optional($0) }, hue: .recovery).frame(height: 72) }
                        if hasData, let f = m.footnote {
                            Text(f).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            PCPrimaryButton(m.primaryLabel, symbol: "arrow.right") { m.wizard ? onWizard() : onTestadatok() }
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
        }
    }

    // MARK: - The once-only nudge

    private var nudge: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCAtlasNote(title: "Pontosabb napi keret pár perc alatt",
                        text: "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.",
                        door: "Beállítom", onOpen: onNudgeStart)
            HStack { PCSecondaryButton("Most nem", action: onNudgeLater); Spacer(minLength: 0) }
        }
    }
}
