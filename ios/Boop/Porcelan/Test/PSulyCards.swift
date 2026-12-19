import SwiftUI
import BoopCore
import BoopDesign

// The Súly page's top: three cards, each one fact with its own picture (owner 2026-12-19: „külön kártya és mindegyik
// kapjon valami grafikus reprezentatív megjelenítést"; the pace dial and the log button let go, the „+" logs). The
// scale stands left of the first card, the data starts at once.

// MARK: - Weeks to the goal, as dates

/// When he reaches the goal on this pace against the date the Rutin set for it: both as days from today and as
/// weeks, for the timeline of the third card. Pure; tested.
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
}

// MARK: - The top: the scale and today's weight

/// The scale on the left, today's card on the right: today's weigh-in (or the latest with its day), the trend, and the
/// road from the start to the goal under them. The figure leaves at the largest text sizes.
struct PSulyTop: View {
    let s: SulySnapshot?
    let head: SulyHead
    let hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize
    private let calendar = sulyCalendar()

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            if !typeSize.isAccessibilitySize {
                PCHeadFigure("merleg", height: 214, maxWidth: 118, melts: true)
            }
            PCWell(padding: 18, radius: PC.tileRadius, tint: hue, lead: true) {
                if let s { today(s) } else { waiting }
            }
        }
    }

    private var waiting: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(head.headline).font(PText.title).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !head.sentence.isEmpty {
                Text(head.sentence).font(PText.quiet).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
    }

    private func today(_ s: SulySnapshot) -> some View {
        let todayString = sulyTodayString(calendar)
        let last = s.logs.max { $0.date < $1.date }
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        let w = s.season?.weight
        let band = w?.band ?? s.season?.pillars.weight.band
        let when = last.map { $0.date == todayString ? "ma" : sulyShortDate($0.date) }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(last.map { "\(sulyKg($0.kg)) kg" } ?? "–").font(PCFont.number(34, .semibold, relativeTo: .largeTitle))
                    .foregroundStyle(PC.ink).lineLimit(1).minimumScaleFactor(0.6)
                if let when { Text(when).font(PText.quiet).foregroundStyle(PC.ink3).lineLimit(1) }
            }
            if let trend {
                Text("\(sulyKg(trend)) kg trend").font(PText.row).foregroundStyle(PC.ink2).lineLimit(1).minimumScaleFactor(0.7)
            }
            Group {
                if course == .maintain, let band, let trend {
                    PCGoalRoad(.band(low: band.lowKg, high: band.highKg, now: trend), hue: hue,
                               startLabel: "\(sulyKg(band.lowKg)) kg", endLabel: "\(sulyKg(band.highKg)) kg")
                } else if let target = w?.targetKg, let trend, let start = w?.series.first?.kg {
                    PCGoalRoad(.toward(start: start, now: trend, target: target), hue: hue,
                               startLabel: "\(sulyKg(start)) kg", endLabel: "\(sulyKg(target)) kg")
                }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(s, last: last, when: when, trend: trend, course: course))
    }

    private func spoken(_ s: SulySnapshot, last: SulyLog?, when: String?, trend: Double?, course: SulyCourse) -> String {
        var parts = [last.map { "Mérés \(when ?? ""): \(sulyKg($0.kg)) kilogramm" } ?? "Még nincs mérésed"]
        if let trend { parts.append("a trended \(sulyKg(trend)) kilogramm") }
        if let w = s.season?.weight {
            let band = w.band ?? s.season?.pillars.weight.band
            if course == .maintain, let band {
                parts.append("a cél tartás \(sulyKg(band.lowKg)) és \(sulyKg(band.highKg)) kilogramm között")
            } else if let t = w.targetKg, let start = w.series.first?.kg {
                parts.append("\(sulyKg(start)) kilóról indultál, a cél \(sulyKg(t)) kilogramm")
                if let trend { parts.append("\(start - trend < 0 ? "feljött" : "lement") \(sulyKg(abs(start - trend))), van még \(sulyKg(abs(trend - t)))") }
            }
        }
        parts.append(head.headline)
        return parts.joined(separator: ". ")
    }
}

// MARK: - The weekly pace against the plan

/// The second card: the weekly pace as its sentence in the verdict's colour, and under it two bars, his pace and the
/// Rutin's, on one scale.
struct PSulyPaceCard: View {
    let s: SulySnapshot
    let store: SulyStore
    let hue: PCHue

