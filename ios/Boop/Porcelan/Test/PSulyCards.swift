import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's top, after the owner's reference picture (2026-12-19, „ilyesmire gondoltam"): three small raised
// cards stacked on the left, each one fact with its glyph in a soft circle, a short word and a big number; the figure
// large on the right, behind them; under them one card that says how it goes and why. Each card opens what lies
// behind it: today's weight the week page, the pace the 12 weeks, body fat the body drawer, the verdict the chat.

// MARK: - The top: three cards beside the figure

struct PSulyTop: View {
    let s: SulySnapshot?
    let head: SulyHead
    let hue: PCHue
    var openWeek: () -> Void = {}
    var openCurve: () -> Void = {}
    var openBody: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize
    private let calendar = sulyCalendar()

    var body: some View {
        let figure = !typeSize.isAccessibilitySize
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 16) {
                if let s {
                    todayCard(s); paceCard(s); fatCard(s)
                } else {
                    waiting
                }
            }
            .frame(maxWidth: figure ? 204 : .infinity)
            if figure { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            if figure {
                PCHeadFigure("merleg", height: 372, maxWidth: 230, melts: true)
                    .offset(x: 18, y: 8)
            }
        }
    }

    // MARK: The cards

    private func todayCard(_ s: SulySnapshot) -> some View {
        let today = sulyTodayString(calendar)
        // the latest weigh-in: the last of the newest day (the old room's `sulyToday`, the week page's day card)
        let last = s.logs.enumerated().max { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }?.element
        let word = last.map { $0.date == today ? "Mai súly" : "Mérés, \(sulyShortDate($0.date))" } ?? "Mai súly"
        let spoken = last.map { "\(word): \(sulyKg($0.kg)) kilogramm" } ?? "Még nincs mérésed"
        return PSulyStatCard(symbol: "scalemass.fill", hue: hue, word: word,
                             value: last.map { sulyKg($0.kg) } ?? "–", unit: last == nil ? nil : "kg",
                             spoken: spoken + ". Megnyitja a heti súlyt és kalóriát.", action: openWeek)
    }

    private func paceCard(_ s: SulySnapshot) -> some View {
        let rate = PSulyPace.rate(s)
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let color: Color = rate.map { r in
            switch weightVerdict(course: course, kgPerWeek: r) { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink }
        } ?? PC.ink
        let value = rate.map { ($0 < -0.05 ? "−" : ($0 > 0.05 ? "+" : "")) + sulyKg(abs($0)) } ?? "–"
        let plan = s.season?.weight.kgPerWeek
        // no pace yet and fewer than the two weigh-in days a slope needs: the count takes the number's place
        let wait = PSulyPace.wait(s)
        let waitSentence = "Két mérésből már látom a heti tempót."
        let spoken = [rate.map { "Heti tempó: \(sulyKg(abs($0))) kilogramm \($0 > 0 ? "hízás" : "fogyás")" }
                        ?? wait.map { PCWaitWords.spoken(title: "Heti tempó", state: .init($0), sentence: waitSentence) }
                        ?? "Heti tempó: kevés még a mérés",
                      plan.map { "a terv heti \(sulyKg(abs($0))) kilogramm" }, PSulyText.direction(rate),
                      "Megnyitja a 12 hetes görbét."].compactMap { $0 }.joined(separator: ". ")
        return PSulyStatCard(symbol: "chart.line.downtrend.xyaxis", hue: hue, word: "Heti tempó", value: value,
                             unit: rate == nil ? nil : "kg/hét", valueColor: color, spoken: spoken, wait: wait,
                             waitSentence: waitSentence, action: openCurve)
    }

    private func fatCard(_ s: SulySnapshot) -> some View {
        let fat = sulyLatest(s.fatPct, now: Date()), lean = sulyLatest(s.leanKg, now: Date())
        let spoken = "Testzsír: " + (fat.map { "\(sulyKg($0)) százalék" } ?? "nincs friss mérés")
            + (lean.map { ", izomtömeg \(sulyKg($0)) kilogramm" } ?? "") + ". Megnyitja a testösszetételt."
        return PSulyStatCard(symbol: "figure.arms.open", hue: hue, word: "Testzsír", value: fat.map(sulyKg) ?? "–",
                             unit: fat == nil ? nil : "%", spoken: spoken, action: openBody)
    }

    private var waiting: some View {
        PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
            VStack(alignment: .leading, spacing: 6) {
                Text(head.headline).font(PText.title).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if !head.sentence.isEmpty {
                    Text(head.sentence).font(PText.quiet).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        }
    }
}

/// One small raised card of the top: the glyph in its soft circle on the left; beside it a short word and the big number
/// with its unit on the same line. One font family (Outfit), one fact, nothing under the number.
/// The weekly pace's number and its wait (mezo-r36n9.526). The server answers a zero pace marked `none` while a
/// slope cannot be drawn, so `none` is "no pace", never „0,0".
enum PSulyPace {
    static let daysNeeded = 2

    static func rate(_ s: SulySnapshot) -> Double? {
        s.trend.flatMap { $0.dataSufficiency == "none" ? nil : $0.last4wRateKgPerWeek }
    }

    /// The weigh-in days there are of the two a slope needs; nil once there is a pace or the days are there.
    static func wait(_ s: SulySnapshot) -> WaitProgress? {
        let days = Set(s.logs.map(\.date)).count
        return rate(s) == nil && days < daysNeeded ? .collecting(have: days, need: daysNeeded, .measurement) : nil
    }
}

struct PSulyStatCard: View {
    let symbol: String
    let hue: PCHue
    let word: String
    let value: String
    let unit: String?
    var valueColor: Color = PC.ink
    let spoken: String
    /// While the value is not ready: what there is of what it needs, drawn in the value's place (mezo-r36n9.526).
    var wait: WaitProgress? = nil
    var waitSentence: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PCTile(padding: 20) {
                HStack(alignment: .top, spacing: 12) {
                    PCGlyphSeat(symbol, hue: hue, size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word).font(PText.small).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        if let wait {
                            PCWaitLine(wait, sentence: waitSentence, hue: hue, stacked: true).padding(.top, 4)
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(value).font(PCFont.number(34, .semibold, relativeTo: .largeTitle)).foregroundStyle(valueColor)
                                if let unit { Text(unit).font(PText.quiet).foregroundStyle(PC.ink3) }
                            }
                            .lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - How it goes, in one card

/// The one card under the top (owner 2026-12-19: „egy kártya"): the verdict with its check (or warning) as the title,
/// Atlas's whole sentence from the server's status under it („A trended heti 0,3 kg-ot megy lefelé, a terv 0,4. Így
/// január 30. körül éred el a 82 kg-ot."), and the weeks to that goal as one bar. Tapping it opens the chat (it replaces
/// the „Kérdezd Atlast" button); the Rutin opens from the 12 weeks' drawer.
struct PSulyStatus: View {
    let s: SulySnapshot
    let head: SulyHead
    let hue: PCHue
    let store: SulyStore
    let ask: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        let line = PSulyGoalTime.line(s, today: sulyTodayString(calendar), calendar: calendar)
        Button(action: ask) {
            PCTile(padding: 20) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .center, spacing: 14) {
                        PCGlyphSeat(glyph.0, hue: glyph.1, size: 44)
                        Text(head.headline).font(PText.title).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !head.sentence.isEmpty {
                        Text(head.sentence).font(PText.row).foregroundStyle(PC.ink2).lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let line {
                        PSulyGoalTimeline(line: line, hue: hue).padding(.top, 4)
                    } else if let band = bandLine {
                        Text(band).font(PText.strong).foregroundStyle(hue.text)
                    } else if let goal = goalLine {
                        Text(goal).font(PText.strong).foregroundStyle(hue.text)
                    }
                    PSulyAgeLine(store: store)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([head.headline, head.sentence.isEmpty ? nil : head.sentence,
                             line.map(PSulyGoalTimeline.spoken), bandLine, line == nil ? goalLine : nil,
                             store.offline ? store.ageText.map { "Nincs net, a \($0) elmentett adatot látod" } : nil]
            .compactMap { $0?.trimmingCharacters(in: CharacterSet(charactersIn: ". ")) }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal.")
        .accessibilityAddTraits(.isButton)
    }

    /// Check when the pace goes the goal's way, a warning when it goes the other way, a quiet dash otherwise.
    private var glyph: (String, PCHue) {
        guard let rate = s.trend?.last4wRateKgPerWeek, s.season != nil else { return ("minus", .neutral) }
        switch weightVerdict(course: SulyCourse(trajectory: s.season?.head.trajectory), kgPerWeek: rate) {
        case .better: return ("checkmark", hue)
        case .worse: return ("exclamationmark", .load)
        case .neutral: return ("minus", .neutral)
        }
    }

    /// Holding a weight: the band in place of the bar („A sáv 81,0–83,0 kg").
    /// The goal while the weeks' bar cannot show it (the trend stands or goes the other way), as the old goal row said
    /// it: „A cél 82,0 kg · január 30.".
    private var goalLine: String? {
        guard let season = s.season, SulyCourse(trajectory: season.head.trajectory) != .maintain,
              let target = season.weight.targetKg else { return nil }
        return "A cél \(sulyKg(target)) kg" + (sulyDateText(season.pillars.weight.targetDate).map { " · \($0)" } ?? "")
    }

    private var bandLine: String? {
        guard let season = s.season, SulyCourse(trajectory: season.head.trajectory) == .maintain,
              let band = season.weight.band ?? season.pillars.weight.band else { return nil }
        return "A sáv \(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kg"
    }
}

// MARK: - The weeks to the goal

/// The weeks from today to the goal, one story for the whole page: to the date the Rutin set for it (the date Atlas's
/// sentence names) while that is still ahead, otherwise to the day this pace arrives. Only while the trend moves
/// towards the goal. Pure; tested.
enum PSulyGoalTime {
    struct Line: Equatable {
        let weeks: Int
        /// The goal's day („yyyy-MM-dd").
        let date: String
        let targetKg: Double
    }

    static func line(today: String, paceWeeks: Int, target: String?, targetKg: Double, calendar: Calendar) -> Line {
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: today) else { return Line(weeks: paceWeeks, date: today, targetKg: targetKg) }
        if let target, let t = f.date(from: target),
           let days = calendar.dateComponents([.day], from: start, to: t).day, days > 0 {
            return Line(weeks: max(1, Int((Double(days) / 7).rounded(.up))), date: target, targetKg: targetKg)
        }
        let pace = calendar.date(byAdding: .day, value: paceWeeks * 7, to: start).map(f.string(from:)) ?? today
        return Line(weeks: paceWeeks, date: pace, targetKg: targetKg)
    }

    /// The line for a cut or a bulk whose trend moves towards its goal; nil while holding, without a Rutin or a goal,
    /// or when the pace goes the other way.
    static func line(_ s: SulySnapshot, today: String, calendar: Calendar) -> Line? {
        guard let season = s.season, SulyCourse(trajectory: season.head.trajectory) != .maintain,
              let target = season.weight.targetKg, let trend = s.trend?.latestTrendKg ?? season.weight.trendKg,
              let weeks = PSulyText.weeksLeft(left: trend - target, rate: s.trend?.last4wRateKgPerWeek ?? 0) else { return nil }
        return line(today: today, paceWeeks: weeks, target: season.pillars.weight.targetDate, targetKg: target, calendar: calendar)
    }
}

/// Today → the goal as one bar cut into weeks, one piece per week, all in the page's hue (deepening towards the goal).
/// „ma" under its start, the goal's day and weight under its end; nothing else on it.
struct PSulyGoalTimeline: View {
    let line: PSulyGoalTime.Line
    let hue: PCHue

    var body: some View {
        VStack(spacing: 8) {
            Canvas { ctx, size in
                // past a year of weeks the pieces would be thinner than a hairline: one plain bar then
                let n = line.weeks > 52 ? 1 : max(line.weeks, 1)
                let gap: CGFloat = n > 20 ? 1.5 : 4
                let w = (size.width - gap * CGFloat(n - 1)) / CGFloat(n)
                for k in 0..<n {
                    let rect = CGRect(x: CGFloat(k) * (w + gap), y: 0, width: w, height: size.height)
                    let depth = 0.3 + 0.7 * Double(k + 1) / Double(n)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(size.height / 2, w / 2)), with: .color(hue.strong.opacity(depth)))
                }
            }
            .frame(height: 12)
            HStack(alignment: .firstTextBaseline) {
                Text("ma").font(PText.small).foregroundStyle(PC.ink2)
                Spacer(minLength: 8)
                Text("\(sulyShortDate(line.date)) · \(sulyKg(line.targetKg)) kg").font(PText.label).foregroundStyle(hue.text)
            }
        }
        .accessibilityHidden(true)
    }

    static func spoken(_ line: PSulyGoalTime.Line) -> String {
        "\(line.weeks) hét a célig: \(sulyDateText(line.date) ?? sulyShortDate(line.date)), \(sulyKg(line.targetKg)) kilogramm."
    }
}
