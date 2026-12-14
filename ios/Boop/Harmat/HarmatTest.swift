import SwiftUI
import BoopCore
import BoopDesign

// **Test in the Harmat look** (`mezo-r36n9.433`). `TestTab` keeps the stores, the day and every presentation; this file
// replaces only the face of one prebuilt `TestState`. Role: „Mit mutatnak a testem adatai és a hosszabb távú
// trendjeim?" Glance = the health watch's sentence and the figure with its three callouts (sleep, weight, body data —
// the place a later „digital twin" can grow into); explore = the three lead panels; deep = every trend, grouped.

struct HarmatTestPage: View {
    let state: TestState
    let selected: String
    let today: String
    let weighIns: Set<String>
    var onCalendar: () -> Void = {}
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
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

    private var shown: Date { HarmatDate.date(selected) ?? Date() }
    private var calm: Bool { state.hero.off.isEmpty }
    private var warmth: Double { state.hero.dial == nil ? 0.42 : (calm ? 0.28 : 0.72) }

    var body: some View {
        HMPage(page: "Test", dateChip: HarmatDate.chip(shown), warmth: warmth, onCalendar: onCalendar) {
            HMHeader(page: "Test", dateLine: HarmatDate.line(shown, today: selected == today),
                     days: harmatWeek(selected: selected, today: today, mark: { weighIns.contains($0) ? .done : .none }),
                     onPick: { d in if d <= today { onPickDay(d) } }, onWeek: onWeek, onCalendar: onCalendar)
        } content: {
            VStack(spacing: 24) {
                glance.hmAppear(0)
                sleep.hmAppear(1)
                weight.hmAppear(2)
                body_.hmAppear(3)
                if showNudge {
                    TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater).padding(.horizontal, HM.margin)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
                ForEach(Array(state.groups.enumerated()), id: \.element.id) { i, g in group(g).hmAppear(4 + i) }
            }
            .padding(.top, 20)
        }
    }

    // MARK: Glance — the health watch and the figure

