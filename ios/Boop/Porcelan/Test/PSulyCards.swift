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
        guard let target = season.weight.targetKg, let trend else { return nil }
        if let weeks = PSulyText.weeksLeft(left: trend - target, rate: s.trend?.last4wRateKgPerWeek ?? 0) {
            return "\(weeks) hét a \(sulyKg(target)) kg-os célodig"
        }
        return "Ezen a tempón nem közelítesz a \(sulyKg(target)) kg-hoz"
    }
}

// MARK: - Atlas's words with the weeks to the goal

/// When he reaches the goal on this pace against the date the Rutin set for it, as weeks from today: the timeline
/// under Atlas's words. Pure; tested.
enum PSulyGoalTime {
    struct Line: Equatable {
        /// Weeks to the goal on this pace, and that day.
        let weeks: Int
        let paceDate: String
        /// Whole weeks to the Rutin's date, and that day; nil without a date or when it has passed.
        let targetWeeks: Int?
        let targetDate: String?
        /// The timeline's length in weeks: the later of the two.
        var span: Int { max(weeks, targetWeeks ?? 0, 1) }
        /// On time: the pace arrives no later than the Rutin's date.
        var onTime: Bool? { targetWeeks.map { weeks <= $0 } }
    }

    static func line(today: String, weeks: Int, target: String?, calendar: Calendar) -> Line {
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: today) else {
            return Line(weeks: weeks, paceDate: today, targetWeeks: nil, targetDate: nil)
        }
        let pace = calendar.date(byAdding: .day, value: weeks * 7, to: start).map(f.string(from:)) ?? today
        var tw: Int?
        if let target, let t = f.date(from: target),
           let days = calendar.dateComponents([.day], from: start, to: t).day, days > 0 {
            tw = Int((Double(days) / 7).rounded(.up))
        }
        return Line(weeks: weeks, paceDate: pace, targetWeeks: tw, targetDate: tw == nil ? nil : target)
    }

    /// The line for a cut or a bulk with a goal the trend moves towards; nil otherwise (holding, no Rutin, no goal,
    /// a pace away from the goal).
    static func line(_ s: SulySnapshot, today: String, calendar: Calendar) -> Line? {
        guard let season = s.season, SulyCourse(trajectory: season.head.trajectory) != .maintain,
              let target = season.weight.targetKg, let trend = s.trend?.latestTrendKg ?? season.weight.trendKg,
              let weeks = PSulyText.weeksLeft(left: trend - target, rate: s.trend?.last4wRateKgPerWeek ?? 0) else { return nil }
        return line(today: today, weeks: weeks, target: season.pillars.weight.targetDate, calendar: calendar)
    }
}

/// Atlas's words about the weight in a raised speech bubble beside his mark: the whole sentence the server's status gives
/// („A trended heti 0,3 kg-ot megy lefelé, a terv 0,4. Így január 30. körül éred el a 82 kg-ot."), and under it the
/// weeks to the goal. Tapping it opens the chat (it replaces the „Kérdezd Atlast" button).
struct PSulyAtlasBubble: View {
    let s: SulySnapshot
    let head: SulyHead
    let hue: PCHue
    let ask: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        let line = PSulyGoalTime.line(s, today: sulyTodayString(calendar), calendar: calendar)
        Button(action: ask) {
            HStack(alignment: .top, spacing: 10) {
                PCAtlasMark(size: 36).padding(.top, 4)
                PCTile(padding: 18) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(head.sentence.isEmpty ? head.headline : head.sentence)
                            .font(PText.row).foregroundStyle(PC.ink).lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let line { PSulyGoalTimeline(line: line, hue: hue) }
                    }
                }
                .overlay(alignment: .topLeading) { PSulyBubbleTail().offset(x: -9, y: 16) }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(line))
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal.")
        .accessibilityAddTraits(.isButton)
    }

    private func spoken(_ line: PSulyGoalTime.Line?) -> String {
        var text = "Atlas: " + (head.sentence.isEmpty ? head.headline : head.sentence)
        if let line { text += " " + PSulyGoalTimeline.spoken(line) }
        return text
    }
}

/// The bubble's small tail, pointing left from the card's edge to Atlas's mark.
private struct PSulyBubbleTail: View {
    var body: some View {
        Path { p in
            p.move(to: CGPoint(x: 10, y: 0)); p.addLine(to: CGPoint(x: 0, y: 9)); p.addLine(to: CGPoint(x: 10, y: 18))
            p.closeSubpath()
        }
        .fill(PC.tile)
        .frame(width: 10, height: 18)
        .accessibilityHidden(true)
    }
}

