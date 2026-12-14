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
        // A row with a usual range reads against its band meter; the status words go to VoiceOver. A row without one
        // (learning, stale, no measurement) keeps its short status text.
        let meter = bandMeter(m)
        let value = m.value.map { $0 + (m.unit.isEmpty ? "" : " " + m.unit) } ?? "nincs érték"
        return RZPillRow(symbol: m.icon, medal: .hue(m.hue), title: m.title, detail: meter == nil ? m.status?.text : nil,
                         action: { openId = isOpen ? nil : m.id }) {
            HStack(spacing: 8) {
                if let meter, let st = m.status { RZMeter(value: meter.value, hue: rzStatusColor(st), height: 6, band: meter.band).frame(width: 44) }
                if let st = m.status {
                    Image(systemName: st.icon).font(.footnote.weight(.semibold)).foregroundStyle(rzStatusColor(st))
                        .accessibilityHidden(true)
                }
                RZValue(m.value ?? "–", unit: m.value == nil ? nil : m.unit)
            }
        }
        .accessibilityLabel([m.title, m.status?.text, value].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(isOpen ? "Elrejti a grafikont" : "Megmutatja a grafikont")
    }
}

extension TestGroupCarousel {
    /// The latest reading and the usual range on one scale (the series and the band decide the span).
    fileprivate func bandMeter(_ m: TestState.Metric) -> (value: Double, band: ClosedRange<Double>)? {
        guard let band = m.band, m.status != nil else { return nil }
        let vals = m.series.compactMap { $0 }
        guard let cur = vals.last else { return nil }
        let lo = min(vals.min() ?? cur, band.lowerBound), hi = max(vals.max() ?? cur, band.upperBound)
        let span = hi - lo
        guard span > 0 else { return nil }
        let pad = span * 0.1, a = lo - pad, b = hi + pad
        func f(_ v: Double) -> Double { (v - a) / (b - a) }
        return (f(cur), f(band.lowerBound)...f(band.upperBound))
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
        VStack(alignment: .leading, spacing: 32) {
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

    private func big(_ t: String, _ unit: String? = nil, size: CGFloat = 48) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(t).font(RZType.number(size)).monospacedDigit().foregroundStyle(RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.55)
            if let unit { Text(unit).rzLabel(RZ.copperText) }
        }
    }

    // MARK: Alvás

