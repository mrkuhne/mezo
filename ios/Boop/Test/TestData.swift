import SwiftUI
import BoopCore
import BoopDesign

/// The readings both the Test tab and Ma's Egészségfigyelő are built from (`mezo-r36n9.288.7`): Health's vitals and
/// nights (VitalsStore), the scale's body samples and the weight trend (the Súly snapshot), last night from the brief.
struct BodyInputs {
    let vitals: [VitalKind: VitalReading]
    let sleep: SleepReading?
    let sparse: [SparseKind: SparseReading]
    let weight: WeightReading

    var summary: BodySummary? { bodySummary(vitals: vitals, sleep: sleep, sparse: sparse) }
}

@MainActor
func bodyInputs(vitals: VitalsStore?, suly: SulySnapshot?, brief: Brief?, today: String, past: Bool = false) -> BodyInputs {
    let suly = past ? suly.map { sulyAsOf($0, day: today) } : suly
    let serverNight = brief.flatMap { $0.date == today ? $0.day.sleep?.totalMin : nil }
    let haveNights = !(vitals?.nights.isEmpty ?? true) || serverNight != nil
    let sleep = haveNights ? sleepReading(nights: vitals?.nights ?? [], serverLastNight: serverNight, today: today) : nil
    func ms(_ s: [SulyBodySample]) -> [BodyMeasurement] { s.map { BodyMeasurement(date: testDay($0.date), value: $0.value) } }
    var sparse: [SparseKind: SparseReading] = [:]
    if let suly {
        sparse[.bodyFat] = sparseReading(.bodyFat, ms(suly.fatPct), today: today)
        sparse[.leanMass] = sparseReading(.leanMass, ms(suly.leanKg), today: today)
    }
    if let vitals { sparse[.vo2max] = sparseReading(.vo2max, vitals.vo2, today: today) }
    return BodyInputs(vitals: vitals?.readings(on: today) ?? [:], sleep: sleep, sparse: sparse, weight: weightReading(suly, today: today))
}

/// The Súly picture as it stood on a past `day` (the Test tab's calendar, `.288.15`): the trend and the weigh-ins up to
/// that day, the trend's value that day, the 4-week rate from the trend itself (nil without a point 28 days earlier).
/// The season stays (its target is not dated).
func sulyAsOf(_ s: SulySnapshot, day: String) -> SulySnapshot {
    guard let dayNo = vitalsDayNumber(day) else { return s }
    func upTo(_ d: String) -> Bool { (vitalsDayNumber(d) ?? .max) <= dayNo }
    let trend = s.trend.map { t -> SulyTrend in
        let series = t.ewmaSeries.filter { upTo($0.date) }.sorted { $0.date < $1.date }
        let last = series.last
        let monthBack = last.flatMap { l in
            series.last { (vitalsDayNumber($0.date) ?? .max) <= (vitalsDayNumber(l.date) ?? 0) - 28 }
        }
        let rate = (last != nil && monthBack != nil) ? (last!.trendKg - monthBack!.trendKg) / 4 : nil
        return SulyTrend(ewmaSeries: series, latestTrendKg: last?.trendKg, weeklyRateKgPerWeek: nil,
                         weeklyRatePctPerWeek: nil, last4wRateKgPerWeek: rate,
                         dataSufficiency: series.isEmpty ? "none" : t.dataSufficiency)
    }
    let cut = Calendar.current.date(byAdding: .day, value: 1, to: testNoon(day) ?? Date()).map { Calendar.current.startOfDay(for: $0) }
    func before(_ x: [SulyBodySample]) -> [SulyBodySample] { cut.map { c in x.filter { $0.date < c } } ?? x }
    return SulySnapshot(season: s.season, trend: trend, logs: s.logs.filter { upTo($0.date) },
                        fatPct: before(s.fatPct), leanKg: before(s.leanKg), heightCm: s.heightCm, fetchedAt: s.fetchedAt)
}

/// Noon of a „yyyy-MM-dd" day in the device's zone.
func testNoon(_ day: String) -> Date? {
    let p = day.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
}

/// The local day string of a moment.
func testDay(_ date: Date, _ calendar: Calendar = .current) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// „21,8" — Hungarian decimals.
func testNum(_ v: Double, _ digits: Int = 1) -> String {
    String(format: "%.\(digits)f", locale: Locale(identifier: "hu_HU"), v)
}

