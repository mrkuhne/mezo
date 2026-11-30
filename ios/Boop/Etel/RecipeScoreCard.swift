import SwiftUI
import BoopCore
import BoopDesign

// The recipe's evaluation in the recipe sheet (mezo-r36n9.199, spec §5.4 — the approved spike): hero rosette with the
// verdict → „Ha ma megennéd" → „Miből áll össze" (2 × 4 tiles; a tile opens the detail page) → „A receptjeid között" →
// „Így lenne jobb" → „Hasznos volt?". Étel colours (decision #140). The day and rank blocks are local math.

struct RecipeScoreCard: View {
    let recipe: Recipe
    let breakdown: RecipeBreakdown
    let day: FoodDay?
    let todayYmd: String
    let recipes: [Recipe]
    let logs: [RecipeLog]?
    let vote: Bool?
    let onVote: (Bool?) -> Void
    let onOpen: (DimensionEntry) -> Void
    /// Boop is still writing the explanation in the background (mezo-r36n9.219): the numbers are all here, a quiet
    /// line says the words are coming.
    var proseWriting: Bool = false
    /// The automatic wait ran out while the server was still writing: say so and offer a look by hand (mezo-r36n9.231).
    var proseLate = false
    var proseChecking = false
    var proseProblem: String?
    var onCheckProse: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let b = breakdown.breakdown {
            let ex = dimensionExtremes(b.dimensions)
            VStack(spacing: 12) {
                hero(b)
                if let impact = recipeDayImpact(day: day, todayYmd: todayYmd, serving: recipe.perServing) { dayCard(impact) }
                ScoreTilesCard(entries: recipeBreakdownRows(b), weakest: ex.weakest, strongest: ex.strongest, onOpen: onOpen)
                if let rank = recipeRank(id: recipe.id, recipes: recipes) { rankCard(rank) }
                if !b.improve.isEmpty { tipsCard(b) }
                if let summary = b.summary, !summary.isEmpty { feedback }
            }
        } else {
            EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: "egy adagra") {
                Text("Ehhez a recepthez még nincs pontszám — nincs benne kalória, amiből számolni lehetne.")
                    .nkFont(13.5).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: hero

    private func hero(_ b: MealBreakdown) -> some View {
        let points = Int((b.value * 100).rounded())
        return ScoreHeroCard(entries: recipeBreakdownRows(b), score: points, verdict: recipeVerdict(b), confidence: b.confidence,
                             trailing: "egy adagra", rosetteLabel: "A recept pontszáma \(points)") {
            if !breakdown.fitsFor.isEmpty {
                NKFlowRow(spacing: 6, rowSpacing: 6) {
                    ForEach(breakdown.fitsFor, id: \.self) { EtelPill(text: recipeFitLabel($0), tone: .hue) }
                }
            }
            if let summary = b.summary, !summary.isEmpty {
                Text(summary).nkFont(14.5).lineSpacing(3).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            } else if proseWriting {
                Text("Boop most írja a részletes magyarázatot…").nkFont(13).foregroundStyle(.white.opacity(0.5))
                    .fixedSize(horizontal: false, vertical: true)
            } else if proseLate {
                VStack(alignment: .leading, spacing: 8) {
                    Text("A magyarázat a szokásosnál lassabban készül.").nkFont(13).foregroundStyle(.white.opacity(0.6))
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: onCheckProse) {
                        Text(proseChecking ? "Megnézem…" : "Megnézem újra").nkFont(13, .semibold).foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 44)
                            .background(Capsule().stroke(.white.opacity(0.4)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain).disabled(proseChecking)
                    if let proseProblem { problemLine(proseProblem) }
                }
            } else if let proseProblem {
                problemLine(proseProblem)
            }
        }
    }

    private func problemLine(_ text: String) -> some View {
        Text(text).nkFont(13).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: day

    private func dayCard(_ impact: DayImpact) -> some View {
        EtelSheetCard(label: "HA MA MEGENNÉD", trailing: "1 adaggal") {
            VStack(spacing: 13) { ForEach(impact.rows, id: \.key) { dayBar($0) } }
            HStack(spacing: 14) {
                legend(EtelPalette.eatenGrey, "eddig ma")
                legend(EtelPalette.main, "ez a recept (színes)")
                Spacer()
            }
            .accessibilityHidden(true)
            Text(impact.sentence).nkFont(14).lineSpacing(2).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func label(_ key: DayMacro) -> (name: String, unit: String) {
        switch key {
        case .kcal: ("kcal", "")
        case .protein: ("fehérje", "g")
        case .carbs: ("szénhidrát", "g")
        case .fat: ("zsír", "g")
        }
    }

    private func dayBar(_ row: DayImpactRow) -> some View {
        let (name, unit) = Self.label(row.key)
        let after = Int(row.after.rounded()), eaten = Int(row.eaten.rounded())
        let over = row.target.map { row.after > $0 } ?? false
        // without a target (kímélő day) the bar is scaled to the serving's end point, so it still shows the share
        let scale = row.target ?? max(row.after, 1)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return VStack(alignment: .leading, spacing: 5) {
            layout {
                Text(name).nkFont(13, .medium).foregroundStyle(.white.opacity(0.8))
                if !typeSize.isAccessibilitySize { Spacer() }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(huInt(eaten)) →").nkFont(12.5).foregroundStyle(.white.opacity(0.5))
                    Text(huInt(after)).font(.custom(Lagy.outfitFamily, size: 15).weight(.medium)).foregroundStyle(.white)
                    if let t = row.target {
                        Text(over ? "· \(huInt(after - Int(t.rounded()))) \(unit.isEmpty ? name : unit) felett"
                                  : "/ \(huInt(Int(t.rounded())))\(unit.isEmpty ? "" : " \(unit)")")
                            .nkFont(12.5).foregroundStyle(.white.opacity(0.5))
                    } else if !unit.isEmpty {
                        Text(unit).nkFont(12.5).foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.08))
                    Capsule().fill(EtelPalette.dayMacro(row.key)).frame(width: w * min(1, row.after / scale))
                    Capsule().fill(EtelPalette.eatenGrey).frame(width: w * min(1, row.eaten / scale))
                }
            }
            .frame(height: 9)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.target.map { t in
            over ? "\(name): eddig \(eaten), ezzel \(after), \(after - Int(t.rounded())) \(unit.isEmpty ? "kcal" : unit) a cél felett"
                 : "\(name): eddig \(eaten), ezzel \(after), a cél \(Int(t.rounded()))"
        } ?? "\(name): eddig \(eaten), ezzel \(after)")
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { Capsule().fill(c).frame(width: 12, height: 5); Text(t).nkFont(11).foregroundStyle(.white.opacity(0.5)) }
    }

    // MARK: rank

    private func rankCard(_ rank: RecipeRank) -> some View {
        EtelSheetCard(label: "A RECEPTJEID KÖZÖTT") {
            RankStrip(count: rank.of, mine: rank.stripIndex, label: "A \(rank.of) recepted közül a \(rank.position). legjobb")
            HStack(alignment: .top, spacing: 10) {
                fact("\(rank.position).", "legjobb pontszám\na \(rank.of) receptedből")
                if let s = rank.standout {
                    fact("\(s.position).", "\(["fehérjében", "szénhidrátban", "zsírban"][[DayMacro.protein, .carbs, .fat].firstIndex(of: s.macro) ?? 0])\negy adagra")
                }
            }
            if let logs, let line = recipeEatenLine(logs: logs) {
                Text(line.prefix(1).uppercased() + line.dropFirst()).nkFont(13).foregroundStyle(.white.opacity(0.65))
            }
        }
    }

    private func fact(_ big: String, _ small: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(big).font(.custom(Lagy.outfitFamily, size: 26).weight(.light)).foregroundStyle(.white)
            Text(small).nkFont(11.5).foregroundStyle(.white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: tips + feedback

    private func tipsCard(_ b: MealBreakdown) -> some View {
        EtelSheetCard(label: "ÍGY LENNE JOBB") {
            ForEach(Array(b.improve.enumerated()), id: \.offset) { _, tip in
                RecipeTipRow(tip: tip, liftsLabel: tip.dimension.flatMap { id in b.dimensions.first { $0.id == id }?.label })
            }
        }
    }

    private var feedback: some View {
        HStack(spacing: 10) {
            Text("Hasznos volt ez az értékelés?").nkFont(13.5).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            voteButton("Igen", value: true)
            voteButton("Nem", value: false)
        }
        .padding(16).nkGlass()
    }

    private func voteButton(_ title: String, value: Bool) -> some View {
        let on = vote == value
        return Button { onVote(on ? nil : value) } label: {
            Text(title).nkFont(13, .semibold).foregroundStyle(on ? NK.ground : .white).padding(.horizontal, 16).frame(minHeight: 36)
                .background(Capsule().fill(on ? Color.white.opacity(0.92) : .clear))
                .overlay(Capsule().stroke(.white.opacity(on ? 0 : 0.35)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// One tip: the honey spark, the text, the dimension it lifts and its impact tag.
struct RecipeTipRow: View {
    let tip: MealImprove
    let liftsLabel: String?
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack { Circle().fill(EtelPalette.honey.opacity(0.16)).frame(width: 30, height: 30); NKGlyph("spark-cream", EtelPalette.honey, size: 15) }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(tip.text).nkFont(14.5).lineSpacing(2).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                if liftsLabel != nil || !tip.impact.isEmpty {
                    NKFlowRow(spacing: 6, rowSpacing: 6) {
                        if let liftsLabel { EtelPill(text: liftsLabel, tone: .hue) }
                        if !tip.impact.isEmpty { EtelPill(text: tip.impact) }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Every scored recipe as a dot on one line, best on the right; this one lit and labelled.
private struct RankStrip: View {
    let count: Int
    let mine: Int
    let label: String
    @ScaledMetric(relativeTo: .caption2) private var wordRow: CGFloat = 14
    var body: some View {
        // stacked (word row · dots · word row) so the words grow with the text size, never over the facts below
        VStack(spacing: 4) {
            GeometryReader { g in
                Text("ez").nkFont(10.5, .semibold).foregroundStyle(EtelPalette.main).fixedSize()
                    .position(x: x(mine, g.size.width), y: g.size.height / 2)
            }
            .frame(height: wordRow)
            GeometryReader { g in
                ZStack(alignment: .topLeading) {
                    Capsule().fill(.white.opacity(0.08)).frame(height: 2).offset(y: 7)
                    ForEach(0..<count, id: \.self) { i in
                        Circle().fill(i == mine ? EtelPalette.main : Color.white.opacity(0.28))
                            .frame(width: i == mine ? 16 : 6, height: i == mine ? 16 : 6)
                            .position(x: x(i, g.size.width), y: 8)
                    }
                }
            }
            .frame(height: 16)
            HStack {
                Text("gyengébb")
                Spacer()
                Text("jobb")
            }
            .nkFont(10).foregroundStyle(.white.opacity(0.35))
        }
        .accessibilityElement().accessibilityLabel(label)
    }

    private func x(_ i: Int, _ w: CGFloat) -> CGFloat { min(max(w * Double(i) / Double(max(count - 1, 1)), 8), w - 8) }
}
