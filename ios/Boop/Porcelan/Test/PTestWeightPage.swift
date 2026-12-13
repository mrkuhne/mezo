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

    private var hero: some View {
        let r = reading
        let hue = PCHue.recovery
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCObject("pc-obj-test", fallback: "scalemass.fill", hue: hue, size: 132).frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 6) {
                Text("Súlytrend").pcLabel()
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(r.trendKg.map { testNum($0) } ?? "–").font(PCFont.number(56, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    if r.trendKg != nil { Text("kg").font(.system(.title2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                }
                if let rate = r.kgPerWeek {
                    Text("Trend · \(testSigned(rate)) kg / hét").font(PCFont.bodyStrong).foregroundStyle(verdictColor(r.verdict))
                }
                if let g = goalLine(r) { Text(g).font(PCFont.body).foregroundStyle(PC.ink2) }
                if let a = store?.ageText { Text("\(a) adat, nincs net").font(PCFont.footnote).foregroundStyle(PC.ink3) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private func verdictColor(_ v: WeightVerdict) -> Color {
        switch v { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink2 }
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
            PCGroupHead("Trend")
            HStack(spacing: 8) {
                PCChip("30 nap", selected: days == 30) { days = 30 }
                PCChip("90 nap", selected: days == 90) { days = 90 }
                Spacer(minLength: 0)
            }
            PCWell(padding: 16, radius: PC.tileRadius) {
                if pts.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(testNum(pts.map(\.trendKg).max() ?? 0) + " kg").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            Spacer()
                        }
                        PCSpark(values: pts.map { Optional($0.trendKg) }, hue: .recovery, target: goalTarget(pts))
                            .frame(height: 170)
                        HStack {
                            Text(sulyDateText(String(pts.first?.date.prefix(10) ?? "")) ?? "").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            Spacer()
                            Text(testNum(pts.map(\.trendKg).min() ?? 0) + " kg").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            Spacer()
                            Text(sulyDateText(String(pts.last?.date.prefix(10) ?? "")) ?? "").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Súlytrend az elmúlt \(days) napban: \(testNum(pts.first?.trendKg ?? 0)) kilóról \(testNum(pts.last?.trendKg ?? 0)) kilóra")
                } else {
                    Text("Ehhez az időszakhoz még kevés a mérés, hogy trendet rajzoljak.")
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

    private var readings: some View {
        let r = reading
        let when: String? = r.lastWeighInDaysAgo.map { $0 <= 0 ? "Ma mérve" : ($0 == 1 ? "Tegnap mérve" : "\($0) napja mérve") }
        let delta: String? = {
            guard let kg = r.latestKg, let t = r.trendKg else { return nil }
            let d = ((kg - t) * 10).rounded() / 10
            return d == 0 ? "pont a trenden" : testSigned(d) + " kg a trendhez"
        }()
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("Utolsó mérés")
            PCWell(padding: 16, radius: PC.tileRadius) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: typeSize.isAccessibilitySize ? 1 : 2),
                          alignment: .leading, spacing: 16) {
                    PCStat(when ?? "Utolsó mérés", value: r.latestKg.map { testNum($0) } ?? "–", unit: r.latestKg == nil ? nil : "kg", hue: .recovery)
                    PCStat("A trendhez képest", value: delta ?? "–", size: 18)
                    if let bmi = store?.bmi { PCStat("BMI", value: sulyKg(bmi)) }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Body fat / lean (only when the scale gave them)

    @ViewBuilder private var bodyGroup: some View {
        let now = Date()
        let fat = snapshot.flatMap { sulyLatest($0.fatPct, now: now) }
        let lean = snapshot.flatMap { sulyLatest($0.leanKg, now: now) }
        if fat != nil || lean != nil {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Testösszetétel", line: "A mérleged szerint, az Egészségen át")
                PCWell(padding: 16, radius: PC.tileRadius) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: typeSize.isAccessibilitySize ? 1 : 2),
                              alignment: .leading, spacing: 16) {
                        PCStat("Testzsír", value: fat.map { sulyKg($0) } ?? "–", unit: fat == nil ? nil : "%")
                        PCStat("Izomtömeg", value: lean.map { sulyKg($0) } ?? "–", unit: lean == nil ? nil : "kg")
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Recent weigh-ins

    @ViewBuilder private var logs: some View {
        let recent = Array((snapshot?.logs ?? []).sorted { $0.date > $1.date }.prefix(8))
        if !recent.isEmpty {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("A legutóbbi mérések")
                PCTray {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { i, log in
                        if i > 0 { PCRule() }
                        PCShelfRow(symbol: log.note == nil ? "scalemass.fill" : "pencil", hue: .recovery,
                                   title: "\(sulyLogTitle(log, calendar: .current)) · \(sulyShortDate(log.date))",
                                   line: log.note ?? "mérés") {
                            Text("\(sulyKg(log.kg)) kg").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                        }
                    }
                }
            }
        }
    }
}
