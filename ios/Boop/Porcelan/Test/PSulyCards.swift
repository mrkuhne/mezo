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