    private var glance: some View {
        let h = state.hero
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Egészségfigyelő").font(.hmCaption).foregroundStyle(HM.ink3)
                if h.loading {
                    VStack(alignment: .leading, spacing: 10) { HMBone(240, height: 22); HMBone(height: 12); HMBone(160, height: 12) }
                        .accessibilityElement(children: .ignore).accessibilityLabel(h.sentence)
                } else {
                    HMVerdict([HMWord(h.headline, h.dial == nil ? .plain : (calm ? .good : .warm))])
                    Text(h.sentence).font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if !h.off.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { ForEach(h.off, id: \.self) { HMChip($0, symbol: "exclamationmark", tone: .warm) } }
                        VStack(alignment: .leading, spacing: 8) { ForEach(h.off, id: \.self) { HMChip($0, symbol: "exclamationmark", tone: .warm) } }
                    }
                    .accessibilityHidden(true)
                }
                if h.connect {
                    HMPillButton("Kapcsold össze", symbol: "link", kind: .go, action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                }
            }
            .accessibilityElement(children: .contain)
            .padding(.horizontal, HM.margin)
            figure.padding(.horizontal, HM.margin)
        }
    }

    private var figure: some View {
        let art = HarmatArt.image(.test, sex: testadatok?.profile?.sex)
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            if !stacked {
                ZStack(alignment: .bottom) {
                    Circle().fill(LinearGradient(colors: [calm ? HM.mintSoft : HM.peachSoft, (calm ? HM.mintSoft : HM.peachSoft).opacity(0.15)],
                                                 startPoint: .top, endPoint: .bottom))
                        .frame(width: 150, height: 150).offset(y: -50)
                    if let art {
                        art.resizable().scaledToFit().frame(width: 150, height: 240)
                    } else {
                        Image(systemName: "figure.stand").font(.system(size: 92, weight: .light)).foregroundStyle(calm ? HM.emerald : HM.coral)
                            .padding(.bottom, 26)
                    }
                    if let d = state.hero.dial {
                        HStack(spacing: 5) {
                            Image(systemName: calm ? "checkmark.circle.fill" : "exclamationmark.circle.fill").font(.caption)
                            Text("\(d.normal)/\(d.checked) normál").font(.hmCaption).monospacedDigit()
                        }
                        .foregroundStyle(calm ? HM.emeraldText : HM.coralText)
                        .padding(.horizontal, 10).frame(height: 26).background(Capsule().fill(HM.panel))
                        .overlay(Capsule().strokeBorder(HM.panelEdge, lineWidth: 1))
                        .offset(y: 8)
                    }
                }
                .frame(width: 150)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(state.hero.dial.map { "\($0.normal) a \($0.checked) értékből normál." } ?? "")
            }
            VStack(spacing: 8) {
                callout("moon.stars.fill", .sleep, "Alvás", state.sleep.lastNight ?? "Nincs éjszaka",
                        state.sleep.score.map { "\($0) pont" }, onSleep)
                    .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: HM.rTile)
                callout("scalemass.fill", .warm, "Súly", state.weight.kg.map { $0 + " kg" } ?? "–", state.weight.pace, onWeight)
                    .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: HM.rTile)
                callout("target", .good, "Testadatok", testadatok?.energy.map { tdKcal($0.baseKcal) + " kcal" } ?? "–",
                        "napi alap", onTestadatok)
                    .vkZoomSource(ShellPage.testadatok(.page), radius: HM.rTile)
            }
        }
        .hmPanel(padding: 14)
    }

    private func callout(_ symbol: String, _ tone: HMTone, _ title: String, _ value: String, _ note: String?,
                         _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                HMIcon(symbol, tone: tone, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.caption.weight(.medium)).foregroundStyle(HM.ink3)
                    Text(value).font(.hmNumberS).monospacedDigit().foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.7)
                    if let note { Text(note).font(.caption2).foregroundStyle(HM.ink2).lineLimit(1).minimumScaleFactor(0.8) }
                }
                Spacer(minLength: 2)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(HM.ink3)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .hmTile(padding: 10)
        }
        .buttonStyle(HMPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)" + (note.map { ", \($0)" } ?? ""))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Explore — Alvás · Súly · Testadatok

    private var sleep: some View {
        let s = state.sleep
        let nights = s.nights.map { $0 ?? 0 }
        let top = max(nights.max() ?? 1, 1)
        return lead("Alvás · tegnap éjjel", primary: ("Részletek", onSleep), secondary: ("Rögzítés", onSleepLog),
                    hint: "Megnyitja az éjszaka részleteit") {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(s.lastNight ?? "Nincs éjszaka").font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let sc = s.score { HMChip("\(sc) pont", tone: .sleep) }
            }
            if let t = s.times { Text(t).font(.subheadline).monospacedDigit().foregroundStyle(HM.ink2) }
            if let st = s.status { status(st) }
            if nights.contains(where: { $0 > 0 }) {
                HMBars(nights.enumerated().map { i, v in
                    HMBars.Bar(id: i, value: v / top, label: "", highlighted: i == nights.count - 1)
                }, tone: .sleep, height: 64)
                .accessibilityHidden(true)
                Text("Az utolsó \(nights.count) éjszaka, a tegnapi kiemelve").font(.hmCaption).foregroundStyle(HM.ink3)
            }
        }
    }

    private var weight: some View {
        let w = state.weight
        return lead("Súly", primary: ("Részletek", onWeight), secondary: ("Mérés", onWeightLog),
                    hint: "Megnyitja a Súly részleteit") {
            if let g = w.goal { Text(g).font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink2) }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(w.kg ?? "–").font(.hmNumberXL).monospacedDigit().foregroundStyle(HM.ink).lineLimit(1).minimumScaleFactor(0.6)
                if w.kg != nil { Text("kg").font(.hmLabel).foregroundStyle(HM.ink3) }
                Spacer(minLength: 6)
                if let p = w.pace {
                    HStack(spacing: 4) {
                        if let up = w.paceUp {
                            Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.heavy)).accessibilityHidden(true)
                        }
                        Text("Trend · \(p)").font(.hmLabel)
                    }
                    .foregroundStyle(w.paceColor)
                }
            }
            if w.series.count > 1 {
                HMSpark(w.series, tone: .warm, pin: w.series.count - 1).frame(height: 70).accessibilityHidden(true)
                Text("30 napos trend").font(.hmCaption).foregroundStyle(HM.ink3)
            }
            if let when = w.latestWhen, let kg = w.latestKg {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(when): \(kg) kg").font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
                    if let d = w.latestDelta { Text(d).font(.footnote).foregroundStyle(HM.ink2) }
                }
            }
            if let t = w.toGoal {
                Label(t, systemImage: "flag.checkered").font(.subheadline.weight(.semibold)).foregroundStyle(HM.ink)
            }
            if let n = w.note { Text(n).font(.footnote).foregroundStyle(HM.ink3) }
        }
    }

    @ViewBuilder private var body_: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        lead("Testadatok és célok", primary: (m.primaryLabel, m.wizard ? onWizard : onTestadatok), secondary: nil,
             hint: m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat", open: onTestadatok) {
            if hasData {
                Text("Napi alap").font(.hmLabel).foregroundStyle(HM.ink2)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(m.base).font(.hmNumberL).monospacedDigit().foregroundStyle(HM.ink)
                    Text("kcal").font(.hmLabel).foregroundStyle(HM.ink3)
                    Spacer(minLength: 6)
                    if let goal { HMChip(goal.pill, symbol: goal.trajectory.symbol, tone: .warm) }
                }
                if let line = m.sourceLine { Text(line).font(.subheadline).foregroundStyle(HM.ink2) }
                if series.count > 1 { HMSpark(series, tone: .good, pin: series.count - 1).frame(height: 60).accessibilityHidden(true) }
                if let f = m.footnote { Text(f).font(.footnote).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true) }
            } else if store?.loading ?? false {
                HMBone(height: 54).accessibilityLabel("Betöltés")
            } else {
                Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                    .font(.subheadline).foregroundStyle(HM.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A lead panel: its content opens the detail, the pills under it are the two acts.
    private func lead<C: View>(_ title: String, primary: (String, () -> Void), secondary: (String, () -> Void)?, hint: String,
                               open: (() -> Void)? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead(title).padding(.horizontal, HM.margin)
            VStack(alignment: .leading, spacing: 14) {
                Button(action: open ?? primary.1) {
                    VStack(alignment: .leading, spacing: 10) { content() }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(HMPress(tick: false))
                .accessibilityElement(children: .combine)
                .accessibilityHint(hint)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { pills(primary, secondary) }
                    VStack(alignment: .leading, spacing: 10) { pills(primary, secondary) }
                }
            }
            .hmPanel()
            .padding(.horizontal, HM.margin)
        }
    }

    @ViewBuilder private func pills(_ primary: (String, () -> Void), _ secondary: (String, () -> Void)?) -> some View {
        HMPillButton(primary.0, symbol: "arrow.right", kind: .go, action: primary.1)
        if let secondary { HMPillButton(secondary.0, symbol: "plus", kind: .quiet, action: secondary.1) }
    }

    private func status(_ st: TestStatus) -> some View {
        HStack(spacing: 5) {
            Image(systemName: st.icon).font(.footnote).accessibilityHidden(true)
            Text(st.text).font(.footnote.weight(.semibold))
        }
        .foregroundStyle(st.color)
    }

    // MARK: Deep — every trend, grouped

    private func group(_ g: TestState.Group) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HMSectionHead(g.title).padding(.horizontal, HM.margin)
            if g.metrics.contains(where: \.measured) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: HM.gap, alignment: .top),
                                         count: typeSize.isAccessibilitySize ? 1 : 2), spacing: HM.gap) {
                    ForEach(g.metrics) { metric($0) }
                }
                .padding(.horizontal, HM.margin)
            } else {
                Text(g.empty).font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).hmPanel().padding(.horizontal, HM.margin)
            }
        }
    }

    private func metric(_ m: TestState.Metric) -> some View {
        let values = m.series.compactMap { $0 }
        let off = m.status.map { $0.color == VK.worse } ?? false
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: m.icon).font(.caption.weight(.semibold)).foregroundStyle(off ? HM.coral : HM.emerald)
                    .accessibilityHidden(true)
                Text(m.title).font(.caption.weight(.medium)).foregroundStyle(HM.ink2).lineLimit(2).minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(m.value ?? "–").font(.hmNumberM).monospacedDigit().foregroundStyle(m.value == nil ? HM.ink3 : HM.ink)
                Text(m.unit).font(.caption).foregroundStyle(HM.ink3)
            }
            if values.count > 1 {
                HMSpark(values, tone: off ? .warm : .good, pin: values.count - 1, fill: false).frame(height: 38)
            } else {
                HMBone(height: 6).padding(.vertical, 16)
            }
            if let st = m.status {
                Text(st.text).font(.caption2.weight(.semibold)).foregroundStyle(st.color).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel(padding: 14, radius: HM.rTile + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}
