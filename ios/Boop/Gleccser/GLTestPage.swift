import SwiftUI
import BoopCore
import BoopDesign

/// **Test** in the Gleccser look (mezo-r36n9.430): the body data and its long-term trends. A drop-in for
/// `TestPage`: the same `TestState` and the same closures from `TestTab`, so every read, sheet and room stays there.
/// Glance: the Egészségfigyelő sentence with the porcelain body by profile and the „N of M normal" lens.
/// Explore: last night, the weight trend, the body data and goals, every watch and scale value against your own usual
/// range. Deep: Alvás, Súly and Testadatok pages.
struct GLTestPage: View {
    let state: TestState
    let week: [NaploWeekDay]
    var onCalendar: () -> Void = {}
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
    var backToToday: (() -> Void)? = nil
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

    /// The porcelain body follows the profile; no profile yet = the male figure (the drawn fallback is neutral).
    private var body3D: GLObjectKind { testadatok?.profile?.sex == "F" ? .torsoF : .torsoM }

    var body: some View {
        GLScaffold(page: "Test", tint: .test, onCalendar: onCalendar, onSettings: { openAccount() }, backToToday: backToToday) {
            GLCore(days: week.map { d in
                GLCoreDay(id: d.id, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                          isLocked: d.isFuture, dot: d.hasEntry,
                          accessibility: d.accessibility(yes: "Volt mérlegelés.", no: "Nem volt mérlegelés."))
            }, tint: .test, onPick: onPickDay, onWeek: onWeek)
            watch.id("summary")
            pair.glReveal(0).id("sleep")
            bodyData.glReveal(1)
            if showNudge {
                TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            ForEach(Array(state.groups.enumerated()), id: \.element.id) { i, g in
                GLTestGroup(group: g).glReveal(2 + i).id(g.id)
            }
        }
    }

    // MARK: - Glance: Egészségfigyelő

    @ViewBuilder private var watch: some View {
        let h = state.hero
        VStack(alignment: .leading, spacing: GL.s4) {
            if h.loading {
                GLGlance("Olvasom az órád méréseit", object: body3D, tint: .test)
                VStack(alignment: .leading, spacing: 10) { GLBone(width: 230); GLBone(width: 170) }
                    .glGlint().accessibilityHidden(true)
            } else {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: GL.s4))
                                                          : AnyLayout(HStackLayout(alignment: .center, spacing: GL.s4))
                layout {
                    if let d = h.dial {
                        GLLens(value: Double(d.normal) / Double(max(d.checked, 1)), text: "\(d.normal)/\(d.checked)",
                               tint: .test, size: 104, aim: .reach)
                    }
                    if !h.off.isEmpty {
                        VStack(alignment: .leading, spacing: 8) { offChips(h.off) }
                    }
                    if !typeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                        GLObject(body3D, tint: .test, size: 110).accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                                    + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? "")
                                    + (h.off.isEmpty ? "" : " Eltér: " + h.off.joined(separator: ", ")))
                if h.connect { GLButton("Kapcsold össze", symbol: "heart.text.square", action: onConnect)
                        .accessibilityHint("Megnyitja az Egészség app összekapcsolását") }
            }
        }
    }

    @ViewBuilder private func offChips(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { GLStatus($0, kind: .bad) }
    }

    // MARK: - Last night and the weight trend side by side (stacked at the accessibility sizes)

    @ViewBuilder private var pair: some View {
        if typeSize.isAccessibilitySize { VStack(spacing: GL.s3) { sleep; weight } }
        else { HStack(alignment: .top, spacing: GL.s3) { sleep; weight }.fixedSize(horizontal: false, vertical: true) }
    }

    private var sleep: some View {
        let s = state.sleep
        return VStack(alignment: .leading, spacing: GL.s3) {
            Button(action: onSleep) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        GLBead("moon.fill", tint: GLTint.test.strong, size: 32)
                        Spacer(minLength: 4)
                        if let sc = s.score { GLLens(value: Double(min(sc, 100)) / 100, text: "\(sc)", tint: .test, size: 44, aim: .reach) }
                    }
                    HStack(spacing: 6) {
                        Text(s.lastNight ?? "–").font(GLType.numberM).foregroundStyle(GL.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        if let st = s.status { statusIcon(st) }
                    }
                    Spacer(minLength: 0)
                    if !s.nights.compactMap({ $0 }).isEmpty {
                        TestNightBars(nights: s.nights, band: s.band, hue: GLTint.test.strong, light: GLTint.test.soft)
                            .frame(height: 64).accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(.rect)
            }
            .buttonStyle(GLPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Alvás, tegnap éjjel: \(s.lastNight ?? "nincs éjszaka")\(s.times.map { ", \($0)" } ?? "")\(s.status.map { ", \($0.text)" } ?? "")\(s.score.map { ", \($0) pont" } ?? "")")
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            .accessibilityAddTraits(.isButton)
            minis(secondary: "Alvás rögzítése", onSecondary: onSleepLog)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glFrost()
    }

    private var weight: some View {
        let w = state.weight
        return VStack(alignment: .leading, spacing: GL.s3) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: 8) {
                    GLBead("scalemass.fill", tint: GLTint.edzes.strong, size: 32)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(w.kg ?? "–").font(GLType.numberM).monospacedDigit().foregroundStyle(GL.ink)
                        if w.kg != nil { Text("kg").font(GLType.caption).foregroundStyle(GL.ink2) }
                    }
                    if let p = w.pace {
                        HStack(spacing: 4) {
                            if let up = w.paceUp {
                                Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.heavy))
                                    .accessibilityHidden(true)
                            }
                            Text(p)
                        }
                        .font(GLType.caption).foregroundStyle(w.paceColor)
                    }
                    if let t = w.toGoal {
                        Label(t, systemImage: "flag.checkered").font(GLType.caption).foregroundStyle(GL.ink)
                    }
                    if let n = w.note { Text(n).font(GLType.caption).foregroundStyle(GL.amberText) }
                    Spacer(minLength: 0)
                    if w.series.count > 1 {
                        GLSparkline(w.series.map { Optional($0) }, tint: .edzes).frame(height: 48).accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(.rect)
            }
            .buttonStyle(GLPressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(["Súly: \(w.kg.map { "\($0) kilogramm" } ?? "nincs mérés")", w.pace.map { "trend \($0)" }, w.goal,
                                 w.latestWhen.flatMap { when in w.latestKg.map { "\(when): \($0) kilogramm" } }, w.latestDelta, w.toGoal, w.note]
                                .compactMap { $0 }.joined(separator: ". "))
            .accessibilityHint("Megnyitja a Súly részleteit")
            .accessibilityAddTraits(.isButton)
            minis(secondary: "Súly mérése", onSecondary: onWeightLog)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glFrost()
    }

    /// The status as its coloured icon only; its words are in the card's VoiceOver label.
    private func statusIcon(_ st: TestStatus) -> some View {
        Image(systemName: st.icon).font(.footnote.weight(.bold)).foregroundStyle(st.color).accessibilityHidden(true)
    }

    /// The pane opens its details on a tap; the log is the round „+".
    private func minis(secondary: String, onSecondary: @escaping () -> Void) -> some View {
        HStack {
            Spacer(minLength: 0)
            GLIconButton("plus", label: secondary, size: 40, action: onSecondary)
        }
    }

    // MARK: - Body data and goals

    private var bodyData: some View {
        let store = testadatok
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        return VStack(alignment: .leading, spacing: GL.s3) {
            GLPane {
                VStack(alignment: .leading, spacing: GL.s4) {
                    Button(action: onTestadatok) {
                        VStack(alignment: .leading, spacing: 8) {
                            if hasData {
                                HStack(alignment: .bottom, spacing: GL.s4) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Napi alap").glLabel(GL.ink2)
                                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                                            Text(m.base).font(GLType.numberL).monospacedDigit().foregroundStyle(GL.ink)
                                            Text("kcal").font(GLType.caption).foregroundStyle(GL.ink2)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    if series.count > 1 {
                                        GLSparkline(series.map { Optional($0) }, tint: .ma).frame(width: 120, height: 44)
                                            .accessibilityHidden(true)
                                    }
                                }
                                if let goal { TDPill(text: goal.pill, color: GL.azure, icon: goal.trajectory.symbol) }
                                if let line = m.sourceLine { Text(line).font(GLType.caption).foregroundStyle(GL.ink3) }
                            } else if store?.loading ?? false {
                                GLBone(height: 54).glGlint().accessibilityLabel("Betöltés")
                            } else {
                                Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                                    .font(GLType.body).foregroundStyle(GL.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(GLPressStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Testadatok és célok")
                    .accessibilityValue(m.footnote ?? "")
                    .accessibilityHint("Megnyitja a testadatokat és a célokat")
                    if m.wizard {
                        GLButton(m.primaryLabel, symbol: "plus", wide: true, action: onWizard)
                            .accessibilityHint("Elindítja a vezetett beállítást")
                    }
                }
            }
        }
    }
}

/// One metric group as a pane of trend rows: each value with its status and its own sparkline against your usual
/// band. Rows, not a carousel: all values of a group are seen at once and compared down one column.
struct GLTestGroup: View {
    let group: TestState.Group
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: GL.s3) {
            GLSection(group.title)
            GLPane {
                if group.metrics.contains(where: \.measured) {
                    VStack(spacing: 0) {
                        ForEach(Array(group.metrics.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { GLDivider(inset: 0) }
                            row(m).padding(.vertical, 12)
                        }
                    }
                } else {
                    Text(group.empty).font(GLType.callout).foregroundStyle(GL.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func row(_ m: TestState.Metric) -> some View {
        GLTrendRow(title: m.title, value: m.value, unit: m.unit, status: m.status.map { ($0.text, $0.color, $0.icon) },
                   series: m.series, band: m.band, accessibility: m.accessibility)
    }
}

/// One measured value as a row: name, number with unit, status, and its days as a line against the usual band.
/// Shared by the Test groups and the score pages' trends.
struct GLTrendRow: View {
    let title: String
    let value: String?
    let unit: String
    let status: (text: String, color: Color, icon: String)?
    let series: [Double?]
    let band: ClosedRange<Double>?
    let accessibility: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(GLType.caption).foregroundStyle(GL.ink2).lineLimit(2)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value ?? "–").font(GLType.numberM).monospacedDigit().foregroundStyle(GL.ink)
                    if value != nil, !unit.isEmpty { Text(unit).font(GLType.caption).foregroundStyle(GL.ink3) }
                    if let status {
                        Image(systemName: status.icon).font(.footnote.weight(.bold)).foregroundStyle(status.color)
                            .padding(.leading, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize, series.compactMap({ $0 }).count > 1 {
                GLTrendLine(values: series, band: band).frame(width: 128, height: 52)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }
}

/// A metric's days as a quiet line inside its usual band (gaps stay gaps, never zero); the last value as a bead.
struct GLTrendLine: View {
    let values: [Double?]
    let band: ClosedRange<Double>?

    var body: some View {
        Canvas { ctx, size in
            let known = values.compactMap { $0 }
            guard known.count > 1 else { return }
            var lo = known.min()!, hi = known.max()!
            if let band { lo = min(lo, band.lowerBound); hi = max(hi, band.upperBound) }
            let pad = max((hi - lo) * 0.12, 0.0001)
            lo -= pad; hi += pad
            func y(_ v: Double) -> CGFloat { size.height * (1 - CGFloat((v - lo) / (hi - lo))) }
            let step = size.width / CGFloat(max(values.count - 1, 1))
            if let band {
                let r = CGRect(x: 0, y: y(band.upperBound), width: size.width, height: y(band.lowerBound) - y(band.upperBound))
                ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(GL.azure.opacity(0.12)))
            }
            var path = Path(); var open = false; var last: CGPoint?
            for (i, v) in values.enumerated() {
                guard let v else { open = false; continue }
                let p = CGPoint(x: CGFloat(i) * step, y: y(v))
                if open { path.addLine(to: p) } else { path.move(to: p); open = true }
                last = p
            }
            ctx.stroke(path, with: .color(GL.azure), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            if let last {
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(GL.azure))
            }
        }
        .accessibilityHidden(true)
    }
}