    var body: some View {
        if let rate = s.trend?.last4wRateKgPerWeek {
            let course = SulyCourse(trajectory: s.season?.head.trajectory)
            let plan = s.season?.weight.kgPerWeek
            let verdict = weightVerdict(course: course, kgPerWeek: rate)
            let color: Color = switch verdict { case .better: PC.better; case .worse: PC.worse; case .neutral: PC.ink }
            PCWell(padding: 20, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        PCSymbol(rate > 0.05 ? "arrow.up.right" : (rate < -0.05 ? "arrow.down.right" : "arrow.right"))
                            .font(.title3.weight(.bold))
                        Text("\(sulyKg(abs(rate))) kg / hét " + (rate > 0.05 ? "felfelé" : (rate < -0.05 ? "lefelé" : "")))
                            .font(PCFont.number(24, .semibold, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(color)
                    if let plan {
                        let top = max(abs(rate), abs(plan), 0.1) * 1.15
                        VStack(spacing: 10) {
                            bar("te", abs(rate), top: top, fill: color == PC.ink ? hue.strong : color)
                            bar("terv", abs(plan), top: top, fill: PC.ink3.opacity(0.45))
                        }
                    }
                    PSulyAgeLine(store: store)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(["Heti tempó: \(sulyKg(abs(rate))) kilogramm \(rate > 0 ? "hízás" : "fogyás")",
                                 plan.map { "a terv heti \(sulyKg(abs($0))) kilogramm \($0 > 0 ? "hízás" : "fogyás")" },
                                 PSulyText.direction(rate)].compactMap { $0 }.joined(separator: ". "))
        }
    }

    private func bar(_ label: String, _ v: Double, top: Double, fill: Color) -> some View {
        HStack(spacing: 10) {
            Text(label).font(PText.small).foregroundStyle(PC.ink3).frame(width: 34, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.ink3.opacity(0.14))
                    Capsule().fill(fill).frame(width: max(10, g.size.width * CGFloat(v / top)))
                }
            }
            .frame(height: 12)
            Text("\(sulyKg(v)) kg").font(PText.strong).foregroundStyle(PC.ink).frame(width: 64, alignment: .trailing)
        }
    }
}

// MARK: - Weeks to the goal

/// The third card: how many weeks to the goal on this pace, and a timeline from today: the bead where this pace
/// arrives, the flag on the Rutin's date. Holding a weight says where he stands to the band; no Rutin shows the count;
/// a pace away from the goal says so. The Rutin's door sits in its corner.
struct PSulyGoalCard: View {
    let s: SulySnapshot
    let hue: PCHue
    let openEvad: () -> Void
    private let calendar = sulyCalendar()

