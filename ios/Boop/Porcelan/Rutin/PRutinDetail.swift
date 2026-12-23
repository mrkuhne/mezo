import SwiftUI
import Charts
import BoopCore
import BoopDesign

// The Rutin's parts, each on a page of its own (owner, 2026-12-21): the page shows a tile per part, a tap opens its
// detail. Everything here is read from the same overview and week the page already loads; nothing is edited here
// (the Rutin changes only through „Rutin módosítása").

/// A part's tile on the Rutin page: its mark, its name, its main number, one quiet line, and this week's count as a
/// bar. Raised: a tap opens the part's page.
struct PRutinPartTile: View {
    let part: PRutinPart
    let value: String
    let line: String?
    let count: PRutinCount?
    /// The weight tile shows its course instead of a count.
    var course: [Double?] = []
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            PCTile(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        PCGlyphSeat(part.symbol, hue: part.hue, size: 46)
                        Spacer(minLength: 6)
                        PCSymbol("chevron.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink3)
                            .frame(width: 28, height: 28).background(PCSeatDisc(fill: PC.ink.opacity(0.05), size: 28))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(part.title).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(value).font(PCFont.number(21, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        if let line {
                            Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    if let count {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("elmúlt 7 nap").font(.system(.caption2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                            HStack(spacing: 8) {
                                PCBar(fraction: count.fraction, hue: part.hue, height: 6)
                                Text(count.text).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink2)
                                    .fixedSize()
                            }
                        }
                    } else if course.count > 1 {
                        PCSpark(values: course, hue: part.hue).frame(height: 30)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([part.title, value, line, count.map { "Az elmúlt 7 napban \($0.spoken(PRutinLines.countWord(part)))" }]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a részleteket")
        .accessibilityAddTraits(.isButton)
    }
}

/// One part's page: the part's coloured lead card, this week day by day, the plan's numbers, what Atlas noticed.
struct PRutinPartPage: View {
    let part: PRutinPart
    @Environment(EvadStore.self) private var store: EvadStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The seven judged days behind the count (yesterday and the six before); nil until read or offline.
    @State private var days: [EvadAdherenceDay]?
    /// The same response's count, so the number and the marks always cover the same seven days.
    @State private var summary: EvadAdherence?
    private var dates: [String] { PRutinLines.lastSeven(today: evadYMD(BoopClock.now())) }

    var body: some View {
        PRutinBackPage(title: part.title, onClose: { dismiss() }) {
            if let o = store?.overview {
                switch part {
                case .edzes: edzes(o)
                case .etel: etel(o)
                case .alvas: alvas(o)
                case .suly: suly(o)
                }
                ForEach(o.insights.filter { PRutinPart.of(insight: $0.key) == part }, id: \.key) {
                    PCAtlasNote(title: $0.title, text: $0.body)
                }
                #if DEBUG
                // SPIKE (mezo-r36n9.526): the waiting tile in the short-night observation's slot, `-pVarakozo collecting|nofinding|ready`
                if part == .alvas, let w = UserDefaults.standard.string(forKey: "pVarakozo") {
                    switch w {
                    case "ready":
                        ZStack(alignment: .topTrailing) {
                            PCAtlasNote(title: "Rövid éjszaka után többet eszel",
                                        text: "A hat óránál rövidebb éjszakáid utáni napokon átlagosan egy kisebb étkezésnyivel több kerül a tányérodra.")
                            PCNewMark().padding(14)
                        }
                    case "nofinding":
                        PCWaitTile(symbol: "moon.zzz.fill", hue: part.hue, title: "Rövid éjszaka után", state: .noFinding, sentence: "")
                    default:
                        PCWaitTile(symbol: "moon.zzz.fill", hue: part.hue, title: "Rövid éjszaka után",
                                   state: .collecting([PCWaitCount(have: 3, need: 5, unit: "rövid éjszaka"),
                                                       PCWaitCount(have: 10, need: 10, unit: "többi éjszaka")]),
                                   sentence: "Figyelem, másképp eszel-e egy rövid éjszaka után.")
                    }
                }
                #endif
            }
        }
        .task {
            guard part != .suly, let d = dates.first, let e = dates.last else { return }
            if let r = try? await store?.client?.adherence(from: d, to: e) { days = r.days; summary = r.summary }
        }
    }

    // MARK: Shared pieces

    /// The server's count of the last seven days (the overview's), the same the tile shows.
    private var adherence: EvadAdherence? { summary ?? store?.overview?.adherence }

    /// The part's lead card: its mark, a headline, a line, then the plan's numbers side by side.
    private func lead(_ headline: String, line: String?, stats: [(String, String, String?)]) -> some View {
        PCTile(padding: 18, tint: part.hue, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 14) {
                    PCGlyphSeat(part.symbol, hue: part.hue, size: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(headline).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let line { Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true) }
                    }
                }
                if !stats.isEmpty {
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                              : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                    layout {
                        ForEach(stats, id: \.0) { s in
                            PCStat(s.0, value: s.1, unit: s.2, size: 22).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    /// The last seven days of the part: the count as a bar and the days as marks.
    @ViewBuilder private func thisWeek() -> some View {
        let count = PRutinLines.count(part, adherence)
        VStack(alignment: .leading, spacing: 10) {
            Text("Az elmúlt 7 nap").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 16) {
                    if let count {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(count.text).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                Text(PRutinLines.countWord(part)).font(PCFont.body).foregroundStyle(PC.ink2)
                            }
                            PCBar(fraction: count.fraction, hue: part.hue, height: 8)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(count.spoken(PRutinLines.countWord(part)))
                    } else {
                        Text("Még nincs mit nézni: az első napok után látod, hogy megy.").font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let days {
                        PRutinWeekMarks(marks: PRutinLines.marks(part, dates: dates, days: days), dates: dates, hue: part.hue)
                    }
                }
            }
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCWell(padding: 0, radius: PC.tileRadius) { VStack(spacing: 0) { content() }.padding(.vertical, 4) }
                .accessibilityElement(children: .contain)
        }
    }

    private func row(_ symbol: String, _ title: String, _ value: String?) -> some View {
        PCShelfRow(symbol: symbol, hue: part.hue, title: title, line: value)
            .accessibilityElement(children: .combine)
    }

    // MARK: Edzés

    @ViewBuilder private func edzes(_ o: EvadOverview) -> some View {
        let b = o.pillars.block
        let span = (b.fromWeek != nil && b.toWeek != nil) ? "a Rutin \(b.fromWeek!).–\(b.toWeek!). hetében" : nil
        lead(b.title ?? "Edzésblokk", line: span, stats: [
            ("Edzés", "\(b.gymDays.count)", "nap / hét"),
            ("Sport", "\(b.sport.count)", "alkalom"),
        ] + (b.blockWeeks.map { [("Blokk", "\($0)", "hét")] } ?? []))
        thisWeek()
        VStack(alignment: .leading, spacing: 10) {
            Text("A heted").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 14) {
                    PRutinWeekPlan(gymDays: b.gymDays, sport: b.sport.map(\.dayOfWeek), hue: part.hue)
                    ForEach(Array(b.sport.enumerated()), id: \.offset) { _, s in
                        HStack(spacing: 10) {
                            PCSymbol(PRutinLines.sportSymbol(s.sport)).font(.subheadline.weight(.semibold)).foregroundStyle(part.hue.text)
                                .frame(width: 24).accessibilityHidden(true)
                            Text(PRutinLines.slot(s)).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        let weeks = evadSeasonWeeks(o)
        if !weeks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("A Rutin hetei").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                PCWell(padding: 16, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 14) {
                        PRutinSeasonWeeks(weeks: weeks, hue: part.hue)
                        ForEach(o.upcoming.prefix(3), id: \.week) { u in
                            HStack(alignment: .top, spacing: 10) {
                                PCSymbol(u.kind == "deload" ? "leaf.fill" : "flag.checkered").font(.subheadline.weight(.semibold))
                                    .foregroundStyle(part.hue.text).frame(width: 24).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(PRutinLines.upcoming(u)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                    Text(u.text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    // MARK: Étel

    @ViewBuilder private func etel(_ o: EvadOverview) -> some View {
        let f = o.pillars.food
        lead(f.trainDayKcal.map { "\($0) kcal" } ?? "Étel", line: f.trainDayKcal == nil ? nil : "edzésnapon", stats: [
            f.restDayKcal.map { ("Pihenőnapon", "\($0)", "kcal") },
            f.proteinG.map { ("Fehérje", "\($0)", "g") },
        ].compactMap { $0 })
        thisWeek()
        section("A keret") {
            row("dumbbell.fill", "Edzésnapon", f.trainDayKcal.map { "\($0) kcal" })
            if let k = f.trainSportDayKcal { PCRule(); row("figure.volleyball", "Edzés + sport napon", "\(k) kcal") }
            PCRule()
            row("leaf.fill", "Pihenőnapon", f.restDayKcal.map { "\($0) kcal" })
            PCRule()
            row("bolt.fill", "Fehérje", f.proteinG.map { "\($0) g naponta" })
        }
        if f.allowedCount != nil || f.recipeCount != nil || f.novaMax != nil {
            section("Mit eszel") {
                if let n = f.allowedCount { row("checklist", "Engedett ételek", "\(n) féle") }
                if let n = f.recipeCount { PCRule(); row("book.fill", "Receptek", "\(n) recept illik a Rutinhoz") }
                if let n = f.novaMax { PCRule(); row("cabinet.fill", "Feldolgozottság", "legfeljebb NOVA \(n)") }
            }
        }
    }

    // MARK: Alvás

    @ViewBuilder private func alvas(_ o: EvadOverview) -> some View {
        let s = o.pillars.sleep
        lead(s.needMin.map(PRutinLines.hm) ?? "Alvás", line: s.needMin == nil ? nil : "ennyi alvás kell egy éjszaka", stats: [
            s.bedtime.map { ("Lefekvés", $0, nil) },
            s.avgMin.map { ("Átlagod", PRutinLines.hm($0), nil) },
        ].compactMap { $0 })
        thisWeek()
        section("Az alvásod terve") {
            row("moon.fill", "Alvásigény", s.needMin.map(PRutinLines.hm))
            if let base = s.baseMin { PCRule(); row("bed.double.fill", "Alapigény terhelés nélkül", PRutinLines.hm(base)) }
            if let a = PRutinLines.anchor(s.anchor, s.anchorTime) {
                PCRule(); row(s.anchor == "BED" ? "moon.stars.fill" : "sunrise.fill", "Ehhez igazodik", a)
            }
            if let b = s.bedtime { PCRule(); row("clock.fill", "Lefekvés", b) }
        }
        if let need = s.needMin, let avg = s.avgMin {
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Átlagosan \(PRutinLines.hm(avg)) alszol, \(PRutinLines.hm(need)) kellene")
                        .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    PCBar(fraction: PRutinLines.sleepFraction(avgMin: avg, needMin: need) ?? 0, hue: part.hue, height: 8)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Súly

    @ViewBuilder private func suly(_ o: EvadOverview) -> some View {
        let w = o.weight
        let pw = o.pillars.weight
        let r = weightReading(suly?.snapshot, today: testDay(Date()))
        let latest = PRutinLines.latest(kg: r.latestKg, daysAgo: r.lastWeighInDaysAgo)
        let band = w.band ?? pw.band
        let target = w.targetKg ?? pw.targetKg
        lead(w.trendKg.map { "\(evadKg($0)) kg" } ?? "Nincs mérés",
             line: w.trendKg == nil ? latest : (["trend"] + [latest].compactMap { $0 }).joined(separator: " · "), stats: [
            target.map { ("Cél", evadKg($0), "kg") } ?? band.map { ("Sáv", "\(evadKg($0.lowKg))–\(evadKg($0.highKg))", "kg") },
            (w.kgPerWeek ?? pw.kgPerWeek).map { ("Tempó", PRutinLines.perWeek($0).replacingOccurrences(of: " kg / hét", with: ""), "kg/hét") },
        ].compactMap { $0 })
        VStack(alignment: .leading, spacing: 10) {
            Text("Az utad").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCWell(padding: 16, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    // the pace is always said (the old hero's pill), also when the points are too few to draw
                    PCStatusPill(PRutinLines.pace(o.head.status), hue: part.hue)
                    if w.series.count + w.projection.count > 1 {
                        PRutinWeightChart(series: w.series, projection: w.projection, target: target, band: band,
                                          start: o.season.startDate, end: o.season.endDate, weeks: o.head.weeks, hue: part.hue)
                            .frame(height: 180)
                    }
                }
            }
        }
        section("A cél") {
            if let t = target { row("target", "Célsúly", "\(evadKg(t)) kg") }
            if let b = band { PCRule(); row("ruler.fill", "Sáv", evadBandText(b)) }
            if let d = pw.targetDate { PCRule(); row("flag.fill", "Céldátum", evadShortDate(d)) }
            if let d = pw.deltaKg { PCRule(); row("chart.line.uptrend.xyaxis", "Változás a Rutin végéig", "\(d < 0 ? "−" : "+")\(evadKg(abs(d))) kg") }
            if let v = evadPaceWord(w.paceVerdict) { PCRule(); row("stopwatch.fill", "A tempó", v.prefix(1).uppercased() + v.dropFirst()) }
        }
    }
}

/// Seven days of one part as marks: filled = kept, ring with a cross = slipped, leaf = kímélő, faint = open or rest.
struct PRutinWeekMarks: View {
    let marks: [PRutinMark]
    let dates: [String]
    let hue: PCHue
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(marks.enumerated()), id: \.offset) { i, m in
                VStack(spacing: 6) {
                    ZStack {
                        switch m {
                        case .kept: Circle().fill(hue.strong)
                            PCSymbol("checkmark").font(.caption2.weight(.heavy)).foregroundStyle(.white)
                        case .slipped: Circle().strokeBorder(PC.worseText.opacity(0.7), lineWidth: 2)
                            PCSymbol("xmark").font(.caption2.weight(.heavy)).foregroundStyle(PC.worseText)
                        case .excused: Circle().fill(PC.ink.opacity(0.06))
                            PCSymbol("leaf.fill").font(.caption2.weight(.bold)).foregroundStyle(PC.ink3)
                        case .open: Circle().strokeBorder(PC.ink.opacity(0.15), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        case .rest: Circle().fill(PC.ink.opacity(0.05))
                        }
                    }
                    .frame(width: 30, height: 30)
                    Text(evadDayLetters[PRutinLines.weekday(dates[i])]).font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(PC.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PRutinLines.spoken(marks, dates: dates))
    }
}

/// The block's week: which days are gym and which are sport.
struct PRutinWeekPlan: View {
    let gymDays: [Int]
    let sport: [Int]
    let hue: PCHue
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let gym = gymDays.contains(i), sp = sport.contains(i)
                VStack(spacing: 6) {
                    Text(evadDayLetters[i]).font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(gym || sp ? PC.ink : PC.ink3)
                    VStack(spacing: 3) {
                        PCSymbol(gym ? "dumbbell.fill" : (sp ? "figure.volleyball" : "moon.zzz.fill"), size: 14)
                            .foregroundStyle(gym || sp ? hue.text : PC.ink3)
                            .opacity(gym || sp ? 1 : 0.5)
                        if gym && sp { PCSymbol("figure.volleyball", size: 12).foregroundStyle(hue.text) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(gym || sp ? hue.soft : PC.ink.opacity(0.04)))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((0..<7).map { i in
            let what = [gymDays.contains(i) ? "edzés" : nil, sport.contains(i) ? "sport" : nil].compactMap { $0 }
            return "\(evadDayNames[i]) \(what.isEmpty ? "pihenő" : what.joined(separator: " és "))"
        }.joined(separator: ", "))
    }
}

/// The season's weeks as a strip: done weeks filled, this week marked, lighter weeks with a leaf.
struct PRutinSeasonWeeks: View {
    let weeks: [EvadWeekCell]
    let hue: PCHue
    var body: some View {
        let now = weeks.first(where: \.current)?.week ?? 0
        HStack(spacing: 4) {
            ForEach(weeks, id: \.week) { c in
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(c.week < now ? hue.strong : (c.current ? hue.soft : PC.ink.opacity(0.06)))
                    if c.current {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(hue.strong, lineWidth: 2)
                    }
                    if c.lighter { PCSymbol("leaf.fill", size: 9).foregroundStyle(c.week < now ? .white : hue.text) }
                }
                .frame(maxWidth: .infinity).frame(height: 26)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(now). hét a \(weeks.count) hétből" + (weeks.filter(\.lighter).isEmpty ? ""
            : ", könnyebb hét: " + weeks.filter(\.lighter).map { "\($0.week)." }.joined(separator: ", ")))
    }
}

/// The weight so far and the plan ahead on the season's calendar: measured line solid, plan dashed, the target or
/// the band behind. Points sit on their own dates (weigh-ins are irregular, the plan is weekly).
struct PRutinWeightChart: View {
    let series: [EvadWeightPoint]
    let projection: [EvadWeightPoint]
    let target: Double?
    let band: EvadBand?
    let start: String
    let end: String
    let weeks: Int
    let hue: PCHue

    private struct Pt: Identifiable { let id: Int; let date: Date; let kg: Double }

    var body: some View {
        let measured = points(series)
        // the plan continues from the last weigh-in when there is one
        let plan = (measured.last.map { [$0] } ?? []) + points(projection, offset: 1000)
        let all = (measured + plan).map(\.kg) + [target, band?.lowKg, band?.highKg].compactMap { $0 }
        let lo = (all.min() ?? 0) - 0.6, hi = (all.max() ?? 1) + 0.6
        let dates = (measured + plan).map(\.date)
        let first = [PRutinLines.date(start), dates.min()].compactMap { $0 }.min() ?? Date()
        let last = [PRutinLines.date(end), dates.max()].compactMap { $0 }.max() ?? first.addingTimeInterval(86_400)
        let now = Calendar.current.startOfDay(for: BoopClock.now())
        let marks = [first, now, last].filter { $0 >= first && $0 <= last }
        Chart {
            if let band {
                RectangleMark(xStart: .value("tól", first), xEnd: .value("ig", last),
                              yStart: .value("alsó", band.lowKg), yEnd: .value("felső", band.highKg))
                    .foregroundStyle(hue.soft)
            }
            if let target {
                RuleMark(y: .value("cél", target)).foregroundStyle(PC.ink3)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("cél \(evadKg(target))").font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink3)
                    }
            }
            ForEach(measured) { p in
                LineMark(x: .value("nap", p.date), y: .value("kg", p.kg), series: .value("vonal", "mért"))
                    .foregroundStyle(hue.strong).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }
            ForEach(plan) { p in
                LineMark(x: .value("nap", p.date), y: .value("kg", p.kg), series: .value("vonal", "terv"))
                    .foregroundStyle(hue.strong.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
            }
            if let p = measured.last {
                PointMark(x: .value("nap", p.date), y: .value("kg", p.kg)).foregroundStyle(hue.strong).symbolSize(90)
            }
        }
        .chartYScale(domain: lo...hi)
        .chartXScale(domain: first...last)
        .chartXAxis {
            AxisMarks(values: marks) { v in
                AxisValueLabel {
                    let d = v.as(Date.self) ?? first
                    Text(d == first ? "1. hét" : (d == last ? "\(weeks). hét" : "most"))
                        .font(.system(.caption2, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in
                AxisGridLine().foregroundStyle(PC.ink.opacity(0.06))
                AxisValueLabel { Text(evadKg(v.as(Double.self) ?? 0)).font(.system(.caption2, design: .rounded)).foregroundStyle(PC.ink3) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Súlygörbe: most \(series.last.map { evadKg($0.kg) } ?? "–") kg"
            + (projection.last.map { ", a terv a Rutin végére \(evadKg($0.kg)) kg" } ?? ""))
    }

    private func points(_ p: [EvadWeightPoint], offset: Int = 0) -> [Pt] {
        p.enumerated().compactMap { i, w in PRutinLines.date(w.date).map { Pt(id: offset + i, date: $0, kg: w.kg) } }
    }
}
