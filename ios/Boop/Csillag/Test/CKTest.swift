import SwiftUI
import BoopCore
import BoopDesign

// **Test in the Csillagkép look** (`mezo-r36n9.436`). One question — „Mit mondanak a testem adatai, trendjei?" — in
// three depths: the Egészségfigyelő verdict (glance); sleep, weight and the daily base as three instruments, then
// every other body value against its own usual band (explore); the shipped rooms behind them and a value's own
// page (deep). A face only: the inputs are `TestPage`'s own.

struct CKTestFace: View {
    let state: TestState
    var onCalendar: () -> Void = {}
    var selected: String = ""
    var week: [NaploWeekDay] = []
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

    @State private var metric: String?
    @Environment(\.ckActive) private var active
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: Date { CKWeek.date(selected) ?? Date() }
    private var isToday: Bool { week.first(where: \.isSelected)?.isToday ?? true }

    var body: some View {
        CKPage(tab: .test, dateLine: CKWeek.dateLine(shown), active: active, onCalendar: onCalendar,
               onToday: isToday ? nil : { onPickDay(week.first(where: \.isToday)?.id ?? CKWeek.ymd(Date())) }) {
            CKHeader(page: "Test", days: days, hue: CK.mint, onPick: onPickDay, onWeek: onWeek)
        } content: {
            VStack(alignment: .leading, spacing: CK.section) {
                verdict
                VStack(alignment: .leading, spacing: CK.gap) {
                    sleep
                    weight
                    CKBodyBase(store: testadatok, onOpen: onTestadatok, onWizard: onWizard)
                }
                if showNudge {
                    CKNotice(title: "Pontosabb napi keret pár perc alatt",
                             text: "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél.",
                             action: "Beállítom", onAction: onNudgeStart)
                        .padding(16).ckPanel(.lit, glow: CK.mint)
                        .overlay(alignment: .topTrailing) {
                            Button("Később", action: onNudgeLater).font(.footnote.weight(.medium)).foregroundStyle(CK.ink2)
                                .frame(minWidth: CK.hit, minHeight: CK.hit).padding(.trailing, 8)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
                ForEach(state.groups) { g in group(g) }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 14)
            .animation(CK.motion(CK.component, reduce: reduce), value: showNudge)
        }
        #if DEBUG
        .task(id: state.groups.flatMap(\.metrics).filter(\.measured).count) {
            guard UserDefaults.standard.string(forKey: "ckDetail") == "metric", metric == nil else { return }
            try? await Task.sleep(for: .seconds(1))
            metric = state.groups.flatMap(\.metrics).first(where: \.measured)?.id
        }
        #endif
        .navigationDestination(item: $metric) { id in
            if let m = state.groups.flatMap(\.metrics).first(where: { $0.id == id }) {
                CKMetricPage(metric: m, onBack: { metric = nil }).vkPage()
            }
        }
    }

    /// The shared strip: a dot under a day with a weigh-in.
    private var days: [CKWeekDay] {
        week.map { d in
            CKWeekDay(date: d.id, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                      enabled: !d.isFuture, mark: .none, dot: d.hasEntry, ring: nil,
                      accessibility: d.accessibility(yes: "Volt mérlegelés.", no: "Nem volt mérlegelés."))
        }
    }

    // MARK: glance — the Egészségfigyelő verdict

    private var verdict: some View {
        let h = state.hero
        return VStack(alignment: .leading, spacing: 16) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                      : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
            layout {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Egészségfigyelő").ckLabel(CK.mint)
                    if h.loading {
                        VStack(alignment: .leading, spacing: 10) { CKBone(width: 210, height: 22); CKBone(height: 12); CKBone(width: 160, height: 12) }
                    } else {
                        Text(h.headline).font(.ckDisplay(28, .light, relativeTo: .title)).foregroundStyle(CK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(h.sentence).ckBody().fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let d = h.dial {
                    CKOrbit(value: Double(d.normal) / Double(max(d.checked, 1)), hue: d.normal == d.checked ? CK.mint : CK.amber, line: 6) {
                        VStack(spacing: -1) {
                            Text("\(d.normal)/\(d.checked)").font(.ckFixed(26)).foregroundStyle(CK.ink)
                            Text("normál").font(.caption2).foregroundStyle(CK.ink3)
                        }
                    }
                    .frame(width: 116, height: 116)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Egészségfigyelő. " + (h.loading ? h.sentence : h.headline + ". " + h.sentence)
                                + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
            if !h.off.isEmpty {
                NapErtekelesFlow(spacing: 8) { ForEach(h.off, id: \.self) { CKStatus($0, tone: .off) } }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Eltér: " + h.off.joined(separator: ", "))
            }
            if h.connect {
                Button("Kapcsold össze", action: onConnect).buttonStyle(CKPrimaryButtonStyle())
                    .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
            }
        }
    }

    // MARK: explore — sleep, weight

    private var sleep: some View {
        let s = state.sleep
        return VStack(alignment: .leading, spacing: 14) {
            Button(action: onSleep) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Alvás · tegnap éjjel").ckLabel(CK.sleep)
                        Spacer()
                        if let sc = s.score { Text("\(sc) pont").font(.ckFixed(13, .medium)).foregroundStyle(CK.ink2) }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(s.lastNight ?? "Nincs éjszaka").font(.ckDisplay(s.lastNight == nil ? 26 : 44, .light, relativeTo: .largeTitle))
                            .foregroundStyle(s.lastNight == nil ? CK.ink2 : CK.ink).lineLimit(1).minimumScaleFactor(0.6)
                        if let t = s.times { Text(t).font(.ckFixed(13)).foregroundStyle(CK.ink2) }
                    }
                    if let st = s.status { CKStatus(st.text, tone: st.ckTone) }
                    if !s.nights.compactMap({ $0 }).isEmpty {
                        CKBars(values: s.nights, lit: s.nights.indices.last, hue: CK.sleep, band: s.band).frame(height: 64)
                        Text("14 éjszaka · a sáv a szokásos hosszod").font(.caption2).foregroundStyle(CK.ink3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CKPressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja az éjszaka részleteit")
            CKActionPair(primary: "Részletek", onPrimary: onSleep, secondary: "Rögzítés", onSecondary: onSleepLog)
        }
        .padding(18)
        .ckPanel(.lit, glow: CK.sleep)
        .vkZoomSource(ShellPage.room(RoomEntry(.alvas)), radius: 22)
    }

    private var weight: some View {
        let w = state.weight
        return VStack(alignment: .leading, spacing: 14) {
            Button(action: onWeight) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Súly · trend").ckLabel(CK.amber)
                        Spacer()
                        if let g = w.goal { Text(g).font(.caption).foregroundStyle(CK.ink2).lineLimit(1).minimumScaleFactor(0.8) }
                    }
                    HStack(alignment: .center, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text(w.kg ?? "–").font(.ckDisplay(44, .light, relativeTo: .largeTitle)).foregroundStyle(w.kg == nil ? CK.ink3 : CK.ink)
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                if w.kg != nil { Text("kg").font(.title3).foregroundStyle(CK.ink2) }
                            }
                            if let p = w.pace {
                                HStack(spacing: 5) {
                                    if let up = w.paceUp {
                                        Image(systemName: up ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold)).accessibilityHidden(true)
                                    }
                                    Text(p).font(.ckFixed(13, .medium))
                                }
                                .foregroundStyle(w.paceColor == VK.better ? CK.mint : w.paceColor == VK.worse ? CK.rose : CK.ink2)
                            }
                        }
                        if w.series.count > 1 {
                            CKSpark(values: w.series.map { Optional($0) }, hue: CK.amber).frame(height: 62).frame(maxWidth: .infinity)
                                .accessibilityHidden(true)
                        }
                    }
                    if let when = w.latestWhen, let kg = w.latestKg {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(when): \(kg) kg").font(.subheadline.weight(.medium)).foregroundStyle(CK.ink)
                            if let d = w.latestDelta { Text(d).font(.footnote).foregroundStyle(CK.ink2) }
                        }
                    }
                    if let t = w.toGoal {
                        Label(t, systemImage: "flag.checkered").font(.subheadline.weight(.medium)).foregroundStyle(CK.ink)
                    }
                    if let n = w.note { Text(n).font(.footnote).foregroundStyle(CK.ink3) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CKPressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a Súly részleteit")
            CKActionPair(primary: "Részletek", onPrimary: onWeight, secondary: "Mérés", onSecondary: onWeightLog)
        }
        .padding(18)
        .ckPanel()
        .vkZoomSource(ShellPage.room(RoomEntry(.suly)), radius: 22)
    }

    // MARK: explore — every other value against its own usual band

    @ViewBuilder private func group(_ g: TestState.Group) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CKSectionHead(g.title, detail: g.metrics.contains(where: \.measured) ? "a saját szokásodhoz mérve" : nil)
            if g.metrics.contains(where: \.measured) {
                VStack(spacing: 0) {
                    ForEach(Array(g.metrics.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { Rectangle().fill(CK.hairline).frame(height: 1).padding(.leading, 16) }
                        Button { metric = m.id } label: { CKMetricRow(metric: m) }.buttonStyle(CKPressStyle())
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(m.accessibility)
                            .accessibilityHint("Megnyitja az érték saját oldalát")
                            .accessibilityAddTraits(.isButton)
                    }
                }
                .ckPanel()
            } else {
                Text(g.empty).ckBody().fixedSize(horizontal: false, vertical: true)
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).ckPanel()
            }
        }
    }
}

