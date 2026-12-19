import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's two drawers (row 24, `mezo-r36n9.421.16`; owner 2026-12-19: „egy külön gomb amivel feljön egy
// drawer és meg tudod nézni a 12 hetes grafikont … gazdagítani meg rendezni"). The 12 weeks: every weigh-in and the
// trend over them, the Rutin's road, the weeks' averages. The body: the scale's readings and their 90-day lines.

// MARK: - Pure: the 12 weeks' points (tested in `PSulyWeekBuildTests`)

struct PSulyKgPoint: Equatable, Sendable { let date: String; let kg: Double }

enum PSulyCurveBuild {
    static let days = 84

    /// The trend's points of the last 12 weeks (the server's smoothed series).
    static func trend(_ trend: SulyTrend?, today: String, calendar: Calendar) -> [PSulyKgPoint] {
        let from = PSulyWeekBuild.add(-days, to: today, calendar: calendar)
        return (trend?.ewmaSeries ?? []).filter { $0.date > from && $0.date <= today }.map { PSulyKgPoint(date: $0.date, kg: $0.trendKg) }
    }

    /// Every weigh-in of the last 12 weeks, oldest first.
    static func weighIns(_ logs: [SulyLog], today: String, calendar: Calendar) -> [PSulyKgPoint] {
        let from = PSulyWeekBuild.add(-days, to: today, calendar: calendar)
        return logs.filter { $0.date > from && $0.date <= today }.sorted { $0.date < $1.date }.map { PSulyKgPoint(date: $0.date, kg: $0.kg) }
    }

    /// A date's place on the 12 weeks, 0…1.
    static func x(_ date: String, today: String, calendar: Calendar) -> Double {
        let f = PSulyWeekBuild.formatter(calendar)
        guard let d = f.date(from: date), let t = f.date(from: today),
              let n = calendar.dateComponents([.day], from: d, to: t).day else { return 0 }
        return min(max(1 - Double(n) / Double(days - 1), 0), 1)
    }

    /// Four dates under the chart: 12, 8 and 4 weeks ago, and today.
    static func marks(today: String, calendar: Calendar) -> [String] {
        [-(days - 1), -56, -28].map { sulyShortDate(PSulyWeekBuild.add($0, to: today, calendar: calendar)) } + ["ma"]
    }
}

// MARK: - The 12 weeks

struct PSulyCurveSheet: View {
    let s: SulySnapshot
    let hue: PCHue
    /// The Rutin's door beside its road; nil leaves it out.
    var openEvad: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    private let calendar = sulyCalendar()

    var body: some View {
        let today = sulyTodayString(calendar)
        let line = PSulyCurveBuild.trend(s.trend, today: today, calendar: calendar)
        let dots = PSulyCurveBuild.weighIns(s.logs, today: today, calendar: calendar)
        PCSheetPage("12 hét", onClose: { dismiss() }) {
            if line.count >= 2 || dots.count >= 2 {
                numbers(line: line, dots: dots)
                chart(line: line, dots: dots, today: today)
            } else {
                PSulyQuiet(text: "Két mérés után megjelenik a trended vonala.")
            }
            rutin
            averages
        }
        .environment(\.pcSkin, .test)
    }

