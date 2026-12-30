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
    /// The day shown (nil = today); a day is chosen in the calendar.
    var day: Date?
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

    @Environment(\.openAccount) private var openAccount
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PCPage(tab: .test, lean: nil) {
            PCHeader(isToday: isToday, day: day, onCalendar: onCalendar, onSettings: openAccount, onToday: onToday)
        } content: {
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

    // MARK: - Hero: the key readings with the person beside them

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
        // the readings stand in one column, the person beside them, as tall as the column (owner's first reference)
        return PCSceneCard(hue: .lavender, scene: "test", object: figureName, fallback: "figure.stand", height: 330, share: 0.43,
                           zoom: 1.2, rise: 26, objectSize: 176) {
            VStack(alignment: .leading, spacing: 18) {
                PTReading(symbol: "scalemass.fill", hue: .lavender, label: "Súly", value: w.kg ?? "–",
                              unit: w.kg == nil ? nil : "kg",
                              arrow: w.paceUp.map { (up: $0, color: paceColor(w)) },
                              today: w.kg == nil ? nil : w.latestKg, todayWhen: w.latestWhen ?? "Utolsó mérés",
                              fullLabel: "Súly, trend")
                PTReading(symbol: "moon.fill", hue: .sleep, label: "Alvás", value: s.sleep.lastNight ?? "–",
                                  status: s.sleep.status, fullLabel: "Éjszaka")
                        PTReading(symbol: "percent", hue: .lavender, label: "Testzsír", value: metric("bodyFat")?.value ?? "–",
                                  unit: metric("bodyFat")?.value == nil ? nil : "%", status: metric("bodyFat")?.status)
                        PTReading(symbol: "heart.fill", hue: .load, label: "Pulzus", value: metric("restingHr")?.value ?? "–",
                                  unit: metric("restingHr")?.value == nil ? nil : "/perc", status: metric("restingHr")?.status,
                                  fullLabel: metric("restingHr")?.name ?? "Nyugalmi pulzus")
                        PTReading(symbol: "waveform.path.ecg", hue: .recovery, label: "HRV", value: metric("hrv")?.value ?? "–",
                                  unit: metric("hrv")?.value == nil ? nil : "ms", status: metric("hrv")?.status)
            }
        }
    }

    // MARK: - Egészségfigyelő

    private var summary: some View {
        let h = state.hero
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Egészségfigyelő")
            PCTile(padding: 18, radius: PC.tileRadius, tint: .recovery) {
                if h.loading {
                    VStack(alignment: .leading, spacing: 10) {
                        PCBone(width: 180, height: 18)
                        PCBone(height: 14)
                        PCBone(width: 140, height: 14)
                    }
                    .transition(.opacity)
                } else {
                    let allIn = h.dial.map { $0.normal >= $0.checked } ?? true
                    let center = VStack(alignment: .leading, spacing: 8) {
                        if let d = h.dial {
                            HStack(spacing: 5) {
                                ForEach(0..<max(d.checked, 0), id: \.self) { i in
                                    Circle().fill((i < d.normal ? PCHue.recovery : PCHue.load).strong).frame(width: 9, height: 9)
                                }
                            }
                            .accessibilityHidden(true)
                        } else {
                            Text(h.headline).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                            if let wait = h.wait {
                                // the ring's place while the usual ranges are learned: what there is of what it needs
                                PCWaitLine(wait, sentence: TestState.Hero.waitSentence, hue: .recovery)
                            }
                        }
                        if !h.off.isEmpty {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) { ForEach(h.off, id: \.self) { PCStatusPill($0, hue: .load) } }
                                VStack(alignment: .leading, spacing: 8) { ForEach(h.off, id: \.self) { PCStatusPill($0, hue: .load) } }
                            }
                        }
                    }
                    let heart = PCObject("pc-ico-heart", fallback: "heart.fill", hue: allIn ? .recovery : .load, size: 40, plinth: false)
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 14) { heart; center; dial(h) }
                    } else {
                        HStack(alignment: .center, spacing: 14) { heart; center; Spacer(minLength: 0); dial(h) }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            // the dial's count is spoken here too: the card is one element, so the dial's own label is not read (old page parity)
            .accessibilityLabel(h.loading ? "Egészségfigyelő, betöltés"
                                : h.wait.map { "Egészségfigyelő: \(h.headline). " + PCWaitWords.spoken(title: nil, state: .init($0), sentence: TestState.Hero.waitSentence) }
                                ?? "Egészségfigyelő: \(h.headline). \(h.sentence)"
                                + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? "")
                                + (h.off.isEmpty ? "" : " Eltér: \(h.off.joined(separator: ", "))."))
            if h.connect {
                PCPrimaryButton("Kapcsold össze", symbol: "heart.text.square", action: onConnect)
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
        }
    }

    @ViewBuilder private func dial(_ h: TestState.Hero) -> some View {
        if let d = h.dial {
            PCDial(value: Double(d.normal), max: Double(max(d.checked, 1)), hue: (d.normal >= d.checked ? .recovery : .load), size: 88,
                   valueText: "\(d.normal)/\(d.checked)", parts: d.checked, accessibilityName: "Egészségfigyelő")
        }
    }

    // MARK: - Alvás

    /// One hero number (the night), the score as a small dial, the status as a tinted glyph, the nights as bars.
    private var sleepGroup: some View {
        let s = state.sleep
        let spoken = ["Alvás", s.lastNight ?? "nincs éjszaka", s.times, s.status?.text, s.score.map { "\($0) pont" }].compactMap { $0 }.joined(separator: ", ")
        return VStack(alignment: .leading, spacing: PC.gap) {
            HStack(spacing: 8) {
                PCGroupHead("Alvás")
                Spacer(minLength: 0)
                PCRoundButton("plus", label: "Alvás rögzítése", action: onSleepLog)
                PCRoundButton("arrow.right", label: "Alvás részletei", action: onSleep)
            }
            Button(action: onSleep) {
                PCTile(tint: .sleep) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 10) {
                            PCObject("pc-obj-sleep", fallback: "moon.fill", hue: .sleep, size: 34, plinth: false)
                            Text(s.lastNight ?? "–").font(PCFont.number(36, .semibold, relativeTo: .largeTitle))
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            if let st = s.status { PTStatusIcon(status: st) }
                            Spacer(minLength: 0)
                            if let sc = s.score {
                                PCDial(value: Double(sc), max: 100, hue: .sleep, size: 64, valueText: "\(sc)", accessibilityName: "Alvás pontszám")
                            }
                        }
                        if s.nights.contains(where: { $0 != nil }) {
                            PTNightBars(nights: s.nights, band: s.band).frame(height: 88)
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            // the card opens its page with the zoom, as on the shipping page (kanon §4)
            .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: PC.tileRadius)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
        }
    }

    // MARK: - Súly

    /// One hero number, the pace as an arrow + the weekly rate, the trend as a spark; the goal is one flag line.
    private var weightGroup: some View {
        let w = state.weight
        let spoken = ["Súly", w.kg.map { "\($0) kg" }, w.pace, w.goal,
                      w.latestKg.map { "\(w.latestWhen ?? "Utolsó mérés"): \($0) kg" + (w.latestDelta.map { ", \($0)" } ?? "") },
                      w.toGoal, w.note].compactMap { $0 }.joined(separator: ". ")
        return VStack(alignment: .leading, spacing: PC.gap) {
            HStack(spacing: 8) {
                PCGroupHead("Súly")
                Spacer(minLength: 0)
                PCRoundButton("plus", label: "Mérés rögzítése", action: onWeightLog)
                PCRoundButton("arrow.right", label: "Súly részletei", action: onWeight)
            }
            Button(action: onWeight) {
                PCTile(tint: .recovery) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            PCObject("pc-obj-test", fallback: "scalemass.fill", hue: .recovery, size: 34, plinth: false)
                            Text(w.kg ?? "–").font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                .lineLimit(1).minimumScaleFactor(0.6)
                            if w.kg != nil { Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2) }
                            Spacer(minLength: 0)
                            if let up = w.paceUp {
                                HStack(spacing: 4) {
                                    PCSymbol(up ? "arrow.up.right" : "arrow.down.right").font(.headline.weight(.bold))
                                    if let pace = w.pace { Text(pace).font(PCFont.bodyStrong).lineLimit(1).minimumScaleFactor(0.7) }
                                }
                                .foregroundStyle(paceColor(w))
                            } else if let pace = w.pace {
                                Text(pace).font(PCFont.bodyStrong).foregroundStyle(paceColor(w))
                            }
                        }
                        if w.series.count > 1 {
                            PCSpark(values: w.series.map { Optional($0) }, hue: .recovery).frame(height: 76)
                        }
                        if let g = w.toGoal {
                            HStack(spacing: 6) {
                                PCSymbol("flag.checkered").accessibilityHidden(true)
                                Text(g)
                            }
                            .font(PCFont.bodyStrong).foregroundStyle(PC.coolDeep)
                        }
                        if let n = w.note {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                PCSymbol("wifi.slash").accessibilityHidden(true)
                                Text(n).fixedSize(horizontal: false, vertical: true)
                            }
                            .font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                }
            }
            .buttonStyle(PCPress())
            .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: PC.tileRadius)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Megnyitja a Súly részleteit")
        }
    }

    /// The old verdict colours (better / worse / quiet) onto the Porcelán ones.
    private func paceColor(_ w: TestState.Weight) -> Color {
        if w.paceColor == VK.better { return PC.better }
        if w.paceColor == VK.worse { return PC.worse }
        return PC.ink2
    }

    // MARK: - Testadatok és célok

    /// A flame and the daily base as the one number, the goal as a pill, the base history as a spark. The source line,
    /// the footnote and the „Napi alap" label go to VoiceOver.
    private var testadatokGroup: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let learned = store?.energy?.baseSource == "learned"
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: learned, hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        let spoken = hasData
            ? (["Napi alap: \(m.base)" + (m.base == "–" ? "" : " kalória"), goal?.pill, m.sourceLine, m.footnote].compactMap { $0 }.joined(separator: ". "))
            : "Add meg a testadataidat és a célod."
        return VStack(alignment: .leading, spacing: PC.gap) {
            HStack(spacing: 8) {
                PCGroupHead("Testadatok és célok")
                Spacer(minLength: 0)
                PCRoundButton("arrow.right", label: "Testadatok megnyitása", action: onTestadatok)
            }
            Button(action: onTestadatok) {
                PCTile(tint: .food) {
                    VStack(alignment: .leading, spacing: 12) {
                        if hasData {
                            HStack(alignment: .center, spacing: 10) {
                                PCObject("pc-ico-flame", fallback: "flame.fill", hue: .food, size: 34, plinth: false)
                                Text(m.base).font(PCFont.number(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                if m.base != "–" { Text("kcal").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink2) }
                                Spacer(minLength: 0)
                                if store?.energy != nil {
                                    PCSymbol(learned ? "checkmark.seal.fill" : "function").font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(learned ? PC.recovery : PC.ink3)
                                }
                            }
                            if let goal { PCStatusPill(goal.pill, hue: .food) }
                        } else if store?.loading ?? false {
                            PCBone(height: 44, radius: 10)
                        } else {
                            Text("Add meg a testadataidat és a célod.")
                                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        if series.count > 1 { PCSpark(values: series.map { Optional($0) }, hue: .recovery).frame(height: 60) }
                    }
                }
            }
            .buttonStyle(PCPress())
            .vkZoomSource(ShellPage.testadatok(.page), radius: PC.tileRadius)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            if m.wizard {
                PCPrimaryButton(m.primaryLabel, symbol: "arrow.right", action: onWizard)
                    .accessibilityHint("Elindítja a vezetett beállítást")
            }
        }
    }

    // MARK: - The once-only nudge

    private var nudge: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCAtlasNote(title: "Pontosabb napi keret pár perc alatt",
                        text: "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.",
                        door: "Beállítom", onOpen: onNudgeStart)
            HStack { PCRoundButton("xmark", label: "Most nem", action: onNudgeLater); Spacer(minLength: 0) }
        }
    }
}