extension TestStatus {
    /// The status in the Csillagkép status tones (told from its glyph, which the builder sets per case).
    var ckTone: CKStatus.Tone { ckStatusTone(icon: icon) }
}

/// Two quiet buttons at the foot of an instrument.
private struct CKActionPair: View {
    let primary: String
    let onPrimary: () -> Void
    let secondary: String
    let onSecondary: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Button(primary, action: onPrimary).buttonStyle(CKSecondaryButtonStyle())
            Button(action: onSecondary) { Label(secondary, systemImage: "plus") }.buttonStyle(CKSecondaryButtonStyle())
        }
    }
}

/// „Testadatok és célok": the daily base, the goal, what is missing — the shipped scene's content and routes.
private struct CKBodyBase: View {
    let store: TestadatokStore?
    let onOpen: () -> Void
    let onWizard: () -> Void

    var body: some View {
        let goal = TDGoalSummary(season: store?.season)
        let series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }
        let missing = store?.profile.map { tdMissing(profile: $0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
        let hasData = store?.profile != nil || store?.energy != nil
        let m = testBodyScene(baseKcal: store?.energy?.baseKcal, targetKcal: store?.energy?.targetKcal,
                              learned: store?.energy?.baseSource == "learned", hasGoal: goal != nil, missing: missing.count,
                              needMin: store?.sleep?.targetMinutes ?? store?.season?.season.sleepNeedMin, ageText: store?.ageText)
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Testadatok és célok").ckLabel(CK.mint)
                        Spacer()
                        if let goal { CKChip(goal.pill, hue: CK.amber) }
                    }
                    if hasData {
                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Napi alap").font(.footnote).foregroundStyle(CK.ink2)
                                HStack(alignment: .firstTextBaseline, spacing: 5) {
                                    Text(m.base).font(.ckDisplay(44, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                                        .lineLimit(1).minimumScaleFactor(0.6)
                                    Text("kcal").font(.title3).foregroundStyle(CK.ink2)
                                }
                            }
                            if series.count > 1 {
                                CKSpark(values: series.map { Optional($0) }, hue: CK.mint).frame(height: 56).frame(maxWidth: .infinity)
                                    .accessibilityHidden(true)
                            }
                        }
                        if let line = m.sourceLine { Text(line).font(.subheadline).foregroundStyle(CK.ink2) }
                    } else if store?.loading ?? false {
                        CKBone(height: 44).accessibilityLabel("Betöltés")
                    } else {
                        Text("Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet.")
                            .font(.body).foregroundStyle(CK.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    if hasData, let f = m.footnote { Text(f).font(.footnote).foregroundStyle(CK.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(CKPressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a testadatokat és a célokat")
            Button(action: m.wizard ? onWizard : onOpen) { Label(m.primaryLabel, systemImage: "arrow.right") }
                .buttonStyle(CKSecondaryButtonStyle())
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
        }
        .padding(18)
        .ckPanel()
        .vkZoomSource(ShellPage.testadatok(.page), radius: 22)
    }
}

/// One body value in its group: the name and status, the trend against the usual band, the latest value.
private struct CKMetricRow: View {
    let metric: TestState.Metric
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(metric.title).font(.body).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.8)
                if let st = metric.status { CKStatus(st.text, tone: st.ckTone) }
            }
            Spacer(minLength: 6)
            if metric.series.contains(where: { $0 != nil }) {
                CKSpark(values: metric.series, band: metric.band, hue: metric.status?.ckTone == .off ? CK.rose : CK.mint, fill: false)
                    .frame(width: 70, height: 30)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(metric.value ?? "–").font(.ckFixed(20)).foregroundStyle(metric.value == nil ? CK.ink3 : CK.ink)
                if metric.value != nil, !metric.unit.isEmpty { Text(metric.unit).font(.caption).foregroundStyle(CK.ink3) }
            }
            .frame(minWidth: 62, alignment: .trailing)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(CK.ink3)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
    }
}

// MARK: - deep — one value's own page

/// A body value opened up: the latest value and its status, the whole window as one large chart against the usual
/// band, and what the window itself says (lowest, highest, average, days measured). Nothing here is new data — it is
/// the same series the row draws, given room.
struct CKMetricPage: View {
    let metric: TestState.Metric
    let onBack: () -> Void

