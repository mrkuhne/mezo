import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's three tabs in Porcelán (row 24, `mezo-r36n9.421.16`): the same content as the old room's
// `SulyMa` · `SulyTest` · `SulyNaplo`, the same store and builders, the canon's surfaces. Values and direction are
// drawn; the words that left the screen are spoken.

// MARK: - Shared pieces

/// The tab's state when there is no snapshot: bones while loading, a one-line failure with a retry.
struct PSulyBlockState: View {
    let store: SulyStore?

    var body: some View {
        if let store, let problem = store.problem {
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store.load(force: true) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 10) {
                    PCBone(width: 160, height: 28); PCBone(height: 120, radius: 14)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Betöltés")
        }
    }
}

/// A quiet line where there is nothing to draw: never an invented number.
struct PSulyQuiet: View {
    let text: String
    var body: some View {
        PCWell(padding: 16, radius: PC.tileRadius) {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// „Nincs net — a 5 órás adatot látod." under a cached snapshot.
struct PSulyAgeLine: View {
    let store: SulyStore
    var body: some View {
        if let age = store.ageText {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                PCSymbol("wifi.slash").accessibilityHidden(true)
                Text("Nincs net — a \(age) elmentett adatot látod.").fixedSize(horizontal: false, vertical: true)
            }
            .font(PCFont.footnote).foregroundStyle(PC.worseText)
        }
    }
}

/// A weigh-in on a shelf: the weekday and date, the source or his note, the kilograms.
struct PSulyLogRow: View {
    let log: SulyLog
    let hue: PCHue
    let calendar: Calendar

    var body: some View {
        let title = "\(sulyLogTitle(log, calendar: calendar)) · \(sulyShortDate(log.date))"
        PCShelfRow(symbol: log.note == nil ? "scalemass.fill" : "pencil", hue: hue, title: title, line: log.note ?? "mérés") {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(sulyKg(log.kg)).font(PCFont.number(19, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                Text("kg").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(log.note ?? "mérés"): \(sulyKg(log.kg)) kilogramm")
    }
}

/// Ask Atlas about this tab's subject (the old room's „Kérdezd meg Boopot …" row).
struct PSulyAsk: View {
    let title: String
    let ask: () -> Void
    var body: some View {
        PCSecondaryButton(title, symbol: "bubble.left.and.text.bubble.right.fill", action: ask)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Ma

/// Ma: today's reading (the trend with its weekly rate and the plan's, the goal drawn, today's weigh-in), the curve
/// against the plan with what is done and left, this week's weigh-ins, ask Atlas.
struct PSulyMa: View {
    let store: SulyStore?
    let hue: PCHue
    let ask: () -> Void
    let openEvad: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        if let store, let s = store.snapshot {
            let week = sulyThisWeek(s.logs, today: sulyTodayString(calendar), calendar: calendar)
            today(s, week: week, store: store)
            curve(s)
            weekGroup(week)
        } else {
            PSulyBlockState(store: store)
        }
        PSulyAsk(title: "Kérdezd Atlast a súlyodról", ask: ask)
    }

    // The lead card: one coloured, read-only surface.
    private func today(_ s: SulySnapshot, week: [SulyLog], store: SulyStore) -> some View {
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let plan = PSulyText.planned(rate: rate, plan: s.season?.weight.kgPerWeek)
        let todays = sulyToday(s.logs, today: sulyTodayString(calendar))
        let line: String = {
            if let todays { return "Ma \(sulyKg(todays.kg)) kg" }
            return week.isEmpty ? "A héten még nem mértél" : "Ma még nem mértél"
        }()
        let goal = goalText(s.season, course: course)
        let spoken = ["Súlytrend", trend.map { "\(sulyKg($0)) kilogramm" },
                      rate.map { "heti \(sulyKg(abs($0))) kilogramm \($0 > 0 ? "hízás" : "fogyás")" }, plan,
                      goal, s.season == nil && !s.logs.isEmpty ? "\(s.logs.count) mérés eddig" : nil,
                      line, "\(week.count) mérés a héten", PSulyText.direction(rate)]
            .compactMap { $0 }.joined(separator: ". ")
        return PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(trend.map(sulyKg) ?? "–").font(PCFont.number(48, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    if trend != nil { Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                    Spacer(minLength: 4)
                    if let rate {
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                PCSymbol(rate > 0.05 ? "arrow.up.right" : (rate < -0.05 ? "arrow.down.right" : "arrow.right"))
                                    .font(.headline.weight(.bold))
                                Text("\(sulyKg(abs(rate))) kg/hét").font(PCFont.number(18, .semibold, relativeTo: .title3))
                            }
                            .foregroundStyle(verdictColor(weightVerdict(course: course, kgPerWeek: rate)))
                            if let plan { Text(plan).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                goalMarker(s, trend: trend, course: course)
                HStack(spacing: 8) {
                    PCSymbol("scalemass.fill").font(.subheadline).accessibilityHidden(true)
                    Text(line).font(PCFont.bodyStrong)
                    Spacer(minLength: 0)
                    Text("\(week.count) a héten").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                .foregroundStyle(PC.ink2)
                PSulyAgeLine(store: store)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func verdictColor(_ v: WeightVerdict) -> Color {
        switch v { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink2 }
    }

    /// The goal in words for VoiceOver: the target and its date, or the band.
    private func goalText(_ season: EvadOverview?, course: SulyCourse) -> String? {
        guard let season else { return nil }
        if course == .maintain, let band = season.weight.band ?? season.pillars.weight.band {
            return "Tartás: \(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kilogramm"
        }
        guard let t = season.weight.targetKg else { return season.head.title }
        return "A cél \(sulyKg(t)) kilogramm" + (sulyDateText(season.pillars.weight.targetDate).map { ", \($0)" } ?? "")
    }

    /// The goal drawn: a flag with the target and its date (or the band), a bar of the way done; the Rutin's door when
    /// the Rutin page is shown.
    @ViewBuilder private func goalMarker(_ s: SulySnapshot, trend: Double?, course: SulyCourse) -> some View {
        if let season = s.season {
            let evadShown = !HiddenAreas.isHidden(HiddenArea.evad)
            let band = season.weight.band ?? season.pillars.weight.band
            let title: String = {
                if course == .maintain, let band { return "\(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kg" }
                return [season.weight.targetKg.map { "\(sulyKg($0)) kg" }, sulyDateText(season.pillars.weight.targetDate)]
                    .compactMap { $0 }.joined(separator: " · ")
            }()
            let frac: Double? = {
                guard course != .maintain, let k = trend, let t = season.weight.targetKg, let s0 = season.weight.series.first?.kg,
                      abs(s0 - t) > 0.05 else { return nil }
                return min(max((s0 - k) / (s0 - t), 0), 1)
            }()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    PCSymbol(course == .maintain ? "equal.circle" : "flag.checkered").font(.subheadline.weight(.semibold))
                    Text(title.isEmpty ? season.head.title : title).font(PCFont.number(17, .semibold, relativeTo: .body))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if evadShown { PCRoundButton("arrow.right", label: "A célt a Rutinban módosítod", size: 36, action: openEvad) }
                }
                .foregroundStyle(hue.text)
                if let frac { PCBar(fraction: frac, hue: hue, height: 8) }
            }
        } else if !s.logs.isEmpty {
            // no Rutin: the old stat row's „mérés eddig" count stands where the goal would
            HStack(spacing: 6) {
                PCSymbol("clipboard").font(.subheadline.weight(.semibold))
                Text("\(s.logs.count) mérés eddig").font(PCFont.bodyStrong)
            }
            .foregroundStyle(PC.ink2)
        }
    }

    // MARK: Curve against the plan

    @ViewBuilder private func curve(_ s: SulySnapshot) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("A súlyod", line: sulyCurveTrailing(s.season))
            if let c = sulyCurve(s.season, trend: s.trend) {
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 14) {
                        PCPlanCurve(values: c.values, labels: c.labels, hue: hue, target: c.target, now: c.now,
                                    planAfterNow: s.season != nil)
                            .frame(height: 160)
                        progress(s)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(curveSpoken(c, season: s.season))
            } else {
                PSulyQuiet(text: "Két mérés után megjelenik a trended vonala.")
            }
        }
    }

    private func curveSpoken(_ c: SulyCurve, season: EvadOverview?) -> String {
        let from = c.values.first.map(sulyKg) ?? "", to = c.values.last.map(sulyKg) ?? ""
        let now = c.values.indices.contains(c.now) ? sulyKg(c.values[c.now]) : nil
        if season != nil {
            return "A súlyod a Rutin \(sulyCurveTrailing(season))én: \(from) kilóról indult, most \(now ?? "–"), a terv vége \(to)"
                + (c.target.map { ", a cél \(sulyKg($0))" } ?? "")
        }
        return "A trended az elmúlt hetekben: \(from) kilóról \(to) kilóra"
    }

    /// Done · left · weeks on this pace (the old curve card's three numbers), when there is a goal to measure against.
    @ViewBuilder private func progress(_ s: SulySnapshot) -> some View {
        if let season = s.season, let target = season.weight.targetKg,
           let trend = s.trend?.latestTrendKg ?? season.weight.trendKg, let start = season.weight.series.first?.kg {
            let done = start - trend, left = trend - target
            let weeks = PSulyText.weeksLeft(left: left, rate: s.trend?.last4wRateKgPerWeek ?? 0)
            HStack(alignment: .top, spacing: 8) {
                PCStat(done < 0 ? "eddig feljött" : "eddig lement", value: sulyKg(abs(done)), unit: "kg", hue: hue, size: 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                PCStat("van még hátra", value: sulyKg(abs(left)), unit: "kg", size: 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                PCStat("ezen az ütemen", value: weeks.map { "\($0)" } ?? "–", unit: "hét", size: 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: This week

    @ViewBuilder private func weekGroup(_ week: [SulyLog]) -> some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("A hét mérései", line: week.isEmpty ? nil : "\(week.count) mérés")
            if week.isEmpty {
                PSulyQuiet(text: "Ezen a héten még nincs mérés. A trend a múlt hét méréseiből él tovább.")
            } else {
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.element.id) { i, log in
                            if i > 0 { PCRule() }
                            PSulyLogRow(log: log, hue: hue, calendar: calendar)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Test

/// Test: the body as the scale sees it — fat %, lean mass, the BMI — and the 90-day lines behind them.
struct PSulyTest: View {
    let store: SulyStore?
    let hue: PCHue
    let openInfo: (SulyInfo) -> Void
    let ask: () -> Void

    var body: some View {
        if let store, let s = store.snapshot {
            let now = Date()
            let fat = sulyLatest(s.fatPct, now: now), lean = sulyLatest(s.leanKg, now: now)
            readings(fat: fat, lean: lean, s: s, store: store)
            line("Testzsír", samples: s.fatPct, unit: "%", spokenUnit: "százalék")
            line("Izomtömeg", samples: s.leanKg, unit: "kg", spokenUnit: "kilogramm")
            if s.fatPct.isEmpty && s.leanKg.isEmpty {
                PSulyQuiet(text: "A testzsír és az izomtömeg a Feelfit mérlegről, az Apple Egészségen át jön ide. Még nincs mérés az elmúlt 90 napból.")
            }
            Button { openInfo(PSulyText.body) } label: {
                PCTray { PCShelfRow(symbol: "info.circle", hue: hue, title: PSulyText.body.title, opens: true) }
            }
            .buttonStyle(PCPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PSulyText.body.title)
            .accessibilityAddTraits(.isButton)
        } else {
            PSulyBlockState(store: store)
        }
        PSulyAsk(title: "Kérdezd Atlast a testedről", ask: ask)
    }

    /// The three readings in one pressed-in well: a number each with its unit, the direction drawn.
    private func readings(fat: Double?, lean: Double?, s: SulySnapshot, store: SulyStore) -> some View {
        let fatTrend = trendOf(s.fatPct), leanTrend = trendOf(s.leanKg)
        let bmiLabel = s.heightCm == nil ? "BMI · nincs magasság" : "BMI"
        let spoken = ["Testzsír \(fat.map { sulyKg($0) + " százalék" } ?? "nincs")" + word(fatTrend),
                      "izomtömeg \(lean.map { sulyKg($0) + " kilogramm" } ?? "nincs")" + word(leanTrend),
                      "\(bmiLabel) \(store.bmi.map(sulyKg) ?? "nincs")",
                      store.ageText.map { "a \($0) elmentett adat, nincs net" } ?? "Frissítve"].joined(separator: ", ")
        return PCWell(padding: 16, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    reading("percent", value: fat, unit: "%", label: "testzsír", trend: fatTrend)
                    reading("figure.strengthtraining.traditional", value: lean, unit: "kg", label: "izomtömeg", trend: leanTrend)
                    reading(nil, value: store.bmi, unit: "", label: bmiLabel, trend: 0)
                }
                PSulyAgeLine(store: store)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func word(_ t: Int) -> String { t < 0 ? ", csökken" : (t > 0 ? ", nő" : "") }

    private func reading(_ symbol: String?, value: Double?, unit: String, label: String, trend: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let symbol { PCGlyphSeat(symbol, hue: hue, size: 30) } else { Color.clear.frame(width: 30, height: 30) }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.map(sulyKg) ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title3))
                    .foregroundStyle(value == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                if value != nil, !unit.isEmpty { Text(unit).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                if trend != 0 {
                    PCSymbol(trend > 0 ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink2)
                }
            }
            Text(label).font(PCFont.label).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func trendOf(_ samples: [SulyBodySample]) -> Int {
        guard samples.count >= 2, let first = samples.first?.value, let last = samples.last?.value else { return 0 }
        return last < first - 0.05 ? -1 : (last > first + 0.05 ? 1 : 0)
    }

    @ViewBuilder private func line(_ label: String, samples: [SulyBodySample], unit: String, spokenUnit: String) -> some View {
        if samples.count >= 2 {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead(label, line: "90 nap")
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 8) {
                        PCSpark(values: samples.map { Optional($0.value) }, hue: hue).frame(height: 110)
                        HStack {
                            Text(shortDate(samples[0].date)); Spacer(); Text("ma")
                        }
                        .font(PCFont.footnote).foregroundStyle(PC.ink3)
                        Text("\(samples.count) mérés · a Feelfit mérlegről, az Apple Egészségen át.")
                            .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label), 90 nap: legutóbb \(sulyKg(samples[samples.count - 1].value)) \(spokenUnit), \(samples.count) mérés")
        }
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = Calendar.current.timeZone
        return sulyShortDate(f.string(from: d))
    }
}

// MARK: - Napló

/// Napló: every weigh-in of the last twelve weeks, by week, this week first, with the week's average.
struct PSulyNaplo: View {
    let store: SulyStore?
    let hue: PCHue
    private let calendar = sulyCalendar()

    var body: some View {
        if let store, let s = store.snapshot {
            let weeks = sulyWeeks(s.logs, today: sulyTodayString(calendar), calendar: calendar)
            if weeks.isEmpty {
                PSulyQuiet(text: "Még nincs mérés az elmúlt tizenkét hétből. Lépj a mérlegre, vagy rögzíts egyet kézzel.")
            }
            ForEach(weeks, id: \.label) { w in
                VStack(alignment: .leading, spacing: PC.gap) {
                    PCGroupHead(vkSentence(w.label), line: w.averageKg.map { "átlag \(sulyKg($0)) kg" })
                    PCTray {
                        VStack(spacing: 0) {
                            ForEach(Array(w.logs.enumerated()), id: \.element.id) { i, log in
                                if i > 0 { PCRule() }
                                PSulyLogRow(log: log, hue: hue, calendar: calendar)
                            }
                        }
                    }
                }
            }
            if !weeks.isEmpty, s.logs.count > weeks.reduce(0, { $0 + $1.logs.count }) {
                Text("A régebbi méréseid a trendben élnek tovább.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            PSulyBlockState(store: store)
        }
    }
}