    var body: some View {
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        PCWell(padding: 20, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 8) {
                    Text(title(trend: trend, rate: rate)).font(PCFont.number(24, .semibold, relativeTo: .title2))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if s.season != nil, !HiddenAreas.isHidden(HiddenArea.evad) {
                        PCRoundButton("arrow.right", label: "A célt a Rutinban módosítod", size: 36, action: openEvad)
                    }
                }
                if let line = line(trend: trend, rate: rate) { PSulyGoalTimeline(line: line, hue: hue) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func line(trend: Double?, rate: Double?) -> PSulyGoalTime.Line? {
        guard let season = s.season, SulyCourse(trajectory: season.head.trajectory) != .maintain,
              let target = season.weight.targetKg, let trend,
              let weeks = PSulyText.weeksLeft(left: trend - target, rate: rate ?? 0) else { return nil }
        return PSulyGoalTime.line(today: sulyTodayString(calendar), weeks: weeks,
                                  target: season.pillars.weight.targetDate, calendar: calendar)
    }

    private func title(trend: Double?, rate: Double?) -> String {
        guard let season = s.season else { return "\(s.logs.count) mérés eddig. A célt a Rutinban állítod." }
        let band = season.weight.band ?? season.pillars.weight.band
        if SulyCourse(trajectory: season.head.trajectory) == .maintain, let band, let trend {
            return trend < band.lowKg ? "A sáv alatt vagy" : (trend > band.highKg ? "A sáv fölött vagy" : "A sávban vagy")
        }
        if let target = season.weight.targetKg, let trend {
            if let weeks = PSulyText.weeksLeft(left: trend - target, rate: rate ?? 0) { return "\(weeks) hét a célodig" }
            return "Ezen a tempón nem közelítesz a célhoz"
        }
        return "Nincs súlycél a Rutinban"
    }
}

/// Today → the goal as a line of weeks: filled up to the bead where this pace arrives, the Rutin's date as a flag.
/// Under it „ma", the pace's day under the bead, the Rutin's day under the flag (above the line when the two meet).
struct PSulyGoalTimeline: View {
    let line: PSulyGoalTime.Line
    let hue: PCHue

    var body: some View {
        let span = Double(line.span)
        let pace = Double(line.weeks) / span
        let flag = line.targetWeeks.map { Double($0) / span }
        let close = flag.map { abs($0 - pace) < 0.3 } ?? false
        VStack(spacing: 6) {
            if close, let date = line.targetDate, let flag { mark("cél: \(sulyShortDate(date))", at: flag, color: PC.ink3) }
            Canvas { ctx, size in
                let r: CGFloat = 9, track: CGFloat = 8
                let x0 = r, w = size.width - 2 * r, mid = size.height / 2
                func x(_ f: Double) -> CGFloat { x0 + w * CGFloat(f) }
                let base = CGRect(x: x0 - track / 2, y: mid - track / 2, width: w + track, height: track)
                ctx.fill(Path(roundedRect: base, cornerRadius: track / 2), with: .color(PC.ink3.opacity(0.18)))
                // a tick per week while they stay readable
                if line.span <= 30 {
                    for k in 1..<line.span {
                        let tx = x(Double(k) / span)
                        ctx.fill(Path(ellipseIn: CGRect(x: tx - 1.5, y: mid - 1.5, width: 3, height: 3)), with: .color(PC.tile.opacity(0.9)))
                    }
                }
                let lit = CGRect(x: x0 - track / 2, y: mid - track / 2, width: x(pace) - x0 + track, height: track)
                ctx.fill(Path(roundedRect: lit, cornerRadius: track / 2),
                         with: .linearGradient(Gradient(colors: [hue.strong.opacity(0.45), hue.strong]),
                                               startPoint: CGPoint(x: lit.minX, y: 0), endPoint: CGPoint(x: lit.maxX, y: 0)))
                if let flag {
                    var pole = Path(); pole.move(to: CGPoint(x: x(flag), y: mid - 14)); pole.addLine(to: CGPoint(x: x(flag), y: mid + 14))
                    ctx.stroke(pole, with: .color(PC.ink2), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 3]))
                }
                let bead = CGRect(x: x(pace) - r, y: mid - r, width: 2 * r, height: 2 * r)
                ctx.fill(Path(ellipseIn: bead.offsetBy(dx: 0, dy: 2)), with: .color(PC.shade(0.18)))
                ctx.fill(Path(ellipseIn: bead), with: .color(PC.tile))
                ctx.stroke(Path(ellipseIn: bead.insetBy(dx: 1.5, dy: 1.5)), with: .color(hue.strong), lineWidth: 3)
            }
            .frame(height: 30)
            ZStack(alignment: .topLeading) {
                mark("ma", at: 0, color: PC.ink3)
                mark(sulyShortDate(line.paceDate), at: pace, color: hue.text)
                if !close, let date = line.targetDate, let flag { mark("cél: \(sulyShortDate(date))", at: flag, color: PC.ink3) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ezen a tempón \(sulyDateText(line.paceDate) ?? sulyShortDate(line.paceDate)) körül éred el"
                            + (line.targetDate.flatMap(sulyDateText).map { ", a Rutin \($0)-re tervezi" } ?? "")
                            + (line.onTime == true ? ", időben" : (line.onTime == false ? ", később a tervezettnél" : "")))
    }

    /// A small mark under (or over) the line at a fraction of its length, kept inside the card.
    private func mark(_ text: String, at f: Double, color: Color) -> some View {
        GeometryReader { g in
            let r: CGFloat = 9
            let x = r + (g.size.width - 2 * r) * CGFloat(f)
            Text(text).font(PText.small).foregroundStyle(color).lineLimit(1).fixedSize()
                .position(x: min(max(x, 30), g.size.width - 40), y: g.size.height / 2)
        }
        .frame(height: 20)
    }
}
