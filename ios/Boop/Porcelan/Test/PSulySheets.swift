import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's two drawers (row 24, `mezo-r36n9.421.16`; owner 2026-12-19: „egy külön gomb amivel feljön egy
// drawer és meg tudod nézni a 12 hetes grafikont … gazdagítani meg rendezni"). The 12 weeks: every weigh-in and the
// trend over them, the Rutin's road, the weeks' averages. The body: the scale's readings and their 90-day lines.

// MARK: - Pure: the 12 weeks' points (tested in `PSulyAlvasTests`)

struct PSulyKgPoint: Equatable, Sendable { let date: String; let kg: Double }

enum PSulyCurveBuild {
    static let days = 84

    /// The trend's points of the last 12 weeks (the server's smoothed series).
    static func trend(_ trend: SulyTrend?, today: String, calendar: Calendar) -> [PSulyKgPoint] {
        let from = PSulyWeekBuild.add(-days, to: today, calendar: calendar)
        return (trend?.ewmaSeries ?? []).filter { $0.date > from && $0.date <= today }.map { PSulyKgPoint(date: $0.date, kg: $0.trendKg) }
    }

    /// The trend's step in each of the last `weeks` weeks, oldest first: the trend at the end of a week minus the trend
    /// at the end of the week before (the week ending today last). Nil where the trend has no point yet.
    static func weeklySteps(_ trend: SulyTrend?, today: String, calendar: Calendar, weeks: Int = 12) -> [Double?] {
        let series = (trend?.ewmaSeries ?? []).sorted { $0.date < $1.date }
        func at(_ end: String) -> Double? { series.last { $0.date <= end }?.trendKg }
        let ends = (0...weeks).map { k in PSulyWeekBuild.add(-7 * (weeks - k), to: today, calendar: calendar) }
        let values = ends.map { e in series.first.map { $0.date <= e } == true ? at(e) : nil }
        return (1...weeks).map { k in values[k].flatMap { v in values[k - 1].map { v - $0 } } }
    }

    /// Every weigh-in of the last 12 weeks, oldest first.
    static func weighIns(_ logs: [SulyLog], today: String, calendar: Calendar) -> [PSulyKgPoint] {
        let from = PSulyWeekBuild.add(-days, to: today, calendar: calendar)
        return logs.filter { $0.date > from && $0.date <= today }.sorted { $0.date < $1.date }.map { PSulyKgPoint(date: $0.date, kg: $0.kg) }
    }