    /// The night as the dusk-lake photo card: the length in serif on the picture, the bars and the two white pills under it.
    private var sleepPane: some View {
        let s = state.sleep
        return RZPhotoCard(photo: .alvas, eyebrow: "Tegnap éjjel", title: s.lastNight ?? "Nincs éjszaka",
                           detail: s.times, height: 210) {
            VStack(alignment: .leading, spacing: 14) {
                if s.score != nil || s.status != nil {
                    HStack(spacing: 8) {
                        // the status is a glyph in its colour; only a state that needs words (shorter, still learning) keeps them
                        if let st = s.status {
                            Image(systemName: st.icon).font(.subheadline.weight(.semibold)).foregroundStyle(rzStatusColor(st))
                                .accessibilityLabel(st.text)
                            if st.icon != "checkmark.circle.fill" {
                                Text(st.text).font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2).lineLimit(2)
                            }
                        }
                        if let sc = s.score { RZTag("\(sc) pont") }
                    }
                }
                if !s.nights.compactMap({ $0 }).isEmpty {
                    TestNightBars(nights: s.nights, band: s.band, hue: VK.alvas, light: VK.alvas2)
                        .frame(height: 96)
                        .rzWell()
                }
                HStack(spacing: 10) { sleepButtons }
            }
        }
    }

    @ViewBuilder private var sleepButtons: some View {
        RZIconAction("arrow.right", label: "Részletek", style: .glass, action: onSleep)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
        RZIconAction("plus", label: "Rögzítés", style: .white, action: onSleepLog)
    }

    // MARK: Súly

    private var weightTile: some View {
        let w = state.weight
        let progress = goalProgress(w)
        return VStack(alignment: .leading, spacing: 12) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Súly").rzLabel(RZ.copperText, tracking: 1.6)
                    // the trend is the hero; the scale's latest weigh-in sits under it
                    if let kg = w.kg { big(kg, "kg") } else { big("–") }
                    if let g = w.goal, progress == nil {
                        Text(g).font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    if let progress {
                        HStack(spacing: 8) {
                            RZMeter(value: progress.fraction, hue: RZ.good, height: 8)
                            HStack(spacing: 3) {
                                Image(systemName: progress.reached ? "checkmark.circle.fill" : "flag.checkered")
                                    .font(.caption.weight(.bold)).accessibilityHidden(true)
                                Text(progress.goalText).font(.footnote.weight(.semibold)).monospacedDigit()
                            }
                            .foregroundStyle(progress.reached ? RZ.good : RZ.copperText).fixedSize()
                        }
                    }
                    if let p = w.pace {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Image(systemName: w.paceUp.map { $0 ? "arrow.up.right" : "arrow.down.right" } ?? "arrow.right")
                                .font(.footnote.weight(.heavy)).accessibilityHidden(true)
                            Text(p.replacingOccurrences(of: " / ", with: "/")).fixedSize(horizontal: false, vertical: true)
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
                    if let t = w.toGoal, progress == nil {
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
            .accessibilityHint(["Megnyitja a Súly részleteit", w.pace.map { "Trend: \($0)" }, w.goal, w.toGoal].compactMap { $0 }.joined(separator: ". "))
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                RZIconAction("arrow.right", label: "Részletek", style: .glass, action: onWeight)
                RZIconAction("plus", label: "Mérés", style: .white, action: onWeightLog)
            }
        }
        .rzPane(padding: 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// How far the trend has come from the series' first day toward the target (read off the model's own strings;
    /// nil when there is no target kilogram, so the goal text stays).
    private func goalProgress(_ w: TestState.Weight) -> (fraction: Double, goalText: String, reached: Bool)? {
        func num(_ t: String) -> Double? {
            let d = t.drop(while: { !$0.isNumber }).prefix(while: { $0.isNumber || $0 == "," || $0 == "." })
            return Double(d.replacingOccurrences(of: ",", with: "."))
        }
        guard let g = w.goal, g.hasPrefix("Cél:"), let target = num(g), let kgText = w.kg, let cur = num(kgText),
              let start = w.series.first else { return nil }
        let reached = w.toGoal == "Elérted a célt"
        let span = start - target
        let fraction = reached ? 1 : (abs(span) < 0.05 ? 0 : max(0, min(1, (start - cur) / span)))
        return (fraction, String(g.dropFirst(4).prefix(while: { $0 != "k" }).trimmingCharacters(in: .whitespaces)), reached)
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
                    Text("Testadatok").rzLabel(RZ.copperText, tracking: 1.6)
                    if hasData {
                        Text("Napi alap").font(.footnote).foregroundStyle(RZ.ink2)
                        big(m.base, "kcal")
                        if let goal { TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol) }
                        if let line = m.sourceLine { Text(line).font(.footnote).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true) }
                    } else if store?.loading ?? false {
                        RoundedRectangle(cornerRadius: 8).fill(RZ.well).frame(height: 40).accessibilityLabel("Betöltés")
                    } else {
                        Text("Add meg a testadataidat és a célodat, ebből számolom a napi keretedet.")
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
            Group {
                if m.wizard {
                    RZPillButton("Kitöltöm", symbol: "arrow.right", style: .secondary, action: onWizard)
                        .accessibilityLabel(m.primaryLabel)
                        .accessibilityHint("Elindítja a vezetett beállítást")
                } else {
                    RZIconAction("arrow.right", label: m.primaryLabel, style: .glass, action: onTestadatok)
                        .accessibilityHint("Megnyitja a testadatokat és a célokat")
                }
            }
        }
        .rzPane(padding: 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
