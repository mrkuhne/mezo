import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The block's load (B5, round 3)

// The owner's verdict on the first attempt: *„az hogy a blokkban mi mekkora terhelést kap
// nagyon béna, muscle map kép hiányzik, nem mond nekem túl sokat, hogy a kockák épen mit
// mutatnak és mennyi sorozat van mikor"* — and he pointed at the web app's own week page
// (`/train/mesocycles/:id/week`), which is far richer.
//
// What made that page good, and what is rebuilt here:
//   • it **says the meaning first** — „Még 3 szett fér bele", not a square;
//   • a **body** where every muscle is filled to where it stands against its own ceiling;
//   • the week's total as **one big number**, with last week's as a sentence;
//   • the muscles **ranked by the room they still have**, because those are the ones worth
//     looking at;
//   • a bar whose rim is **this plan's ceiling**, with the lowest useful level marked in it;
//   • and a muscle opens **its own page**, where the weeks are finally labelled — which was
//     his other complaint: the squares never said which week or how many sets.
//
// The maths is `muscleBands` / `blockWeekSummary` (BoopCore), the same rules as the web
// page's. The words are not: „Hamstring", „Core" and „MV-n tart · nem rámpázik" are exactly
// the badly-translated vocabulary he asked us to drop.

/// What each muscle gets out of the running block.
struct BlockLoadPage: View {
    let block: BlockPlan
    let hue: Hue
    let age: String?
    let onBack: () -> Void
    @State private var muscle: MuscleBand?

    private var bands: [MuscleBand] { muscleBands(block) }

    #if DEBUG
    /// `-previewMezo muscle`: the first muscle's page opens on its own.
    private var previewMuscle: Bool { UserDefaults.standard.string(forKey: "previewMezo") == "muscle" }
    #endif

    var body: some View {
        let summary = blockWeekSummary(bands)
        VKFlowFrame(tone: .terheles, crumb: "Edzés · Mezociklus", eyebrow: "A mezociklus terhelése · \(block.currentWeek). hét",
                    title: "\(summary.muscles) izomcsoportot edzel ezen a héten",
                    sub: "\(summary.stateLine) \(summary.deltaLine)".trimmingCharacters(in: .whitespaces),
                    onBack: onBack) {
            thisWeek(summary)
            perMuscle
            VKNote(title: "Hogyan olvasd",
                   line: "A sáv azt mutatja, hol tartasz ahhoz képest, ameddig ebben a tervben elmész ezzel az izommal. A vonal benne az a szint, ami alatt már nem fejlődik. Koppints egy izomra, ha érdekel, mikor mennyit kap.")
        }
        .navigationDestination(item: $muscle) { band in
            MuscleWeeksPage(band: band, block: block, hue: hue) { muscle = nil }
                .vkPage()
        }
        #if DEBUG
        .task { if previewMuscle { muscle = bands.first } }
        #endif
    }

