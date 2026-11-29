import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.227): a logged meal's evaluation in the recipe page's look. Not product code.

/// The coach's words win over the envelope's (as on today's page).
struct MealScoreSpike: View {
    let meal: BoopCore.Meal
    let coach: MealCoach?
    let onOpen: (ScoreDimension) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    static func first(_ list: String?...) -> String? { list.compactMap { $0 }.first { !$0.isEmpty } }
    static func tips(_ meal: BoopCore.Meal, _ coach: MealCoach?) -> [MealImprove] {
        if let t = coach?.improve, !t.isEmpty { return t }
        return meal.breakdown?.improve ?? []
    }

    /// Today's order and all eight, whatever the server sent; a missing one is drawn as "no data".
    private func dims(_ b: MealBreakdown) -> [ScoreDimension] {
        etelDimensionOrder.compactMap { spec in b.dimensions.first { $0.id == spec.id } }
    }

    private func verdict(_ points: Int) -> String {
        Self.first(coach?.tagline, meal.breakdown?.tagline)
            ?? (points >= 80 ? "Erős étkezés." : points >= 60 ? "Jó alap." : "Van rajta mit javítani.")
    }

    var body: some View {
        if let b = meal.breakdown {
            let list = dims(b), ex = dimensionExtremes(list)
            let points = mealPoints(meal) ?? Int((b.value * 100).rounded())
            VStack(spacing: 12) {
                hero(b, list, points)
                tiles(list, weakest: ex.weakest, strongest: ex.strongest)
                let tips = Self.tips(meal, coach)
                if !tips.isEmpty {
                    EtelSheetCard(label: "ÍGY LENNE JOBB") {
                        ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                            RecipeTipRow(tip: tip, liftsLabel: tip.dimension.flatMap { id in list.first { $0.id == id }?.label })
                        }
                    }
                }
                if let g = coach?.glucoseTips, !g.isEmpty { glucose(g) }
            }
        } else {
            EtelSheetCard(label: "BOOP ÉRTÉKELÉSE") {
                Text("Ehhez az étkezéshez még nincs pontszám.").nkFont(13.5).foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    private func hero(_ b: MealBreakdown, _ list: [ScoreDimension], _ points: Int) -> some View {
        let live = list.filter { $0.weight > 0 }.count
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        return EtelSheetCard(label: "BOOP ÉRTÉKELÉSE", trailing: "erre az étkezésre") {
            layout {
                Rosette(dims: list, score: points).frame(width: 128, height: 128)
                    .accessibilityElement().accessibilityLabel("Az étkezés pontszáma \(points)")
                VStack(alignment: .leading, spacing: 10) {
                    Text(verdict(points)).nkFont(19, design: .serif).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) {
                        ScoreBar(fraction: b.confidence, color: .white.opacity(0.55), height: 5)
                        Text("Megbízhatóság \(Int((b.confidence * 100).rounded()))% · \(live) / \(list.count) szempont")
                            .nkFont(11.5).foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            if let words = Self.first(coach?.summary, b.summary) {
                Text(words).nkFont(14.5).lineSpacing(3).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func tiles(_ list: [ScoreDimension], weakest: String?, strongest: String?) -> some View {
        let perRow = typeSize.isAccessibilitySize ? 2 : 4
        let rows = stride(from: 0, to: list.count, by: perRow).map { Array(list[$0..<min($0 + perRow, list.count)]) }
        return EtelSheetCard(label: "MIBŐL ÁLL ÖSSZE") {
            VStack(spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(row, id: \.id) { tile($0, isWeak: $0.id == weakest, isStrong: $0.id == strongest) }
                        ForEach(0..<(perRow - row.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
            Text("Koppints egy szempontra, és részletesen elmondom, miért annyi.").nkFont(12).foregroundStyle(.white.opacity(0.45))
        }
    }

    private func tile(_ d: ScoreDimension, isWeak: Bool, isStrong: Bool) -> some View {
        let c = EtelPalette.dimension(d.id)
        return Button { onOpen(d) } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle().fill(c.opacity(0.18)).frame(width: 34, height: 34)
                    NKGlyph(d.id == "context" ? "clock-ink" : RecipeDimensionLook.glyph(d.id), c, size: 17)
                }
                Text(d.points.map(String.init) ?? "—").font(.custom(Lagy.outfitFamily, size: 19).weight(.medium)).foregroundStyle(.white)
                ScoreBar(fraction: Double(d.points ?? 0) / 100, color: c, height: 4).padding(.horizontal, 6)
                Text(d.id == "context" ? "Napi helyzet" : RecipeDimensionLook.short(d)).nkFont(10).foregroundStyle(.white.opacity(0.6))
                    .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 10).frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.04)))
            .overlay(alignment: .topTrailing) { if isWeak { Circle().fill(EtelPalette.amber).frame(width: 8, height: 8).padding(7) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(d.label), \(d.points.map(String.init) ?? "nincs adat")\(isWeak ? ", leggyengébb" : isStrong ? ", legerősebb" : "")")
        .accessibilityHint("Megnyitja a részleteket")
    }

    private func glucose(_ tips: [GlucoseTip]) -> some View {
        EtelSheetCard(label: "A VÉRCUKRODÉRT") {
            ForEach(Array(tips.enumerated()), id: \.offset) { _, tip in
                HStack(alignment: .top, spacing: 12) {
                    ZStack { Circle().fill(EtelPalette.coral.opacity(0.16)).frame(width: 30, height: 30); NKGlyph("bolt-sun", EtelPalette.coral, size: 15) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tip.title).nkFont(14.5, .medium).foregroundStyle(.white.opacity(0.9))
                        Text(tip.body).nkFont(14).lineSpacing(2).foregroundStyle(.white.opacity(0.7))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
