import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's blocks in Porcelán (row 24, `mezo-r36n9.421.16`). Owner, 2026-12-19: one calm page, no inner tabs
// („nagyon sok a bloat info … ezeket inkább szépen el kéne szórni az oldalon"): the trend, the goal's road, and three
// doors — the week page, the 12 weeks, the body. The same store and builders as the old room; values and direction
// are drawn, the words that left the screen are spoken.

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


// MARK: - The trend

/// The lead card, alone with two numbers: the smoothed weight, and how fast it moves against the plan.
struct PSulyTrendCard: View {
    let s: SulySnapshot
    let store: SulyStore
    let hue: PCHue

    var body: some View {
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let plan = PSulyText.planned(rate: rate, plan: s.season?.weight.kgPerWeek)
        let spoken = ["A trended", trend.map { "\(sulyKg($0)) kilogramm" } ?? "még nincs",
                      rate.map { "heti \(sulyKg(abs($0))) kilogramm \($0 > 0 ? "hízás" : "fogyás")" }, plan,
                      PSulyText.direction(rate), store.ageText.map { "a \($0) elmentett adat, nincs net" }]
            .compactMap { $0 }.joined(separator: ". ")
        PCWell(padding: 22, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("trend").font(PCFont.label).foregroundStyle(hue.text)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(trend.map(sulyKg) ?? "–").font(PCFont.number(52, .semibold, relativeTo: .largeTitle))
                                .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                            if trend != nil { Text("kg").font(.system(.title3, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3) }
                        }
                    }
                    Spacer(minLength: 8)
                    if let rate {
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("heti tempó").font(PCFont.label).foregroundStyle(PC.ink3)
                            HStack(spacing: 4) {
                                PCSymbol(rate > 0.05 ? "arrow.up.right" : (rate < -0.05 ? "arrow.down.right" : "arrow.right"))
                                    .font(.headline.weight(.bold))
                                Text(sulyKg(abs(rate))).font(PCFont.number(26, .semibold, relativeTo: .title2))
                                Text("kg").font(PCFont.footnote)
                            }
                            .foregroundStyle(verdictColor(weightVerdict(course: course, kgPerWeek: rate)))
                            if let plan { Text(plan).font(PCFont.footnote).foregroundStyle(PC.ink3) }
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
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
}

// MARK: - The goal's road

/// The goal on its own: where he started, where he is, where he goes (or the band he holds), then what is done, what
/// is left and how many weeks at this pace. No Rutin: the weigh-in count and where the goal is set.
struct PSulyGoal: View {
    let s: SulySnapshot
    let hue: PCHue
    let openEvad: () -> Void

    var body: some View {
        let evadShown = !HiddenAreas.isHidden(HiddenArea.evad)
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead("A cél", door: evadShown ? "Rutin" : nil, onDoor: evadShown ? openEvad : nil)
            if let season = s.season {
                road(season)
            } else {
                PCWell(padding: 18, radius: PC.tileRadius) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !s.logs.isEmpty {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("\(s.logs.count)").font(PCFont.number(28, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                                Text("mérés eddig").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                            }
                        }
                        Text("Nincs Rutinod, így nincs mihez mérnem az ütemet. A célt a Rutinban állítod.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private func road(_ season: EvadOverview) -> some View {
        let course = SulyCourse(trajectory: season.head.trajectory)
        let trend = s.trend?.latestTrendKg ?? season.weight.trendKg
        let band = season.weight.band ?? season.pillars.weight.band
        let date = sulyDateText(season.pillars.weight.targetDate)
        PCWell(padding: 20, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 18) {
                if course == .maintain, let band, let trend {
                    PCGoalRoad(.band(low: band.lowKg, high: band.highKg, now: trend), hue: hue,
                               startLabel: "tartás", endLabel: "\(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kg")
                    Text(trend < band.lowKg ? "A sáv alatt vagy." : (trend > band.highKg ? "A sáv fölött vagy." : "A sávban vagy."))
                        .font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                } else if let target = season.weight.targetKg, let trend, let start = season.weight.series.first?.kg {
                    PCGoalRoad(.toward(start: start, now: trend, target: target), hue: hue,
                               startLabel: "indulás \(sulyKg(start)) kg",
                               endLabel: "cél \(sulyKg(target)) kg" + (date.map { " · \($0)" } ?? ""))
                    let done = start - trend, left = trend - target
                    let weeks = PSulyText.weeksLeft(left: left, rate: s.trend?.last4wRateKgPerWeek ?? 0)
                    HStack(alignment: .top, spacing: 8) {
                        PCStat(done < 0 ? "eddig feljött" : "eddig lement", value: sulyKg(abs(done)), unit: "kg", hue: hue, size: 24)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        PCStat("van még hátra", value: sulyKg(abs(left)), unit: "kg", size: 24)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        PCStat("ezen az ütemen", value: weeks.map { "\($0)" } ?? "–", unit: "hét", size: 24)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text(season.head.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(season, course: course, trend: trend, band: band, date: date))
    }

    private func spoken(_ season: EvadOverview, course: SulyCourse, trend: Double?, band: EvadBand?, date: String?) -> String {
        if course == .maintain, let band {
            return "A cél: tartás \(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kilogramm között" + (trend.map { ", most \(sulyKg($0))" } ?? "")
        }
        guard let t = season.weight.targetKg else { return season.head.title }
        var out = "A cél \(sulyKg(t)) kilogramm" + (date.map { ", \($0)" } ?? "")
        if let trend, let start = season.weight.series.first?.kg {
            out += ". \(sulyKg(start)) kilóról indultál, most \(sulyKg(trend)), van még \(sulyKg(abs(trend - t))) kiló"
            if let w = PSulyText.weeksLeft(left: trend - t, rate: s.trend?.last4wRateKgPerWeek ?? 0) { out += ", ezen az ütemen \(w) hét" }
        }
        return out
    }
}

// MARK: - The doors

/// The three doors under the goal: the week (with its seven days as dots), the 12 weeks (a small line of the trend)
/// and the body (the fat % if the scale sent one). Raised because they open.
struct PSulyDoors: View {
    let s: SulySnapshot
    let hue: PCHue
    let openWeek: () -> Void
    let openCurve: () -> Void
    let openBody: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private let calendar = sulyCalendar()

    var body: some View {
        VStack(spacing: PC.gap) {
            weekDoor
            if typeSize.isAccessibilitySize {
                curveDoor; bodyDoor
            } else {
                HStack(alignment: .top, spacing: PC.gap) { curveDoor; bodyDoor }
            }
        }
    }

    private var weekDoor: some View {
        let today = sulyTodayString(calendar)
        let week = sulyThisWeek(s.logs, today: today, calendar: calendar)
        let todays = sulyToday(s.logs, today: today)
        let line = todays.map { "Ma \(sulyKg($0.kg)) kg" } ?? (week.isEmpty ? "A héten még nem mértél" : "Ma még nem mértél")
        let start = PSulyWeekBuild.weekStarts(today: today, calendar: calendar, count: 1).first ?? today
        let weighed = (0..<7).map { k -> (Bool, Bool, Bool) in
            let d = PSulyWeekBuild.add(k, to: start, calendar: calendar)
            return (s.logs.contains { $0.date == d }, d == today, d > today)
        }
        return Button(action: openWeek) {
            PCTile {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("A hét").font(PCFont.tile).foregroundStyle(PC.ink)
                        Spacer(minLength: 8)
                        Text("súly · kalória").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { k in
                            let (on, isToday, future) = weighed[k]
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(on ? hue.strong : PC.shade(future ? 0.04 : 0.09)).frame(width: 18, height: 18)
                                    if isToday { Circle().stroke(hue.strong, lineWidth: 2).frame(width: 26, height: 26) }
                                }
                                .frame(height: 26)
                                Text(PSulyWeekBuild.shortDays[k]).font(isToday ? PCFont.label : PCFont.footnote)
                                    .foregroundStyle(isToday ? PC.ink : PC.ink3).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    Text(line + " · \(week.count) mérés a héten").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A hét: \(line), \(week.count) mérés a héten. Megnyitja a heti súlyt és kalóriát.")
        .accessibilityAddTraits(.isButton)
    }

    private var curveDoor: some View {
        let pts = PSulyCurveBuild.trend(s.trend, today: sulyTodayString(calendar), calendar: calendar)
        let first = pts.first?.kg, last = pts.last?.kg
        return Button(action: openCurve) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("12 hét").font(PCFont.tile).foregroundStyle(PC.ink)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    if pts.count >= 2 {
                        PCSpark(values: pts.map { Optional($0.kg) }, hue: hue).frame(height: 54)
                    } else {
                        Color.clear.frame(height: 54)
                    }
                    Text(first.flatMap { f in last.map { "\(sulyKg(f)) → \(sulyKg($0)) kg" } } ?? "Kevés még a mérés")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("12 hét: " + (first.flatMap { f in last.map { "\(sulyKg(f)) kilóról \(sulyKg($0)) kilóra" } } ?? "kevés még a mérés")
                            + ". Megnyitja a 12 hetes görbét.")
        .accessibilityAddTraits(.isButton)
    }

    private var bodyDoor: some View {
        let fat = sulyLatest(s.fatPct, now: Date()), lean = sulyLatest(s.leanKg, now: Date())
        return Button(action: openBody) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Test").font(PCFont.tile).foregroundStyle(PC.ink)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(fat.map(sulyKg) ?? "–").font(PCFont.number(34, .semibold, relativeTo: .title))
                            .foregroundStyle(fat == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                        if fat != nil { Text("%").font(PCFont.footnote).foregroundStyle(PC.ink3) }
                    }
                    .frame(height: 54, alignment: .bottom)
                    Text(fat == nil ? "nincs friss mérés" : "testzsír" + (lean.map { " · izom \(sulyKg($0)) kg" } ?? ""))
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Testösszetétel: " + (fat.map { "testzsír \(sulyKg($0)) százalék" } ?? "nincs friss mérés")
                            + (lean.map { ", izomtömeg \(sulyKg($0)) kilogramm" } ?? "") + ". Megnyitja.")
        .accessibilityAddTraits(.isButton)
    }
}