    private func numbers(line: [PSulyKgPoint], dots: [PSulyKgPoint]) -> some View {
        let pts = line.count >= 2 ? line : dots
        let first = pts.first?.kg ?? 0, last = pts.last?.kg ?? 0
        let since = pts.first.map { sulyShortDate($0.date) } ?? ""
        return PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
            HStack(alignment: .top, spacing: 8) {
                PCStat(since, value: sulyKg(first), unit: "kg", size: 24).frame(maxWidth: .infinity, alignment: .leading)
                PCStat("most", value: sulyKg(last), unit: "kg", hue: hue, size: 24).frame(maxWidth: .infinity, alignment: .leading)
                PCStat("változás", value: (last - first < 0 ? "−" : "+") + sulyKg(abs(last - first)), unit: "kg", size: 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(since) \(sulyKg(first)) kilogramm, most \(sulyKg(last)), \(last - first < 0 ? "lement" : "feljött") \(sulyKg(abs(last - first))) kiló")
    }

    private func chart(line: [PSulyKgPoint], dots: [PSulyKgPoint], today: String) -> some View {
        let x = { (d: String) in PSulyCurveBuild.x(d, today: today, calendar: calendar) }
        return PCWell(padding: 16, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 12) {
                PCWeighChart(dots: dots.map { .init(x: x($0.date), kg: $0.kg) }, line: line.map { .init(x: x($0.date), kg: $0.kg) },
                             target: s.season?.weight.targetKg, hue: hue, marks: PSulyCurveBuild.marks(today: today, calendar: calendar))
                    .frame(height: 240)
                HStack(spacing: 14) {
                    HStack(spacing: 5) { Circle().fill(hue.strong.opacity(0.35)).frame(width: 8, height: 8); Text("mérés") }
                    HStack(spacing: 5) { Capsule().fill(hue.strong).frame(width: 16, height: 3); Text("trend") }
                    if s.season?.weight.targetKg != nil {
                        HStack(spacing: 5) {
                            Capsule().stroke(hue.text, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])).frame(width: 16, height: 1)
                            Text("cél")
                        }
                    }
                }
                .font(PText.small).foregroundStyle(PC.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A súlyod 12 hete: \(dots.count) mérés, a trend \(line.first.map { sulyKg($0.kg) } ?? "–") kilóról \(line.last.map { sulyKg($0.kg) } ?? "–") kilóra"
                            + (s.season?.weight.targetKg.map { ", a cél \(sulyKg($0))" } ?? ""))
    }

    /// The Rutin's whole road, when there is one: the line so far, the plan after now, the goal.
    @ViewBuilder private var rutin: some View {
        if let season = s.season, let c = sulyCurve(season, trend: s.trend) {
            VStack(alignment: .leading, spacing: PC.gap) {
                HStack(alignment: .center, spacing: 8) {
                    PCGroupHead("A Rutin útja", line: sulyCurveTrailing(season))
                    if let openEvad, !HiddenAreas.isHidden(HiddenArea.evad) {
                        Spacer(minLength: 4)
                        PCRoundButton("arrow.right", label: "A Rutin megnyitása, ott állítod a célt", size: 36, action: openEvad)
                    }
                }
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 16) {
                        PCPlanCurve(values: c.values, labels: c.labels, hue: hue, target: c.target, now: c.now, planAfterNow: true)
                            .frame(height: 170)
                        if let plan = season.weight.kgPerWeek {
                            PFactRow(symbol: plan > 0 ? "arrow.up.right" : "arrow.down.right", hue: hue) {
                                Text("A terv heti \(sulyKg(abs(plan))) kg " + (plan > 0 ? "felfelé" : "lefelé"))
                            }
                        }
                        if let target = season.weight.targetKg, let start = season.weight.series.first?.kg,
                           let trend = s.trend?.latestTrendKg ?? season.weight.trendKg {
                            HStack(alignment: .top, spacing: 8) {
                                PCStat(start - trend < 0 ? "eddig feljött" : "eddig lement", value: sulyKg(abs(start - trend)), unit: "kg", hue: hue, size: 22)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                PCStat("van még hátra", value: sulyKg(abs(trend - target)), unit: "kg", size: 22)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A Rutin \(season.head.weeks) hete: \(c.values.first.map(sulyKg) ?? "") kilóról indult, most "
                                    + (c.values.indices.contains(c.now) ? sulyKg(c.values[c.now]) : "–")
                                    + ", a terv vége \(c.values.last.map(sulyKg) ?? "")")
            }
        }
    }

    /// The weeks' averages, newest first, each with its step from the week before.
    @ViewBuilder private var averages: some View {
        let weeks = sulyWeeks(s.logs, today: sulyTodayString(calendar), calendar: calendar).filter { $0.averageKg != nil }
        if !weeks.isEmpty {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Heti átlagok")
                PCTray {
                    VStack(spacing: 0) {
                        ForEach(Array(weeks.enumerated()), id: \.element.label) { i, w in
                            if i > 0 { PCRule() }
                            let step = i + 1 < weeks.count ? weeks[i + 1].averageKg.flatMap { p in w.averageKg.map { $0 - p } } : nil
                            HStack(spacing: 12) {
                                Text(vkSentence(w.label)).font(PText.strong).foregroundStyle(PC.ink)
                                Spacer(minLength: 8)
                                if let step, abs(step) >= 0.05 {
                                    HStack(spacing: 2) {
                                        PCSymbol(step < 0 ? "arrow.down.right" : "arrow.up.right").font(.caption.weight(.bold))
                                        Text(sulyKg(abs(step))).font(PText.small.weight(.semibold))
                                    }
                                    .foregroundStyle(PC.ink3)
                                }
                                Text("\(sulyKg(w.averageKg ?? 0)) kg").font(PCFont.number(17, .semibold, relativeTo: .body))
                                    .foregroundStyle(PC.ink).frame(minWidth: 72, alignment: .trailing)
                            }
                            .padding(.horizontal, 18).frame(minHeight: 50)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(vkSentence(w.label)): átlag \(sulyKg(w.averageKg ?? 0)) kilogramm"
                                                + (step.map { abs($0) >= 0.05 ? ", \(sulyKg(abs($0))) kilóval \($0 < 0 ? "kevesebb" : "több")" : "" } ?? ""))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - The body

/// The scale's view of the body: fat %, lean mass, the BMI, their 90-day lines, and where they come from.
struct PSulyBodySheet: View {
    let store: SulyStore
    let hue: PCHue
    let ask: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PCSheetPage("Testösszetétel", onClose: { dismiss() }) {
            if let s = store.snapshot {
                let now = Date()
                readings(fat: sulyLatest(s.fatPct, now: now), lean: sulyLatest(s.leanKg, now: now), s: s)
                line("Testzsír", samples: s.fatPct, unit: "%", spokenUnit: "százalék")
                line("Izomtömeg", samples: s.leanKg, unit: "kg", spokenUnit: "kilogramm")
                if s.fatPct.isEmpty && s.leanKg.isEmpty {
                    PSulyQuiet(text: "A testzsír és az izomtömeg a Feelfit mérlegről, az Apple Egészségen át jön ide. Még nincs mérés az elmúlt 90 napból.")
                }
            } else {
                PSulyBlockState(store: store)
            }
            VStack(alignment: .leading, spacing: 10) {
                PCGroupHead(PSulyText.body.title)
                ForEach(Array(PSulyText.blocks(PSulyText.body.body).enumerated()), id: \.offset) { _, block in
                    ((try? AttributedString(markdown: block, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                        .map(Text.init) ?? Text(block))
                        .font(PText.quiet).foregroundStyle(PC.ink2).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                }
            }
            PSulyAsk(title: "Kérdezd Atlast a testedről") { dismiss(); ask() }
        }
        .environment(\.pcSkin, .test)
    }

    private func readings(fat: Double?, lean: Double?, s: SulySnapshot) -> some View {
        let fatTrend = trendOf(s.fatPct), leanTrend = trendOf(s.leanKg)
        let bmiLabel = s.heightCm == nil ? "BMI · nincs magasság" : "BMI"
        let spoken = ["Testzsír \(fat.map { sulyKg($0) + " százalék" } ?? "nincs")" + word(fatTrend),
                      "izomtömeg \(lean.map { sulyKg($0) + " kilogramm" } ?? "nincs")" + word(leanTrend),
                      "\(bmiLabel) \(store.bmi.map(sulyKg) ?? "nincs")",
                      store.ageText.map { "a \($0) elmentett adat, nincs net" } ?? "Frissítve"].joined(separator: ", ")
        return PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    reading("percent", value: fat, unit: "%", label: "testzsír", trend: fatTrend)
                    reading("figure.strengthtraining.traditional", value: lean, unit: "kg", label: "izomtömeg", trend: leanTrend)
                    reading("scalemass.fill", value: store.bmi, unit: "", label: bmiLabel, trend: 0)
                }
                PSulyAgeLine(store: store)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func word(_ t: Int) -> String { t < 0 ? ", csökken" : (t > 0 ? ", nő" : "") }

    private func reading(_ symbol: String, value: Double?, unit: String, label: String, trend: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PCGlyphSeat(symbol, hue: hue, size: 30)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.map(sulyKg) ?? "–").font(PCFont.number(24, .semibold, relativeTo: .title3))
                    .foregroundStyle(value == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                if value != nil, !unit.isEmpty { Text(unit).font(PText.small).foregroundStyle(PC.ink3) }
                if trend != 0 {
                    PCSymbol(trend > 0 ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink2)
                }
            }
            Text(label).font(PText.label).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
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
                PCGroupHead(label, line: "90 nap · \(samples.count) mérés")
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 8) {
                        PCSpark(values: samples.map { Optional($0.value) }, hue: hue).frame(height: 120)
                        HStack { Text(shortDate(samples[0].date)); Spacer(); Text("ma") }
                            .font(PText.small).foregroundStyle(PC.ink3)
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
