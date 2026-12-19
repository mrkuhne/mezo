import SwiftUI
import BoopCore
import BoopDesign

/// **The day's logged meals as one shelf** (owner, 2026-12-19: „a kártyás sorolás vagy egy kártyán sorolás a logolt
/// ételekre jobban tetszik, ahol van kcal, makró és AI score. koppintásra meg kaja részletek"; row 12,
/// `mezo-r36n9.421.17`). It replaces the hour grid on the Porcelán Étel page: one tray, a row per meal in the order
/// they were eaten — its time, name, energy, the three macros and Atlas's score — and a tap opens the meal. One „+"
/// in the head logs a meal (now on today, at noon on a past day; the composer sets the time).
struct PEtelMealShelf: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var meals: [KVMeal] { model.meals.sorted { $0.hour < $1.hour } }
    /// The hour the „+" asks for: the next one on today (still to come, so the composer takes „now"), noon on a past day.
    private var addHour: Int { model.isToday ? Int((model.nowHour ?? 12).rounded(.down)) + 1 : 12 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 8) {
                PCGroupHead(model.isToday ? "Mai étkezések" : "Étkezések",
                            line: meals.isEmpty ? (model.isToday ? "Még nem rögzítettél ma." : "Erre a napra nincs rögzített étkezés.") : nil)
                Spacer(minLength: 0)
                PCRoundButton("plus", label: "Étkezés rögzítése", size: 40) { onAdd(addHour) }
            }
            if !meals.isEmpty {
                PCTray {
                    ForEach(Array(meals.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { PCRule(inset: 66) }
                        Button { onMeal(m.id) } label: { row(m) }
                            .buttonStyle(PCPress(tick: false))
                    }
                }
            }
        }
    }

    private func row(_ m: KVMeal) -> some View {
        HStack(spacing: 12) {
            PCGlyphSeat(m.icon, hue: .food, size: 38)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).multilineTextAlignment(.leading)
                // time and energy with the macros beside them where the row is wide enough, under them where it is not
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { facts(m); macros(m) }
                    VStack(alignment: .leading, spacing: 3) { facts(m); macros(m) }
                }
                .font(.system(.footnote, design: .rounded).weight(.medium))
            }
            Spacer(minLength: 6)
            PEtelScoreBadge(score: m.score, size: 34)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PEtelDayGrid.spoken(m))
        .accessibilityHint("Megnyitja az étkezést")
        .accessibilityAddTraits(.isButton)
    }

    private func facts(_ m: KVMeal) -> some View {
        Text("\(KVModel.time(m.hour)) · \(m.kcal) kcal").foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
    }

    /// The three macros stay near the default size and step out at accessibility sizes: the spoken label carries them.
    @ViewBuilder private func macros(_ m: KVMeal) -> some View {
        if !typeSize.isAccessibilitySize {
            HStack(spacing: 8) {
                macro("bolt.fill", m.p, .protein)
                macro("leaf.fill", m.c, .carbs)
                macro("drop.fill", m.f, .fat)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }

    /// One macro: its icon in its hue and the grams (the icon says which; the spoken label says it in words).
    private func macro(_ symbol: String, _ grams: Int, _ hue: PCHue) -> some View {
        HStack(spacing: 2) {
            PCSymbol(symbol).foregroundStyle(hue.text)
            Text("\(grams)").monospacedDigit().foregroundStyle(PC.ink2)
        }
        .fixedSize()
    }
}