/// „78" / „78,5" — a weight without a needless „,0".
func testKg(_ v: Double) -> String {
    let r = (v * 10).rounded() / 10
    return r == r.rounded() ? "\(Int(r))" : testNum(r)
}

/// „+0,1" / „−0,2" — a signed deviation.
func testSigned(_ v: Double) -> String {
    let r = (v * 10).rounded() / 10
    return (r > 0 ? "+" : (r < 0 ? "−" : "±")) + testNum(abs(r))
}

/// „ma" · „tegnap" · „5 napja".
func testAge(_ days: Int) -> String { days <= 0 ? "ma" : (days == 1 ? "tegnap" : "\(days) napja") }

// MARK: - The page's state

enum TestLoad { case loading, unavailable, ready }

@MainActor
func testLoad(_ vitals: VitalsStore?) -> TestLoad {
    guard let vitals, vitals.loaded else { return .loading }
    return vitals.unavailable ? .unavailable : .ready
}

/// Ma's Egészségfigyelő summary: the same rule as the Test tab's top — without Health (or before it loaded) no
/// summary, so an older scale picture never reads as "everything is normal" next to the tab's connect offer.
func maHealthSummary(_ inputs: BodyInputs, load: TestLoad) -> BodySummary? {
    load == .ready ? inputs.summary : nil
}

/// The card's second line: how many of the counted values are in range.
func maHealthSub(_ s: BodySummary) -> String {
    s.off.isEmpty ? "\(s.checked) mért érték, mind a szokásos sávodban" : "\(s.normal) / \(s.checked) érték a szokásos sávodban"
}

@MainActor
func testState(_ inputs: BodyInputs, load: TestLoad, brief: Brief?, today: String,
               sulyProblem: Bool, sulyAge: String?) -> TestState {
    TestState(hero: testHero(inputs.summary, load: load, inputs: inputs),
              sleep: testSleep(inputs.sleep, brief: brief, today: today, load: load),
              weight: testWeight(inputs.weight, problem: sulyProblem, age: sulyAge),
              groups: testGroups(inputs, load: load))
}

private func testHero(_ s: BodySummary?, load: TestLoad, inputs: BodyInputs) -> TestState.Hero {
    // no Health permission comes first: the connect offer, even when an older scale picture still counts
    if let s, load != .unavailable {
        let t = bodySummaryText(s)
        return .init(headline: t.headline, sentence: t.sentence, dial: (s.normal, s.checked), off: s.off.map(\.name),
                     tone: s.off.isEmpty ? .regeneracio : .terheles, connect: false)
    }
    switch load {
    case .loading:
        return .init(headline: "Betöltöm…", sentence: "Az Egészség adataidat olvasom.", dial: nil, off: [], tone: .nodata, connect: false,
                     loading: true)
    case .unavailable:
        return .init(headline: "Nem látom az Egészség adataidat",
                     sentence: "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve.",
                     dial: nil, off: [], tone: .nodata, connect: true)
    case .ready:
        // the vital that is furthest along says how far the learning is
        let learning = inputs.vitals.values.filter { !$0.series.compactMap { $0 }.isEmpty }.compactMap(\.calibrating)
            .max { $0.have < $1.have }
        return learning != nil
            ? .init(headline: "Még tanulom a szokásodat",
                    sentence: learning.map { "\(min($0.have, $0.need)) / \($0.need) nap. " + TestState.Hero.waitSentence } ?? "",
                    dial: nil, off: [], tone: .nodata, connect: false,
                    wait: learning.map { .collecting(have: $0.have, need: $0.need, .day) })
            : .init(headline: "Ma még nincs friss mérés", sentence: "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e.",
                    dial: nil, off: [], tone: .nodata, connect: false)
    }
}

