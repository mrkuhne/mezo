import SwiftUI
import BoopCore
import BoopDesign

// The Alvás page's two doors (row 24b, `mezo-r36n9.421.16`; owner 2026-12-19: the same shape as the Súly page).
// The deep sleep's week in a drawer — the bars, the three numbers, what moved it (the old Hét tab) — and the nights
// week by week on a page (the old Előzmények tab, now reaching back over the nights the phone keeps).

// MARK: - Mélyalvás · 7 nap

struct PAlvasDeepSheet: View {
    let brief: Brief
    let ask: () -> Void
    @Environment(\.dismiss) private var dismiss
    private var hue: PCHue { PAlvasPage.hue }

    var body: some View {
        let values = brief.day.deepSleepWeek
        PCSheetPage("Mélyalvás · 7 nap", onClose: { dismiss() }) {
            if let w = weekSeries(values) {
                if let n = PAlvasPage.weekNumbers(values) {
                    PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
                        PStatRow {
                            HStack(alignment: .lastTextBaseline, spacing: 4) {
                                PCStat("ma", value: n.today.map { "\($0)" } ?? "–", unit: "p", hue: hue, size: 26)
                                if let t = n.today, t != n.average {
                                    PCSymbol(t > n.average ? "arrow.up.right" : "arrow.down.right").font(.caption.weight(.bold))
                                        .foregroundStyle(t > n.average ? PC.better : PC.worse)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            PCStat("heti átlag", value: "\(n.average)", unit: "p", size: 26).frame(maxWidth: .infinity, alignment: .leading)
                            PCStat("a hét legjobbja", value: "\(n.best)", unit: "p", size: 26).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(PAlvasPage.weekSpoken(values))
                }
                PCWell(padding: 16, radius: PC.tileRadius) {
                    PCWeekBars(values: w.values, labels: weekLabels(endingOn: brief.date, count: w.values.count),
                               hue: hue, average: w.average, valueText: { "\(Int($0.rounded()))" })
                        .frame(height: 190).pChartTextCap()
                }
                .accessibilityHidden(true)
            } else {
                PSulyQuiet(text: DrillText.noWeek)
            }
            if !brief.day.observations.isEmpty {
                VStack(alignment: .leading, spacing: PC.gap) {
                    PCGroupHead("Ami hatott rá")
                    // the findings as cards to swipe (owner 2026-12-19: lists become cards)
                    PCCarousel(items: brief.day.observations.enumerated().map { PAlvasFinding(id: $0.offset, o: $0.element) },
                               pageWidthFraction: 0.82) { f in
                        let p = observationParts(f.o)
                        PCTile(padding: 20) {
                            VStack(alignment: .leading, spacing: 12) {
                                PCGlyphSeat("sparkles", hue: hue, size: 40)
                                (Text(p.lead) + Text(f.o.bold).fontWeight(.semibold).foregroundColor(PC.ink) + Text(p.tail))
                                    .font(PText.row).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            PSulyAsk(title: "Kérdezd Atlast, mitől alszol jobban") { dismiss(); ask() }
        }
        .environment(\.pcSkin, .test)
    }
}

/// One finding of „Ami hatott rá", numbered for the carousel.
struct PAlvasFinding: Identifiable {
    let id: Int
    let o: Brief.Observation
}

// MARK: - Pure: the nights by week (tested in `PSulyAlvasTests`)

struct PAlvasNight: Equatable, Identifiable, Sendable {
    let date: String, weekday: String, short: String
    let minutes: Int?
    let deep: Int?
    let isToday: Bool
    var id: String { date }
}

struct PAlvasWeek: Equatable, Identifiable, Sendable {
    let start: String, index: Int, title: String, range: String
    let nights: [PAlvasNight]   // Monday first, up to today
    var id: String { start }
    var average: Int? {
        let m = nights.compactMap(\.minutes).filter { $0 > 0 }
        return m.isEmpty ? nil : Int((Double(m.reduce(0, +)) / Double(m.count)).rounded())
    }
    var best: PAlvasNight? { nights.filter { ($0.minutes ?? 0) > 0 }.max { ($0.minutes ?? 0) < ($1.minutes ?? 0) } }
}

enum PAlvasHistoryBuild {
    /// The weeks the phone's nights reach (at least this one), this week first. `deep` is the brief's last seven
    /// days of deep sleep, ending on `today`.
    /// `lastNight`: the brief's own length of last night, so today's row says what the night card says.
    static func weeks(nights: [NightMinutes], deep: [Int?], today: String, lastNight: Int? = nil, calendar: Calendar) -> [PAlvasWeek] {
        var byDate = Dictionary(nights.map { ($0.date, $0.minutes) }, uniquingKeysWith: { a, _ in a })
        if let lastNight, lastNight > 0 { byDate[today] = lastNight }
        var deepBy: [String: Int] = [:]
        for (k, v) in deep.enumerated() {
            if let v { deepBy[PSulyWeekBuild.add(k - (deep.count - 1), to: today, calendar: calendar)] = v }
        }
        let oldest = nights.map(\.date).min() ?? today
        let starts = PSulyWeekBuild.weekStarts(today: today, calendar: calendar, count: 12)
        let reach = starts.filter { PSulyWeekBuild.add(6, to: $0, calendar: calendar) >= oldest }
        return (reach.isEmpty ? Array(starts.prefix(1)) : reach).enumerated().map { i, start in
            let ns: [PAlvasNight] = (0..<7).compactMap { k in
                let d = PSulyWeekBuild.add(k, to: start, calendar: calendar)
                guard d <= today else { return nil }
                return PAlvasNight(date: d, weekday: PSulyWeekBuild.weekdays[k], short: PSulyWeekBuild.shortDays[k],
                                   minutes: byDate[d].flatMap { $0 > 0 ? $0 : nil }, deep: deepBy[d], isToday: d == today)
            }
            return PAlvasWeek(start: start, index: i, title: PSulyWeekBuild.title(index: i, start: start, calendar: calendar),
                              range: PSulyWeekBuild.range(start: start, calendar: calendar), nights: ns)
        }
    }

    static func spoken(_ n: PAlvasNight) -> String {
        ["\(n.weekday)\(n.isToday ? ", ma" : ""), \(sulyShortDate(n.date))",
         n.minutes.map { "\(hoursMinutes($0)) alvás" } ?? "nincs alvásadat",
         n.deep.map { "\($0) perc mély alvás" }].compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - Előzmények

struct PAlvasHistoryPage: View {
    let brief: Brief
    let onBack: () -> Void

    @Environment(VitalsStore.self) private var vitals: VitalsStore?
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openBell) private var openBell
    @Environment(CsengoModel.self) private var csengo: CsengoModel?
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var index = 0
    private let calendar = sulyCalendar()
    private var hue: PCHue { PAlvasPage.hue }

    var body: some View {
        // the brief's day, as the night sheet and the old room: a cached brief from yesterday keeps its night on its day
        let today = brief.date.count == 10 ? brief.date : sulyTodayString(calendar)
        let weeks = PAlvasHistoryBuild.weeks(nights: vitals?.nights ?? [], deep: brief.day.deepSleepWeek, today: today,
                                             lastNight: brief.day.sleep?.totalMin, calendar: calendar)
        PCPage(tab: .test, lean: .cool) {
            HStack(spacing: 8) {
                // the Súly page's head: back, then the bell and the settings (no wordmark on a subpage)
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onBack)
                Spacer(minLength: 8)
                PCBellButton(count: csengo?.count ?? 0) { openBell() }
                PCRoundButton("gearshape", label: "Beállítások", size: 40, weight: .regular) { openAccount() }
            }
            .frame(height: 48)
        } content: {
            PWeekPager(count: weeks.count, index: $index, title: { i in (weeks[i].title, i <= 1 ? weeks[i].range : nil) }) { i in
                VStack(spacing: PC.gap * 2) {
                    // the nights as rows only, each with its own bar (owner 2026-12-19 chose rows over a chart on
                    // the Súly week page; the same here)
                    summary(weeks[i])
                    rows(weeks[i])
                }
            }
        }
        .task { await vitals?.load() }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func summary(_ w: PAlvasWeek) -> some View {
        let slept = w.nights.filter { ($0.minutes ?? 0) > 0 }.count
        return PCWell(padding: 20, radius: PC.tileRadius, tint: hue, lead: true) {
            // at the accessibility sizes the best night goes under the average, so neither breaks
            let big = dynamicType.isAccessibilitySize
            let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))
            layout {
                // the value with its word beside it, as the Súly week's „84,3 kg átlag" (no caption over a value)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(w.average.map { hoursMinutes($0) } ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(w.average == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                    if w.average != nil { Text("átlag").font(PText.strong).foregroundStyle(PC.ink3).fixedSize() }
                }
                if !big { Spacer(minLength: 8) }
                VStack(alignment: big ? .leading : .trailing, spacing: 4) {
                    if let b = w.best, let m = b.minutes {
                        Text("a hét legjobbja").font(PText.label).foregroundStyle(PC.ink3)
                        Text("\(b.weekday) · \(hoursMinutes(m))").font(PText.strong).foregroundStyle(PC.ink)
                    }
                    Text("\(slept) éjszaka adattal").font(PText.small).foregroundStyle(PC.ink3)
                }
                .lineLimit(big ? nil : 1).minimumScaleFactor(big ? 1 : 0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((w.average.map { "Átlag alvás \(hoursMinutes($0))" } ?? "Ezen a héten nincs alvásadat")
                            + (w.best.flatMap { b in b.minutes.map { ", a hét legjobbja \(b.weekday), \(hoursMinutes($0))" } } ?? "")
                            + ", \(slept) éjszaka adattal")
    }

    /// The nights as cards to swipe, the latest first (owner 2026-12-19: lists become cards).
    @ViewBuilder private func rows(_ w: PAlvasWeek) -> some View {
        let top = max(w.nights.compactMap(\.minutes).max() ?? 1, 1)
        if w.nights.isEmpty {
            PSulyQuiet(text: "Ez a hét még nem kezdődött el.")
        } else {
            PCCarousel(items: Array(w.nights.reversed()), pageWidthFraction: 0.7) { n in
                PCTile(padding: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text((n.isToday ? "Ma, " : "\(n.weekday), ") + sulyShortDate(n.date)).font(PText.strong).foregroundStyle(PC.ink2)
                        Text(n.minutes.map { hoursMinutes($0) } ?? "–").font(PCFont.number(34, .semibold, relativeTo: .largeTitle))
                            .foregroundStyle(n.minutes == nil ? PC.ink3 : PC.ink).lineLimit(1).minimumScaleFactor(0.7)
                        PCBar(fraction: Double(n.minutes ?? 0) / Double(top), hue: hue, height: 8)
                        HStack(spacing: 6) {
                            PCSymbol("moon.fill").font(.footnote).foregroundStyle(hue.text)
                            Text(n.deep.map { "\($0) perc mély alvás" } ?? "nincs szakaszadat").font(PText.small).foregroundStyle(PC.ink2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PAlvasHistoryBuild.spoken(n))
            }
        }
    }
}