    /// A date's place on the 12 weeks, 0…1.
    static func x(_ date: String, today: String, calendar: Calendar) -> Double {
        guard let d = PSulyWeekBuild.date(date, calendar: calendar), let t = PSulyWeekBuild.date(today, calendar: calendar),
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
                steps(today: today)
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
            PStatRow {
                PCStat(since, value: sulyKg(first), unit: "kg", size: 24).frame(maxWidth: .infinity, alignment: .leading)
                PCStat("most", value: sulyKg(last), unit: "kg", hue: hue, size: 24).frame(maxWidth: .infinity, alignment: .leading)
                PCStat("változás", value: (last - first < 0 ? "−" : "+") + sulyKg(abs(last - first)), unit: "kg", size: 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(since) \(sulyKg(first)) kilogramm, most \(sulyKg(last)), \(last - first < 0 ? "lement" : "feljött") \(sulyKg(abs(last - first))) kiló")
    }

    /// Week by week (owner 2026-12-19, „B"): one bar per week, how much the trend moved that week, the Rutin's weekly
    /// pace as a dashed line across them. That is the pace itself: the weeks under or over the plan show at once.
    private func steps(today: String) -> some View {
        let steps = PSulyCurveBuild.weeklySteps(s.trend, today: today, calendar: calendar)
        let plan = s.season?.weight.kgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let first = PSulyWeekBuild.add(-7 * steps.count, to: today, calendar: calendar)
        return VStack(alignment: .leading, spacing: PC.gap) {
            PCCalmCard("Hétről hétre", icon: "chart.bar.fill", hue: .recovery, status: "mennyit változott a trended egy hét alatt", quiet: true, pressed: true, inset: true) {
                VStack(alignment: .leading, spacing: 8) {
                    PSulyWeekSteps(steps: steps, plan: plan, cut: course != .bulk, hue: hue).frame(height: 170).pChartTextCap()
                    HStack { Text(sulyShortDate(first)); Spacer(); Text("ez a hét") }
                        .font(PText.small).foregroundStyle(PC.ink3)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hétről hétre, a trended heti változása: "
                            + steps.compactMap { $0 }.map { ($0 < 0 ? "mínusz " : "plusz ") + sulyKg(abs($0)) }.joined(separator: ", ")
                            + (plan.map { ". A terv heti \(sulyKg(abs($0))) kilogramm" } ?? ""))
    }

    /// The Rutin's whole road, when there is one: the line so far, the plan after now, the goal.
    @ViewBuilder private var rutin: some View {
        if let season = s.season, let c = sulyCurve(season, trend: s.trend) {
            VStack(alignment: .leading, spacing: PC.gap) {
                PCCalmCard("A Rutin útja", icon: "flag.fill", hue: hue, status: sulyCurveTrailing(season), quiet: true, pressed: true, inset: true) {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 16) {
                        PCPlanCurve(values: c.values, labels: c.labels, hue: hue, target: c.target, now: c.now, planAfterNow: true)
                            .frame(height: 170).pChartTextCap()
                        if let plan = season.weight.kgPerWeek {
                            PFactRow(symbol: plan > 0 ? "arrow.up.right" : "arrow.down.right", hue: hue) {
                                Text("A terv heti \(sulyKg(abs(plan))) kg " + (plan > 0 ? "felfelé" : "lefelé"))
                            }
                        }
                        if let target = season.weight.targetKg, let start = season.weight.series.first?.kg,
                           let trend = s.trend?.latestTrendKg ?? season.weight.trendKg {
                            PStatRow {
                                PCStat(start - trend < 0 ? "eddig feljött" : "eddig lement", value: sulyKg(abs(start - trend)), unit: "kg", hue: hue, size: 22)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                PCStat("van még hátra", value: sulyKg(abs(trend - target)), unit: "kg", size: 22)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("A Rutin \(season.head.weeks) hete: \(c.values.first.map(sulyKg) ?? "") kilóról indult, most "
                                    + (c.values.indices.contains(c.now) ? sulyKg(c.values[c.now]) : "–")
                                    + ", a terv vége \(c.values.last.map(sulyKg) ?? "")")
                        if let openEvad, !HiddenAreas.isHidden(HiddenArea.evad) {
                            PCQuietButton(title: "A Rutin megnyitása", chevron: true, action: openEvad)
                                .accessibilityHint("Ott állítod a célt")
                        }
                    }
                }
            }
        }
    }

    /// The weeks' averages as cards to swipe, newest first (owner 2026-12-19: lists become cards), each with its step
    /// from the week before.
    @ViewBuilder private var averages: some View {
        let weeks = sulyWeeks(s.logs, today: sulyTodayString(calendar), calendar: calendar).filter { $0.averageKg != nil }
        if !weeks.isEmpty {
            let items = weeks.enumerated().map { i, w in
                PSulyAverageCard.Item(label: w.label, kg: w.averageKg ?? 0,
                                      step: i + 1 < weeks.count ? weeks[i + 1].averageKg.map { (w.averageKg ?? 0) - $0 } : nil)
            }
            VStack(alignment: .leading, spacing: PC.gap) {
                PCGroupHead("Heti átlagok")
                PCCarousel(items: items, pageWidthFraction: 0.62) { PSulyAverageCard(item: $0) }
            }
        }
    }
}

/// One week's average weight as a card: the week, the kg, the step from the week before.
struct PSulyAverageCard: View {
    struct Item: Identifiable { let label: String; let kg: Double; let step: Double?; var id: String { label } }
    let item: Item

    var body: some View {
        PCTile(padding: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(vkSentence(item.label)).font(PText.strong).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(sulyKg(item.kg)).font(PCFont.number(34, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    Text("kg").font(PText.quiet).foregroundStyle(PC.ink3)
                }
                HStack(spacing: 4) {
                    if let st = item.step, abs(st) >= 0.05 {
                        PCSymbol(st < 0 ? "arrow.down.right" : "arrow.up.right").font(.caption.weight(.bold))
                        Text("\(sulyKg(abs(st))) kg az előzőhöz")
                    } else {
                        Text(item.step == nil ? "az első hét" : "mint az előző")
                    }
                }
                .font(PText.small).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(vkSentence(item.label)): átlag \(sulyKg(item.kg)) kilogramm"
                            + (item.step.map { abs($0) >= 0.05 ? ", \(sulyKg(abs($0))) kilóval \($0 < 0 ? "kevesebb" : "több")" : "" } ?? ""))
    }
}

// MARK: - The body

/// The scale's view of the body: fat %, lean mass, the BMI, their 90-day lines, and where they come from.
struct PSulyBodySheet: View {
    let store: SulyStore
    let hue: PCHue
    let ask: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        PCSheetPage("Testösszetétel", onClose: { dismiss() }) {
            if let s = store.snapshot {
                let now = Date()
                readings(fat: sulyLatest(s.fatPct, now: now), lean: sulyLatest(s.leanKg, now: now), s: s)
                line("Testzsír", samples: s.fatPct, unit: "%", spokenUnit: "százalék", goodDown: true)
                line("Izomtömeg", samples: s.leanKg, unit: "kg", spokenUnit: "kilogramm", goodDown: false)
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
                PStatRow {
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

    /// Then and now (owner 2026-12-19, „B"): the first reading of the 90 days and today's, big, a slanted line between
    /// them in the page's hue when it moved the good way, and the change under it.
    @ViewBuilder private func line(_ label: String, samples: [SulyBodySample], unit: String, spokenUnit: String,
                                   goodDown: Bool) -> some View {
        if samples.count >= 2, let a = samples.first, let z = samples.last {
            let d = z.value - a.value
            let good = abs(d) < 0.05 ? nil : (d < 0) == goodDown
            VStack(alignment: .leading, spacing: PC.gap) {
                PCCalmCard(label, icon: goodDown ? "drop.fill" : "figure.stand", hue: hue, status: "90 nap · \(samples.count) mérés", quiet: true,
                           pressed: true, inset: true) {
                    // at the accessibility sizes then, the change and now stand under each other
                    let big = dynamicType.isAccessibilitySize
                    let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                        : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
                    layout {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sulyKg(a.value)).font(PCFont.number(24, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink3)
                            Text(shortDate(a.date)).font(PText.small).foregroundStyle(PC.ink3)
                        }
                        VStack(spacing: 6) {
                            PSulySlope(fall: d < 0, color: good == true ? hue.strong : PC.ink3).frame(height: 30)
                            Text((d < 0 ? "−" : "+") + sulyKg(abs(d)) + " " + unit).font(PText.label)
                                .foregroundStyle(good == true ? hue.text : PC.ink2)
                        }
                        VStack(alignment: big ? .leading : .trailing, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text(sulyKg(z.value)).font(PCFont.number(30, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                Text(unit).font(PText.quiet).foregroundStyle(PC.ink3)
                            }
                            Text("ma").font(PText.small).foregroundStyle(PC.ink3)
                        }
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label), 90 nap: \(sulyKg(a.value)) \(spokenUnit) volt, most \(sulyKg(z.value)), "
                                + "\(d < 0 ? "csökkent" : "nőtt") \(sulyKg(abs(d))), \(samples.count) mérés")
        }
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = Calendar.current.timeZone
        return sulyShortDate(f.string(from: d))
    }
}

// MARK: - The small drawings of the drawers

/// One bar per week hanging from (or standing on) a zero line: the trend's step that week, its number over the line;
/// the Rutin's weekly pace as a dashed line with „terv 0,4". Bars that go the goal's way wear the hue, the others a
/// quiet grey. One colour family.
struct PSulyWeekSteps: View {
    let steps: [Double?]
    let plan: Double?
    /// The goal lies down (a cut); false for a bulk.
    let cut: Bool
    let hue: PCHue

    var body: some View {
        Canvas { ctx, size in
            let vals = steps.compactMap { $0 }
            let up = max(vals.filter { $0 > 0 }.max() ?? 0, plan.map { max($0, 0) } ?? 0)
            let down = max(-(vals.filter { $0 < 0 }.min() ?? 0), plan.map { max(-$0, 0) } ?? 0)
            let span = max(up + down, 0.1) * 1.15
            let top: CGFloat = 20, bottom: CGFloat = 6, h = size.height - top - bottom
            let zero = top + h * CGFloat(up * 1.075 / span)
            func y(_ v: Double) -> CGFloat { zero - h * CGFloat(v / span) }
            let n = max(steps.count, 1), slot = size.width / CGFloat(n), w = min(22, slot * 0.62)
            var axis = Path(); axis.move(to: CGPoint(x: 0, y: zero)); axis.addLine(to: CGPoint(x: size.width, y: zero))
            ctx.stroke(axis, with: .color(PC.ink3.opacity(0.5)), lineWidth: 1)
            for (k, v) in steps.enumerated() {
                let cx = slot * (CGFloat(k) + 0.5)
                guard let v else {
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 2, y: zero - 2, width: 4, height: 4)), with: .color(PC.ink3))
                    continue
                }
                let towards = cut ? v < 0 : v > 0
                let r = CGRect(x: cx - w / 2, y: min(zero, y(v)), width: w, height: max(abs(y(v) - zero), 3))
                ctx.fill(Path(roundedRect: r, cornerRadius: min(6, w / 2)), with: .color(towards ? hue.strong : PC.ink3.opacity(0.45)))
                let label = Text(sulyKg(abs(v))).font(PCFont.number(11, .medium, relativeTo: .caption2)).foregroundStyle(PC.ink2)
                ctx.draw(label, at: CGPoint(x: cx, y: v < 0 ? zero - 9 : zero + 9))
            }
            if let plan {
                var line = Path(); line.move(to: CGPoint(x: 0, y: y(plan))); line.addLine(to: CGPoint(x: size.width, y: y(plan)))
                ctx.stroke(line, with: .color(PC.ink), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                let tag = Text("terv \(sulyKg(abs(plan)))").font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink)
                ctx.draw(tag, at: CGPoint(x: size.width, y: y(plan) + (plan < 0 ? 11 : -11)), anchor: .trailing)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A short slanted line ending in a ring: down when the value fell, up when it rose.
struct PSulySlope: View {
    let fall: Bool
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let r: CGFloat = 5
            let a = CGPoint(x: 2, y: fall ? r : size.height - r), b = CGPoint(x: size.width - r - 2, y: fall ? size.height - r : r)
            var p = Path(); p.move(to: a); p.addLine(to: b)
            ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let ring = CGRect(x: b.x - r, y: b.y - r, width: 2 * r, height: 2 * r)
            ctx.fill(Path(ellipseIn: ring), with: .color(PC.tile))
            ctx.stroke(Path(ellipseIn: ring.insetBy(dx: 1.2, dy: 1.2)), with: .color(color), lineWidth: 2.5)
        }
        .accessibilityHidden(true)
    }
}