    private var values: [Double] { metric.series.compactMap { $0 } }
    private var hue: Color { metric.status?.ckTone == .off ? CK.rose : CK.mint }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CK.section) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(metric.title).ckLabel(hue).accessibilityAddTraits(.isHeader)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(metric.value ?? "–").font(.ckDisplay(64, .light, relativeTo: .largeTitle)).foregroundStyle(CK.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        if metric.value != nil, !metric.unit.isEmpty { Text(metric.unit).font(.title2).foregroundStyle(CK.ink2) }
                    }
                    if let st = metric.status { CKStatus(st.text, tone: st.ckTone) }
                }
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 12) {
                    if values.count > 1 {
                        CKSpark(values: metric.series, band: metric.band, hue: hue).frame(height: 200)
                            .accessibilityLabel(metric.accessibility)
                        HStack {
                            Text("\(metric.series.count) napja").font(.ckFixed(11)).foregroundStyle(CK.ink3)
                            Spacer()
                            Text("ma").font(.ckFixed(11)).foregroundStyle(CK.ink3)
                        }
                        .accessibilityHidden(true)
                    } else {
                        Text("Ehhez még kevés a mérés. Néhány nap után itt látod, hogyan alakul.").ckBody()
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .ckPanel(.lit, glow: hue)

                if values.count > 1 {
                    VStack(alignment: .leading, spacing: 14) {
                        CKSectionHead("Ez az időszak")
                        HStack(alignment: .top, spacing: 0) {
                            fact("legalacsonyabb", values.min())
                            fact("átlag", values.reduce(0, +) / Double(values.count))
                            fact("legmagasabb", values.max())
                        }
                        .padding(.vertical, 16)
                        .ckPanel()
                        Text("\(values.count) napon volt mérés a \(metric.series.count)-ből."
                             + (metric.band.map { " A sáv a saját szokásos tartományod: \(format($0.lowerBound))–\(format($0.upperBound)) \(metric.unit)." } ?? " A szokásos tartományodat még tanulom."))
                            .ckBody().fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, CK.margin)
            .padding(.top, 72)
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .background { CKSky(hue: hue, seed: 7) }
        .overlay(alignment: .topLeading) {
            CKIconButton("chevron.left", label: "Vissza", action: onBack).padding(.leading, 14).padding(.top, 6)
        }
    }

    private func fact(_ label: String, _ value: Double?) -> some View {
        VStack(spacing: 4) {
            Text(value.map(format) ?? "–").font(.ckFixed(22)).foregroundStyle(CK.ink)
            Text(label).font(.caption).foregroundStyle(CK.ink3)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// The window's own numbers, in the precision the values carry (whole numbers stay whole).
    private func format(_ v: Double) -> String {
        let whole = values.allSatisfy { $0 == $0.rounded() }
        return whole ? String(Int(v.rounded())) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}