/// Today → the goal as a line split into weeks with small strokes: lit up to the bead where this pace arrives, the
/// Rutin's date as a tall flag stroke with its date written under it; „ma" at the start, the pace's day under the bead
/// (over the line when the two would meet).
struct PSulyGoalTimeline: View {
    let line: PSulyGoalTime.Line
    let hue: PCHue

    var body: some View {
        let span = Double(line.span)
        let pace = Double(line.weeks) / span
        let flag = line.targetWeeks.map { Double($0) / span }
        let close = flag.map { abs($0 - pace) < 0.3 } ?? false
        VStack(spacing: 4) {
            if close { mark(sulyShortDate(line.paceDate), at: pace, color: hue.text, bold: false) }
            Canvas { ctx, size in
                let r: CGFloat = 8
                let x0 = r, w = size.width - 2 * r, mid = size.height / 2
                func x(_ f: Double) -> CGFloat { x0 + w * CGFloat(f) }
                // the base line and its lit part
                var base = Path(); base.move(to: CGPoint(x: x0, y: mid)); base.addLine(to: CGPoint(x: x0 + w, y: mid))
                ctx.stroke(base, with: .color(PC.ink3.opacity(0.28)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                var lit = Path(); lit.move(to: CGPoint(x: x0, y: mid)); lit.addLine(to: CGPoint(x: x(pace), y: mid))
                ctx.stroke(lit, with: .color(hue.strong), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                // a small stroke per week (every second one when there are many)
                let step = line.span > 26 ? 2 : 1
                for k in stride(from: 0, through: line.span, by: step) {
                    let tx = x(Double(k) / span)
                    var t = Path(); t.move(to: CGPoint(x: tx, y: mid - 5)); t.addLine(to: CGPoint(x: tx, y: mid + 5))
                    ctx.stroke(t, with: .color(Double(k) / span <= pace ? hue.strong : PC.ink3.opacity(0.55)),
                               style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                }
                // the Rutin's date: a tall stroke
                if let flag {
                    var pole = Path(); pole.move(to: CGPoint(x: x(flag), y: mid - 13)); pole.addLine(to: CGPoint(x: x(flag), y: mid + 13))
                    ctx.stroke(pole, with: .color(PC.ink), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                // the bead where this pace arrives
                let bead = CGRect(x: x(pace) - r, y: mid - r, width: 2 * r, height: 2 * r)
                ctx.fill(Path(ellipseIn: bead.offsetBy(dx: 0, dy: 1.5)), with: .color(PC.shade(0.18)))
                ctx.fill(Path(ellipseIn: bead), with: .color(PC.tile))
                ctx.stroke(Path(ellipseIn: bead.insetBy(dx: 1.5, dy: 1.5)), with: .color(hue.strong), lineWidth: 3)
            }
            .frame(height: 28)
            ZStack(alignment: .topLeading) {
                mark("ma", at: 0, color: PC.ink3, bold: false)
                if !close { mark(sulyShortDate(line.paceDate), at: pace, color: hue.text, bold: false) }
                if let date = line.targetDate, let flag { mark("cél: \(sulyShortDate(date))", at: flag, color: PC.ink, bold: true) }
            }
        }
        .accessibilityHidden(true)
    }

    static func spoken(_ line: PSulyGoalTime.Line) -> String {
        "Ezen a tempón \(line.weeks) hét múlva, \(sulyDateText(line.paceDate) ?? sulyShortDate(line.paceDate)) körül éred el a célt"
            + (line.targetDate.flatMap(sulyDateText).map { ", a Rutin \($0)-re tervezi" } ?? "")
            + (line.onTime == true ? ", időben." : (line.onTime == false ? ", később a tervezettnél." : "."))
    }

    /// A small mark under (or over) the line at a fraction of its length, kept inside the card.
    private func mark(_ text: String, at f: Double, color: Color, bold: Bool) -> some View {
        GeometryReader { g in
            let r: CGFloat = 8
            let x = r + (g.size.width - 2 * r) * CGFloat(f)
            Text(text).font(bold ? PText.label : PText.small).foregroundStyle(color).lineLimit(1).fixedSize()
                .position(x: min(max(x, 22), g.size.width - 46), y: g.size.height / 2)
        }
        .frame(height: 20)
    }
}