    /// The week in one picture (Edzés redesign, spec 2026-11-27 §5.4, mezo-r36n9.197.4): the hero — the total and
    /// the body filled muscle by muscle, then the hardest-worked muscles as bars.
    private func thisWeek(_ summary: BlockWeekSummary) -> some View {
        MezoPageHero(label: "Ezen a héten", hue: hue,
                     trailing: age.map { AnyView(Text($0).font(.footnote).foregroundStyle(VK.ink3)) }) {
            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(summary.total)")
                        .font(.system(size: 56, weight: .semibold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(VK.terheles2)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    Text("szett ezen a héten")
                        .font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let previous = summary.previous {
                        Text("múlt héten \(previous)")
                            .font(.footnote).monospacedDigit().foregroundStyle(VK.ink3)
                            .padding(.top, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                NKBodyMap(bands.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) }, hue: hue, views: .both)
                    .frame(maxHeight: 170)
                    .accessibilityHidden(true)
            }
            EdzesMuscleBars(bands: bands, hue: hue)
        }
    }

    /// One row per muscle, the ones with room first — all inside one card.
    private var perMuscle: some View {
        VStack(spacing: 0) {
            VKSectionTitle("Izmonként")
            Text("Ahol a legtöbb hely van, elöl").font(.footnote).foregroundStyle(VK.ink3)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.bottom, 8)
            VKGlassCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(bands.enumerated()), id: \.element.id) { i, band in
                        if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                        Button { muscle = band } label: { MuscleBandRow(band: band, hue: hue).padding(.horizontal, 18) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// One muscle this week: what it is for in this block, what that means in a sentence, how
/// full it is against its own ceiling, and the number behind it.
private struct MuscleBandRow: View {
    let band: MuscleBand
    let hue: Hue

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if NKBodyMark.canDraw(band.muscle) {
                VKMuscleMark(muscles: [band.muscle], level: max(0.35, band.level), first: VK.terheles, second: VK.terheles,
                             firstShare: 1, crop: true)
                    .frame(width: 36, height: 46)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(muscleName(band.muscle).capitalizedFirst)
                        .font(.headline).foregroundStyle(VK.ink)
                    Text(band.tier.hungarian)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(tierColor)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(tierColor.opacity(0.16)))
                }
                Text(band.verdict).font(.subheadline).foregroundStyle(VK.ink2)
                VKMezoBar(level: band.level, tick: ticks)
            }
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(band.current)").font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                Text("szett").font(.caption2).foregroundStyle(VK.ink3)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(VK.ink3).accessibilityHidden(true)
        }
        .padding(.vertical, 14)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(muscleName(band.muscle)), \(band.tier.hungarian), \(band.current) szett. \(band.verdict)")
    }

    /// The lowest useful level, marked inside the bar — only when it is actually below the
    /// rim, because a mark sitting on the rim says nothing.
    private var ticks: Double? {
        guard band.ceiling > 0, band.mev > 0, band.mev < band.ceiling else { return nil }
        return Double(band.mev) / Double(band.ceiling)
    }

    private var tierColor: Color {
        switch band.tier {
        case .emphasize: VK.terheles2
        case .grow: VK.regen2
        case .maintain: VK.ink2
        }
    }
}

// MARK: - One muscle, week by week

/// The page his other complaint asked for: *which* week, and *how many sets* — written down,
/// not left to a square.
private struct MuscleWeeksPage: View {
    let band: MuscleBand
    let block: BlockPlan
    let hue: Hue
    let onBack: () -> Void

    var body: some View {
        VKFlowFrame(tone: .terheles, crumb: "Edzés · A mezociklus terhelése",
                    eyebrow: "\(muscleName(band.muscle).capitalizedFirst) · \(band.tier.hungarian.lowercased())",
                    title: muscleName(band.muscle).capitalizedFirst,
                    sub: sentence, onBack: onBack) {
            // Edzés redesign (spec 2026-11-27 §5.4, mezo-r36n9.197.4): the hero is this muscle's weeks as a chart,
            // then its limits and where it is; the week-by-week rows keep every number in one card.
            MezoPageHero(label: "Hetenként", hue: hue) {
                MuscleWeeksChart(band: band, hue: hue)
            }
            VKSectionTitle("A határai")
            VKStatRow([
                VKStat(value: "\(band.mev)", unit: "szett", label: "ennyitől fejlődik"),
                VKStat(value: "\(band.ceiling)", unit: "szett", label: "eddig megy ez a terv", hot: true),
                VKStat(value: "\(band.mrv)", unit: "szett", label: "ennyit bír el"),
            ], hue: VK.terheles2)
            if NKBodyMark.canDraw(band.muscle) {
                VKGlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        VKMezoHead(icon: "figure.arms.open", title: "Hol van") { EmptyView() }
                        NKBodyMap([NKBodyHeat(muscle: band.muscle, level: 1)], hue: hue)
                            .frame(maxHeight: 200)
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
            }
            VKSectionTitle("Hétről hétre")
            VKGlassCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(band.weeks.enumerated()), id: \.element.week) { i, week in
                        if i > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                        WeekRow(week: week, band: band, hue: hue).padding(.horizontal, 18)
                    }
                }
            }
            VKNote(title: "Jövő hét", line: note)
        }
    }

    private var sentence: String {
        let tierLine = switch band.tier {
        case .emphasize: "Ez egy kiemelt izom ebben a mezociklusban: a terv a legtöbbig viszi."
        case .grow: "Ezt építi a terv."
        case .maintain: "Ezt a terv most csak szinten tartja."
        }
        return "\(tierLine) \(band.verdict)"
    }

    private var note: String {
        band.step > 0
            ? "Hétfőtől \(band.step) szettel többet kap, ha a hét jól megy."
            : "Hétfőtől ugyanennyit kap — ebben a tervben ez a felső értéke."
    }
}