private func testSleep(_ r: SleepReading?, brief: Brief?, today: String, load: TestLoad) -> TestState.Sleep {
    let night = brief.flatMap { $0.date == today ? $0.day.sleep : nil }
    let times: String? = night.flatMap { n in
        guard let b = n.bedtime, let w = n.wakeup else { return nil }
        return "\(b) – \(w)"
    }
    let score = dailyScores(brief).first { $0.kind == .alvas }?.percent
    let status: TestStatus? = switch r?.status {
    case .inRange: .normal
    case .shorter: .worse("Rövidebb a szokásosnál")
    case .longer: TestStatus(text: "Hosszabb a szokásosnál", color: VK.ink2, icon: "arrow.up.circle.fill")
    case .calibrating: r.flatMap { $0.calibrating }.map { .learning($0.have, $0.need) }
    case .missing: .none
    case nil: load == .loading ? nil : .none
    }
    return .init(lastNight: r?.lastNight.map { "\($0 / 60) ó \($0 % 60) p" }, times: times, score: score, nights: r?.nights ?? [],
                 band: r?.normal, status: status)
}

private func testWeight(_ w: WeightReading, problem: Bool, age: String?) -> TestState.Weight {
    let pace: String? = w.kgPerWeek.map { r in
        let v = (r * 10).rounded() / 10
        return (v > 0 ? "+" : (v < 0 ? "−" : "±")) + testNum(abs(v)) + " kg / hét"
    }
    let color: Color = switch w.verdict { case .better: VK.better; case .worse: VK.worse; case .neutral: VK.ink2 }
    let goal: String? = w.hasSeason ? {
        let word = switch w.course { case .cut: "fogyás"; case .bulk: "izomépítés"; case .maintain: "súlytartás" }
        return w.targetKg.map { "Cél: \(testKg($0)) kg · \(word)" } ?? "Rutin: \(word)"
    }() : nil
    let note: String? = problem && w.trendKg == nil ? "A súlyodat most nem érem el." : age.map { "\($0) adat, nincs net" }
    let delta: String? = {
        guard let kg = w.latestKg, let t = w.trendKg else { return nil }
        let d = ((kg - t) * 10).rounded() / 10
        if d == 0 { return "pont a trenden" }
        return (d > 0 ? "+" : "−") + testNum(abs(d)) + " kg a trendhez"
    }()
    let when: String? = w.latestKg == nil ? nil : w.lastWeighInDaysAgo.map { $0 <= 0 ? "Ma mérve" : ($0 == 1 ? "Tegnap mérve" : "\($0) napja mérve") }
    let toGoal: String? = {
        guard w.hasSeason, let target = w.targetKg, let k = w.trendKg else { return nil }
        // Signed by the course: past the goal (under it on a cut, over it on a bulk) counts as reached.
        let left = switch w.course { case .cut: k - target; case .bulk: target - k; case .maintain: abs(k - target) }
        let r = (left * 10).rounded() / 10
        return r < 0.1 ? "Elérted a célt" : "Még \(testNum(r)) kg a célig"
    }()
    let up: Bool? = w.kgPerWeek.flatMap { abs($0) < 0.05 ? nil : $0 > 0 }
    return .init(kg: w.trendKg.map { testNum($0) }, pace: pace, paceColor: color, goal: goal, series: w.series,
                 lastWeighIn: w.lastWeighInDaysAgo.map(testAge), paceUp: up, latestKg: w.latestKg.map { testNum($0) },
                 latestWhen: when, latestDelta: delta, toGoal: toGoal, note: note)
}

/// The body composition's measurements of those its usual range needs, while a measured value is still learned.
func compositionWait(_ i: BodyInputs) -> WaitProgress? {
    [SparseKind.bodyFat, .leanMass].compactMap { i.sparse[$0] }
        .filter { $0.latest != nil && $0.status == .calibrating }.compactMap(\.calibrating)
        .max { $0.have < $1.have }
        .map { .collecting(have: $0.have, need: $0.need, .measurement) }
}

