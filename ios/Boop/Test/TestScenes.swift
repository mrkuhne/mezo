import SwiftUI
import BoopCore
import BoopDesign

// The Test tab on the Rosé scaffold (mezo-r36n9.429): Alvás as one wide pane, Súly and Testadatok as two tiles, the
// metric groups as pearl rows that open their trend chart in place.

/// The status's meaning in the Rosé colours (the glyph and the words always say it too).
private func rzStatusColor(_ s: TestStatus) -> Color {
    switch s.icon {
    case "checkmark.circle.fill", "arrow.up.circle.fill": RZ.good
    case "exclamationmark.circle.fill": RZ.watch
    default: RZ.ink3
    }
}

/// One group of measurements: a section head and one pearl row per metric; a tap opens that metric's trend card
/// under its row (one open at a time).
struct TestGroupCarousel: View {
    let group: TestState.Group
    @State private var openId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RZSectionHead(group.title) { EmptyView() }
            if group.metrics.contains(where: \.measured) {
                VStack(spacing: 10) {
                    ForEach(group.metrics) { m in
                        row(m)
                        if openId == m.id {
                            VKTrendCard(icon: m.icon, title: m.title, value: m.value, unit: m.unit,
                                        status: m.status.map { ($0.text, $0.color, $0.icon) }, series: m.series, band: m.band,
                                        hue: m.hue, accessibility: m.accessibility)
                                .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                        }
                    }
                }
                .rzAnimation(RZMotion.component, value: openId)
            } else {
                Text(group.empty).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                    .rzPane()
            }
        }
    }

    private func row(_ m: TestState.Metric) -> some View {
        let isOpen = openId == m.id
        return RZPillRow(symbol: m.icon, medal: .hue(m.hue), title: m.title, detail: m.status?.text,
                         action: { openId = isOpen ? nil : m.id }) {
            HStack(spacing: 8) {
                if let st = m.status {
                    Image(systemName: st.icon).font(.footnote.weight(.semibold)).foregroundStyle(rzStatusColor(st))
                        .accessibilityHidden(true)
                }
                RZValue(m.value ?? "–", unit: m.value == nil ? nil : m.unit)
            }
        }
        .accessibilityHint(isOpen ? "Elrejti a grafikont" : "Megmutatja a grafikont")
    }
}

// MARK: - Alvás wide pane · Súly and Testadatok tiles

struct TestSceneCarousel: View {
    let state: TestState
    let testadatok: TestadatokStore?
    let onSleep: () -> Void
    let onSleepLog: () -> Void
    let onWeight: () -> Void
    let onWeightLog: () -> Void
    let onTestadatok: () -> Void
    let onWizard: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.xl) {
            VStack(alignment: .leading, spacing: 12) {
                RZSectionHead("Alvás") { EmptyView() }
                sleepPane.vkZoomSource(ShellPage.room(RoomEntry(.alvas))).id("sleep")
            }
            VStack(alignment: .leading, spacing: 12) {
                RZSectionHead("Súly és testadatok") { EmptyView() }
                // two tiles side by side; stacked at the accessibility sizes
                let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: RZ.Space.m))
                                                        : AnyLayout(HStackLayout(alignment: .top, spacing: RZ.Space.m))
                pair {
                    weightTile.vkZoomSource(ShellPage.room(RoomEntry(.suly)))
                    bodyTile.vkZoomSource(ShellPage.testadatok(.page))
                }
            }
        }
    }

    private func big(_ t: String, _ unit: String? = nil, size: CGFloat = 40) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(t).font(RZType.number(size)).monospacedDigit().foregroundStyle(RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.55)
            if let unit { Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(RZ.ink2) }
        }
    }

    // MARK: Alvás

    private var sleepPane: some View {
        let s = state.sleep
        return VStack(alignment: .leading, spacing: 14) {
            Button(action: onSleep) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tegnap éjjel").rzLabel(RZTone.test.accent)
                    big(s.lastNight ?? "Nincs éjszaka", size: 44)
                    if let t = s.times { Text(t).font(.subheadline).foregroundStyle(RZ.ink2) }
                    HStack(spacing: 10) {
                        if let st = s.status {
                            HStack(spacing: 5) {
                                Image(systemName: st.icon).accessibilityHidden(true)
                                Text(st.text)
                            }
                            .font(.footnote.weight(.semibold)).foregroundStyle(rzStatusColor(st))
                        }
                        if let sc = s.score { RZTag("\(sc) pont") }
                    }
                    if !s.nights.compactMap({ $0 }).isEmpty {
                        TestNightBars(nights: s.nights, band: s.band, hue: VK.alvas, light: VK.alvas2)
                            .frame(height: 96)
                            .rzWell()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { sleepButtons }
                VStack(spacing: 8) { sleepButtons }
            }
        }
        .rzPane()
    }

    @ViewBuilder private var sleepButtons: some View {
        RZPillButton("Részletek", symbol: "arrow.right", style: .secondary, action: onSleep)
        RZPillButton("Rögzítés", symbol: "plus", style: .quiet, action: onSleepLog)
    }

    // MARK: Súly

    private var weightTile: some View {
        let w = state.weight
        return VStack(alignment: .leading, spacing: 12) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Súly").rzLabel(RZTone.test.accent)
                    if let g = w.goal { Text(g).font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true) }
                    // the trend is the hero; the scale's latest weigh-in sits under it
                    if let kg = w.kg { big(kg, "kg") } else { big("–") }
                    if let p = w.pace {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            if let up = w.paceUp {
                                Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                                    .font(.footnote.weight(.heavy)).accessibilityHidden(true)
                            }
                            Text("Trend · \(p)").fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.footnote.weight(.semibold)).foregroundStyle(w.paceColor)
                    }
                    if let when = w.latestWhen, let kg = w.latestKg {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(when): \(kg) kg").font(RZType.rowTitle).foregroundStyle(RZ.ink)
                            if let d = w.latestDelta { Text(d).font(.footnote).foregroundStyle(RZ.ink2) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    if let t = w.toGoal {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "flag.checkered").font(.footnote).foregroundStyle(RZ.copperText).accessibilityHidden(true)
                            Text(t).font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    if let n = w.note { Text(n).font(.footnote).foregroundStyle(RZ.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a Súly részleteit")
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                RZPillButton("Részletek", symbol: "arrow.right", style: .secondary, action: onWeight)
                RZPillButton("Mérés", symbol: "plus", style: .quiet, action: onWeightLog)
            }
        }
        .rzPane(padding: 14)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: Testadatok és célok

    private var bodyTile: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return VStack(alignment: .leading, spacing: 12) {
            Button(action: onTestadatok) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Testadatok és célok").rzLabel(RZTone.test.accent)
                    if hasData {
                        Text("Napi alap").font(.footnote).foregroundStyle(RZ.ink2)
                        big(m.base, "kcal")
                        if let goal { TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol) }
                        if let line = m.sourceLine { Text(line).font(.footnote).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true) }
                    } else if store?.loading ?? false {
                        RoundedRectangle(cornerRadius: 8).fill(RZ.well).frame(height: 40).accessibilityLabel("Betöltés")
                    } else {
                        Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                            .font(.footnote).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    if series.count > 1 { TDSpark(values: series, hue: VK.regen).frame(height: 56) }
                    if hasData, let f = m.footnote { Text(f).font(.footnote).foregroundStyle(RZ.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            Spacer(minLength: 0)
            RZPillButton(m.primaryLabel, symbol: "arrow.right", style: .secondary, action: m.wizard ? onWizard : onTestadatok)
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
        }
        .rzPane(padding: 14)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
