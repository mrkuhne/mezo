import SwiftUI
import BoopCore
import BoopDesign

/// **The weight trend in Porcelán** (experiment mezo-r36n9.438): the representative detail of the Test page and the
/// Porcelán face of the Súly entry. Same store as the Súly room (`SulyStore`) and the same log action
/// (`openPick(.quick(.weight))` → the shell's `WeightSheet`); no new logic. Header: a back button instead of the wordmark.
struct PTestWeightPage: View {
    let onBack: () -> Void

    @Environment(SulyStore.self) private var store: SulyStore?
    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.openPick) private var openPick
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// 30 or 90 days of trend.
    @State private var days = 30

    private var today: String { vitals?.today.isEmpty == false ? vitals!.today : testDay(Date()) }
    private var snapshot: SulySnapshot? { store?.snapshot }
    private var reading: WeightReading { weightReading(snapshot, today: today) }

    /// The trend's points for the chosen window, oldest first.
    private var trend: [SulyTrendPoint] {
        let todayNo = vitalsDayNumber(today) ?? 0
        return (snapshot?.trend?.ewmaSeries ?? []).filter { (vitalsDayNumber($0.date) ?? .min) > todayNo - days }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        PCPage(tab: .test, lean: nil) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
            }
            .frame(height: 48)
        } content: {
            if snapshot == nil {
                empty
            } else {
                hero
                chart
                readings
                bodyGroup
                logs
            }
            PCPrimaryButton("Súly rögzítése", symbol: "plus") { openPick(.quick(.weight)) }
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: days)
        .animation(reduceMotion ? PCMotion.fade : PCMotion.component, value: snapshot != nil)
        .refreshable { await store?.load(force: true) }
        .task { await store?.load(force: true) }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - States

    @ViewBuilder private var empty: some View {
        if let p = store?.problem {
            PCAtlasNote(title: "A súlyodat most nem érem el",
                        text: p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        } else {
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 10) {
                    PCBone(width: 160, height: 28); PCBone(height: 120, radius: 14)
                }
            }
            .accessibilityLabel("Betöltés")
        }
    }

    // MARK: - Hero

    /// The scale, the trend as the one number with its weekly rate as arrow + figure; the goal as a flag, a bar and the
    /// kilos left. „Súlytrend", the goal sentence and the offline sentence go to VoiceOver.
    private var hero: some View {
        let r = reading
        let hue = PCHue.recovery
        let spoken = ["Súlytrend", r.trendKg.map { "\(testNum($0)) kilogramm" },
                      r.kgPerWeek.map { "\(testSigned($0)) kilogramm hetente" }, goalLine(r),
                      store?.ageText.map { "\($0) adat, nincs net" }].compactMap { $0 }.joined(separator: ". ")
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCCheckinFigure("merleg", height: 210) {
                PCObject("pc-obj-test", fallback: "scalemass.fill", hue: hue, size: 132)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(r.trendKg.map { testNum($0) } ?? "–").font(PCFont.number(56, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    if r.trendKg != nil { Text("kg").font(.system(.title2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                    Spacer(minLength: 0)
                    if let rate = r.kgPerWeek {
                        HStack(spacing: 4) {
                            Image(systemName: rate > 0.04 ? "arrow.up.right" : (rate < -0.04 ? "arrow.down.right" : "arrow.right"))
                                .font(.headline.weight(.bold))
                            Text(testSigned(rate)).font(PCFont.number(20, .semibold, relativeTo: .title3))
                        }
                        .foregroundStyle(verdictColor(r.verdict))
                    }
                    if store?.ageText != nil {
                        Image(systemName: "wifi.slash").font(.subheadline).foregroundStyle(PC.ink3)
                    }
                }
                goalMarker(r)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        }
    }

    private func verdictColor(_ v: WeightVerdict) -> Color {
        switch v { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink2 }
    }

    /// The goal drawn: flag + target, a progress bar from where the 30-day trend began, the kilos left.
    @ViewBuilder private func goalMarker(_ r: WeightReading) -> some View {
        if r.hasSeason, let t = r.targetKg {
            let left: Double? = r.trendKg.map { k in
                switch r.course { case .cut: k - t; case .bulk: t - k; case .maintain: abs(k - t) }
            }
            let rr = left.map { ($0 * 10).rounded() / 10 }
            let frac: Double? = {
                guard r.course != .maintain, let k = r.trendKg, let s0 = r.series.first, abs(s0 - t) > 0.05 else { return nil }
                return min(max((s0 - k) / (s0 - t), 0), 1)
            }()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "flag.checkered").font(.subheadline.weight(.semibold))
                    Text("\(testKg(t)) kg").font(PCFont.number(18, .semibold, relativeTo: .body))
                    Spacer(minLength: 0)
                    if let rr { Text(rr < 0.1 ? "elérted" : "−\(testNum(rr)) kg").font(PCFont.bodyStrong) }
                }
                .foregroundStyle(PC.coolDeep)
                if let frac { PCBar(fraction: frac, hue: .recovery, height: 8) }
            }
        } else if r.hasSeason {
            Image(systemName: "equal.circle").font(.subheadline.weight(.semibold)).foregroundStyle(PC.coolDeep)
        }
    }

    private func goalLine(_ r: WeightReading) -> String? {
        guard r.hasSeason else { return nil }
        let word = switch r.course { case .cut: "fogyás"; case .bulk: "izomépítés"; case .maintain: "súlytartás" }
        guard let t = r.targetKg else { return "Rutin: \(word)" }
        var s = "Cél: \(testKg(t)) kg · \(word)"
        if let k = r.trendKg {
            let left = switch r.course { case .cut: k - t; case .bulk: t - k; case .maintain: abs(k - t) }
            let rr = (left * 10).rounded() / 10
            s += rr < 0.1 ? " · elérted a célt" : " · még \(testNum(rr)) kg"
        }
        return s
    }

    // MARK: - Trend chart (30 / 90 days)

    private var chart: some View {
        let pts = trend
        return VStack(alignment: .leading, spacing: PC.gap) {
            HStack(spacing: 8) {
                PCChip("30 nap", selected: days == 30) { days = 30 }
                PCChip("90 nap", selected: days == 90) { days = 90 }
                Spacer(minLength: 0)
            }
            PCWell(padding: 16, radius: PC.tileRadius) {
                if pts.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(testNum(pts.map(\.trendKg).max() ?? 0)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                            Spacer()
                            Text(testNum(pts.map(\.trendKg).min() ?? 0)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                        PCSpark(values: pts.map { Optional($0.trendKg) }, hue: .recovery, target: goalTarget(pts))
                            .frame(height: 170)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Súlytrend az elmúlt \(days) napban, \(sulyDateText(String(pts.first?.date.prefix(10) ?? "")) ?? "")–\(sulyDateText(String(pts.last?.date.prefix(10) ?? "")) ?? ""): \(testNum(pts.first?.trendKg ?? 0)) kilóról \(testNum(pts.last?.trendKg ?? 0)) kilóra, legalacsonyabb \(testNum(pts.map(\.trendKg).min() ?? 0)), legmagasabb \(testNum(pts.map(\.trendKg).max() ?? 0))")
                } else {
                    Text("Ehhez az időszakhoz még kevés a mérés.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The goal as a dashed line, only when it sits near the trend (a far-off goal would flatten the line).
    private func goalTarget(_ pts: [SulyTrendPoint]) -> Double? {
        guard reading.hasSeason, let t = reading.targetKg else { return nil }
        let v = pts.map(\.trendKg)
        guard let lo = v.min(), let hi = v.max() else { return nil }
        return (t >= lo - 3 && t <= hi + 3) ? t : nil
    }

    // MARK: - Latest weigh-in and distance to the trend

    /// Icon + number pairs: the scale and the last weigh-in, an arrow and the gap to the trend, BMI. The words
    /// („Ma mérve", „a trendhez képest") are spoken.
    private var readings: some View {
        let r = reading
        let when: String? = r.lastWeighInDaysAgo.map { $0 <= 0 ? "Ma mérve" : ($0 == 1 ? "Tegnap mérve" : "\($0) napja mérve") }
        let gap: Double? = {
            guard let kg = r.latestKg, let t = r.trendKg else { return nil }
            return ((kg - t) * 10).rounded() / 10
        }()
        let spoken = ["Utolsó mérés", when, r.latestKg.map { "\(testNum($0)) kilogramm" },
                      gap.map { $0 == 0 ? "pont a trenden" : "\(testSigned($0)) kilogramm a trendhez" },
                      store?.bmi.map { "BMI \(sulyKg($0))" }].compactMap { $0 }.joined(separator: ", ")
        return PCWell(padding: 16, radius: PC.tileRadius, tint: .lavender) {
            HStack(alignment: .center, spacing: 16) {
                HStack(spacing: 8) {
                    PCObject("pc-obj-test", fallback: "scalemass.fill", hue: .recovery, size: 26, plinth: false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.latestKg.map { testNum($0) } ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title3))
                            .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                        if let d = r.lastWeighInDaysAgo {
                            Text(d <= 0 ? "ma" : (d == 1 ? "tegnap" : "\(d) napja")).font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                }
                if let gap {
                    HStack(spacing: 4) {
                        Image(systemName: gap > 0 ? "arrow.up.right" : (gap < 0 ? "arrow.down.right" : "arrow.right")).font(.subheadline.weight(.bold))
                        Text(testSigned(gap)).font(PCFont.number(20, .semibold, relativeTo: .title3))
                    }
                    .foregroundStyle(PC.ink2)
                }
                Spacer(minLength: 0)
                if let bmi = store?.bmi {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(sulyKg(bmi)).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        Text("BMI").pcLabel()
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: - Body fat / lean (only when the scale gave them)

    @ViewBuilder private var bodyGroup: some View {
        let now = Date()
        let fat = snapshot.flatMap { sulyLatest($0.fatPct, now: now) }
        let lean = snapshot.flatMap { sulyLatest($0.leanKg, now: now) }
        if fat != nil || lean != nil {
            PCWell(padding: 16, radius: PC.tileRadius, tint: .sky) {
                HStack(spacing: 20) {
                    HStack(spacing: 8) {
                        PCGlyphSeat("percent", hue: .recovery, size: 30)
                        Text(fat.map { sulyKg($0) } ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        if fat != nil { Text("%").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                    }
                    HStack(spacing: 8) {
                        PCGlyphSeat("figure.strengthtraining.traditional", hue: .recovery, size: 30)
                        Text(lean.map { sulyKg($0) } ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        if lean != nil { Text("kg").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                    }
                    Spacer(minLength: 0)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Testösszetétel a mérleged szerint, az Egészségen át: testzsír \(fat.map { sulyKg($0) + " százalék" } ?? "nincs"), izomtömeg \(lean.map { sulyKg($0) + " kilogramm" } ?? "nincs")")
        }
    }

    // MARK: - Recent weigh-ins

    @ViewBuilder private var logs: some View {
        let recent = Array((snapshot?.logs ?? []).sorted { $0.date > $1.date }.prefix(5))
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Legutóbbi mérések")
                PCTray {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { i, log in
                        if i > 0 { PCRule() }
                        PCShelfRow(symbol: log.note == nil ? "scalemass.fill" : "pencil", hue: .recovery,
                                   title: "\(sulyLogTitle(log, calendar: .current)) · \(sulyShortDate(log.date))",
                                   line: log.note) {
                            Text("\(sulyKg(log.kg)) kg").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                        }
                    }
                }
            }
        }
    }
}