private func testGroups(_ i: BodyInputs, load: TestLoad) -> [TestState.Group] {
    [
        .init(id: "comp", title: "Testösszetétel", empty: "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg.",
              metrics: [sparseMetric(.bodyFat, i.sparse[.bodyFat], icon: "drop.fill", title: "Testzsír", unit: "%", hue: VK.regen),
                        sparseMetric(.leanMass, i.sparse[.leanMass], icon: "figure.strengthtraining.traditional",
                                     title: "Izomtömeg", unit: "kg", hue: VK.regen)],
              wait: compositionWait(i), waitSentence: "Öt mérés után mutatom, merre tart a tested összetétele."),
        .init(id: "heart", title: "Szív és légzés", empty: "Az órád éjszakai mérései itt jelennek meg.",
              metrics: [vitalMetric(.restingHr, i.vitals[.restingHr], icon: "heart.fill", hue: VK.terheles, load: load),
                        vitalMetric(.hrv, i.vitals[.hrv], icon: "waveform.path.ecg", hue: VK.regen, load: load),
                        vitalMetric(.respRate, i.vitals[.respRate], icon: "lungs.fill", hue: VK.alvas2, load: load),
                        vitalMetric(.spo2, i.vitals[.spo2], icon: "drop.degreesign.fill", hue: VK.alvas2, load: load)]),
        .init(id: "other", title: "Erőnlét és hőmérséklet", empty: "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri.",
              metrics: [vitalMetric(.wristTemp, i.vitals[.wristTemp], icon: "thermometer.medium", hue: VK.terheles2, load: load),
                        sparseMetric(.vo2max, i.sparse[.vo2max], icon: "figure.run", title: "VO₂max", unit: "ml/kg/perc", hue: VK.regen)]),
    ]
}

private func verdict(_ s: VitalStatus, above: Bool) -> TestStatus {
    switch s {
    case .inRange: return .normal
    case .better: return .better
    case .worse: return .worse(above ? "Magasabb a szokásosnál" : "Alacsonyabb a szokásosnál")
    case .calibrating, .missing: return .none
    }
}

private func vitalMetric(_ k: VitalKind, _ r: VitalReading?, icon: String, hue: Color, load: TestLoad) -> TestState.Metric {
    let name = r?.name ?? BodyItem.vital(k).name
    let temp = k == .wristTemp
    // wrist temperature is shown against your typical value (± °C); while learning, as measured
    let shift = temp ? (r?.baseline ?? 0) : 0
    let value: String? = r?.today.map { v in temp && r?.baseline != nil ? testSigned(v - shift) : formatVital(k, v) }
    let above = (r?.today ?? 0) > (r?.normal?.upperBound ?? .infinity)
    let status: TestStatus? = switch r?.status {
    case .calibrating: r?.calibrating.map { .learning($0.have, $0.need) }
    case .missing: TestStatus(text: "Ma nincs mérés", color: VK.ink3, icon: "minus.circle")
    case let s?: verdict(s, above: above)
    case nil: load == .loading ? nil : .none
    }
    let series = (r?.series ?? []).map { $0.map { $0 - shift } }
    let band = r?.normal.map { ($0.lowerBound - shift)...($0.upperBound - shift) }
    let unit = switch k { case .restingHr, .respRate: "/perc"; case .hrv: "ms"; case .spo2: "%"; case .wristTemp: "°C"; default: "" }
    let label = "\(name)" + (value.map { ", \($0) \(unit)" } ?? ", nincs mai adat") + (status.map { ", \($0.text)" } ?? "")
    return .init(id: k.rawValue, icon: icon, name: name, title: "\(name) · 30 nap", value: value, unit: unit, status: status,
                 series: series, band: band, hue: hue, accessibility: label, measured: !(r?.series.compactMap { $0 }.isEmpty ?? true))
}

private func formatVital(_ k: VitalKind, _ v: Double) -> String {
    switch k {
    case .respRate, .wristTemp: testNum(v)
    default: "\(Int(v.rounded()))"
    }
}

private func sparseMetric(_ k: SparseKind, _ r: SparseReading?, icon: String, title: String, unit: String, hue: Color) -> TestState.Metric {
    let value = r?.latest.map { k == .vo2max ? "\(Int($0.rounded()))" : testNum($0) }
    let above = (r?.latest ?? 0) > (r?.normal?.upperBound ?? .infinity)
    let status: TestStatus = {
        guard let r, r.latest != nil else { return .none }
        if !r.fresh, let age = r.ageDays { return .stale("\(age) napja mérve") }
        switch r.status {
        case .calibrating: return r.calibrating.map { .learning($0.have, $0.need, unit: "mérés") } ?? .none
        case let s: return verdict(s, above: above)
        }
    }()
    let label = title + (value.map { ", \($0) \(unit)" } ?? ", nincs mérés") + ", \(status.text)"
    return .init(id: k.rawValue, icon: icon, title: "\(title) · 90 nap", value: value, unit: unit, status: status,
                 series: (r?.series ?? []).map { Optional($0) }, band: r?.normal, hue: hue,
                 accessibility: label, measured: !(r?.series.isEmpty ?? true))
}