/// One muscle's weeks as bars: the plan faint, what was done lit, the current week glowing, against the muscle's own
/// limit (`mrv`) so the bars read the same as the rows below.
struct MuscleWeeksChart: View {
    let band: MuscleBand
    let hue: Hue

    var body: some View {
        let top = Double(max(1, band.mrv, band.weeks.map { max($0.planned, $0.actual ?? 0) }.max() ?? 1))
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(band.weeks, id: \.week) { w in
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(w.isCurrent ? VK.ink.opacity(0.18) : VK.track)
                                .frame(height: max(6, CGFloat(Double(w.planned) / top) * 96))
                            if let actual = w.actual {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(LinearGradient(colors: [VK.terheles.opacity(w.isCurrent ? 1 : 0.8), VK.terheles.opacity(w.isCurrent ? 0.6 : 0.45)],
                                                         startPoint: .top, endPoint: .bottom))
                                    .frame(height: CGFloat(Double(actual) / top) * 96)
                            }
                        }
                        .frame(height: 96, alignment: .bottom)
                        .shadow(color: w.isCurrent ? VK.terheles.opacity(0.5) : .clear, radius: 8)
                        Text("\(w.week)").font(.caption).fontWeight(w.isCurrent ? .bold : .regular).monospacedDigit()
                            .foregroundStyle(w.isCurrent ? VK.ink : VK.ink3)
                            .lineLimit(1).fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.accessibilityText(band.weeks))
            VKMezoLegend(items: [(VK.terheles, "megcsinált szett"), (VK.track, "terv")])
        }
    }

    /// What VoiceOver reads for the chart: where the current week stands.
    static func accessibilityText(_ weeks: [MuscleVolumeWeek]) -> String {
        guard let c = weeks.first(where: \.isCurrent) else { return "\(weeks.count) hét szettjei" }
        let done = c.actual.map { "\($0) megvolt a tervezett \(c.planned)-\(evesBolBol(c.planned))" } ?? "\(c.planned) tervezett"
        return "\(weeks.count) hét szettjei; a \(c.week). héten \(done)"
    }
}

/// One week of one muscle: the week number, what was planned, and what was actually done.
private struct WeekRow: View {
    let week: MuscleVolumeWeek
    let band: MuscleBand
    let hue: Hue

    var body: some View {
        HStack(spacing: 12) {
            Text("\(week.week). hét")
                .font(.subheadline).fontWeight(week.isCurrent ? .bold : .regular).monospacedDigit()
                .foregroundStyle(week.isCurrent ? VK.terheles2 : VK.ink2)
                .frame(width: 64, alignment: .leading)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(phaseWord)
                        .font(.caption).foregroundStyle(VK.ink3)
                    if week.isCurrent {
                        Text("Most").font(.caption2.weight(.bold))
                            .foregroundStyle(VK.onHue)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(VK.terheles))
                    }
                }
                VKMezoBar(level: Double(week.planned) / Double(max(1, band.mrv)))
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                Text(value).font(.system(.headline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                Text(valueLabel).font(.caption2).foregroundStyle(VK.ink3)
            }
        }
        .padding(.vertical, 12)
        .frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(week.week). hét, \(phaseWord), \(value) \(valueLabel)")
    }

    private var phaseWord: String { week.phase.hungarian.lowercased() }

    /// What actually happened, when it has happened: „14 / 16". A week still to come shows
    /// only what is planned — there is no second number to show yet, and a 0 would be a lie.
    private var value: String {
        guard let actual = week.actual else { return "\(week.planned)" }
        return "\(actual) / \(week.planned)"
    }

    private var valueLabel: String { week.actual == nil ? "tervezett" : "megvolt / terv" }
}

extension String {
    /// „hát" → „Hát", without touching the rest of the word.
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

/// A muscle's page is pushed (mezo-r36n9.358); a band is identified by its id.
extension MuscleBand: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
