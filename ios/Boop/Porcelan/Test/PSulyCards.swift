import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's top, after the owner's reference picture (2026-12-19, „ilyesmire gondoltam"): three small raised
// cards stacked on the left, each one fact with its glyph in a soft circle, a short word and a big number; the figure
// large on the right, behind them; under them one wide card that says in a sentence how it goes. Each card opens
// what lies behind it: today's weight the week page, the pace the 12 weeks, body fat the body drawer, the sentence
// the Rutin.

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
        let last = s.logs.max { $0.date < $1.date }
        let word = last.map { $0.date == today ? "Mai súly" : "Mérés, \(sulyShortDate($0.date))" } ?? "Mai súly"
        let spoken = last.map { "\(word): \(sulyKg($0.kg)) kilogramm" } ?? "Még nincs mérésed"
        return PSulyStatCard(symbol: "scalemass.fill", hue: hue, word: word,
                             value: last.map { sulyKg($0.kg) } ?? "–", unit: last == nil ? nil : "kg",
                             spoken: spoken + ". Megnyitja a heti súlyt és kalóriát.", action: openWeek)
    }

    private func paceCard(_ s: SulySnapshot) -> some View {
        let rate = s.trend?.last4wRateKgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let color: Color = rate.map { r in
            switch weightVerdict(course: course, kgPerWeek: r) { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink }
        } ?? PC.ink
        let value = rate.map { ($0 < -0.05 ? "−" : ($0 > 0.05 ? "+" : "")) + sulyKg(abs($0)) } ?? "–"
        let plan = s.season?.weight.kgPerWeek
        let spoken = [rate.map { "Heti tempó: \(sulyKg(abs($0))) kilogramm \($0 > 0 ? "hízás" : "fogyás")" } ?? "Heti tempó: kevés még a mérés",
                      plan.map { "a terv heti \(sulyKg(abs($0))) kilogramm" }, PSulyText.direction(rate),
                      "Megnyitja a 12 hetes görbét."].compactMap { $0 }.joined(separator: ". ")
        return PSulyStatCard(symbol: "chart.line.downtrend.xyaxis", hue: hue, word: "Heti tempó", value: value,
                             unit: rate == nil ? nil : "kg/hét", valueColor: color, spoken: spoken, action: openCurve)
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
struct PSulyStatCard: View {
    let symbol: String
    let hue: PCHue
    let word: String
    let value: String
    let unit: String?
    var valueColor: Color = PC.ink
    let spoken: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PCTile(padding: 20) {
                HStack(alignment: .top, spacing: 12) {
                    PCGlyphSeat(symbol, hue: hue, size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word).font(PText.small).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.8)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(value).font(PCFont.number(34, .semibold, relativeTo: .largeTitle)).foregroundStyle(valueColor)
                            if let unit { Text(unit).font(PText.quiet).foregroundStyle(PC.ink3) }
                        }
                        .lineLimit(1).minimumScaleFactor(0.6)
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

// MARK: - The sentence under the cards

/// The wide card under the top: a check (or a warning) in its circle and one sentence: the server's verdict with how
/// far the goal is („Pályán vagy a súlycélhoz. 7 hét a 82 kg-os célodig."). Opens the Rutin, where the goal is set;
/// without a Rutin door it is a plain card.
struct PSulyStatus: View {
    let s: SulySnapshot
    let head: SulyHead
    let hue: PCHue
    let store: SulyStore
    let openEvad: () -> Void

    var body: some View {
        let canOpen = s.season != nil && !HiddenAreas.isHidden(HiddenArea.evad)
        let goal = goalLine
        Group {
            if canOpen {
                Button(action: openEvad) { card(goal: goal, chevron: true) }.buttonStyle(PCPress())
            } else {
                card(goal: goal, chevron: false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([head.headline, goal, canOpen ? "Megnyitja a Rutint, ahol a célt állítod." : nil]
            .compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(canOpen ? .isButton : [])
    }

    private func card(goal: String?, chevron: Bool) -> some View {
        PCTile(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    PCGlyphSeat(glyph.0, hue: glyph.1, size: 44)
                    (Text(head.headline + (goal == nil ? "" : ". ")).foregroundStyle(PC.ink)
                     + Text(goal ?? "").foregroundStyle(PC.ink2))
                        .font(PText.row).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if chevron {
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3)
                    }
                }
                PSulyAgeLine(store: store)
            }
        }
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

    /// „7 hét a 82 kg-os célodig" · „A sáv 81–83 kg" · „Ezen a tempón nem közelítesz a 82 kg-hoz" · „A célt a Rutinban
    /// állítod".
    private var goalLine: String? {
        guard let season = s.season else { return "A célt a Rutinban állítod" }
        let trend = s.trend?.latestTrendKg ?? season.weight.trendKg
        if SulyCourse(trajectory: season.head.trajectory) == .maintain {
            return (season.weight.band ?? season.pillars.weight.band).map { "A sáv \(sulyKg($0.lowKg))–\(sulyKg($0.highKg)) kg" }
        }
        guard let target = season.weight.targetKg, trend != nil else { return nil }
        // the same weeks as the timeline under Atlas's words
        if let line = PSulyGoalTime.line(s, today: sulyTodayString(sulyCalendar()), calendar: sulyCalendar()) {
            return "\(line.weeks) hét a \(sulyKg(target)) kg-os célodig"
        }
        return "Ezen a tempón nem közelítesz a \(sulyKg(target)) kg-hoz"
    }
}

// MARK: - Atlas's words with the weeks to the goal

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

/// Atlas's words about the weight in a raised card: the whole sentence the server's status gives („A trended heti
/// 0,3 kg-ot megy lefelé, a terv 0,4. Így január 30. körül éred el a 82 kg-ot."), and under it the weeks to that goal.
/// Tapping it opens the chat (it replaces the „Kérdezd Atlast" button).
struct PSulyAtlasBubble: View {
    let s: SulySnapshot
    let head: SulyHead
    let hue: PCHue
    let ask: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        let line = PSulyGoalTime.line(s, today: sulyTodayString(calendar), calendar: calendar)
        Button(action: ask) {
            PCTile(padding: 20) {
                VStack(alignment: .leading, spacing: 20) {
                    Text(head.sentence.isEmpty ? head.headline : head.sentence)
                        .font(PText.row).foregroundStyle(PC.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let line { PSulyGoalTimeline(line: line, hue: hue) }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas: " + (head.sentence.isEmpty ? head.headline : head.sentence)
                            + (line.map { " " + PSulyGoalTimeline.spoken($0) } ?? ""))
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal.")
        .accessibilityAddTraits(.isButton)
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
                let n = max(line.weeks, 1)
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
