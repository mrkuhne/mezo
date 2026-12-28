import SwiftUI
import BoopCore
import BoopDesign

/// „Mozgást észleltem" on Ma (mezo-r36n9.547): Atlas noticed a stretch of movement and asks once. White and quiet, the
/// doors' skeleton (clay icon, name, day and clock times, its three numbers) with the two answers under it; the page's filled button stays the lead's.
struct PMaMozgasCard: View {
    let movement: DetectedMovement
    /// How many more wait behind this one.
    var more = 0
    let onAnswer: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let now = BoopClock.now()
        let head = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        let answers = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        PCTile {
            VStack(alignment: .leading, spacing: 14) {
                head {
                    PCObject("pc-ico-run", fallback: "figure.walk", hue: .load, size: 56, plinth: false).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mozgást észleltem").font(PCFont.tile).foregroundStyle(PC.ink)
                            Text(movement.shownWhen(now: now)).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).monospacedDigit()
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        PMaMozgasFacts(movement: movement)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mozgást észleltem, \(movement.spokenWhen(now: now)), \(movement.spokenFacts)")
                answers {
                    PCSecondaryButton("Mi volt ez?", action: onAnswer)
                        .accessibilityHint("Megadod, mit mozogtál")
                    PCSecondaryButton("Nem edzés volt", action: onDismiss)
                        .accessibilityHint("Elteszi a kérdést, nem kérdezi újra")
                }
                // one line each: past accessibility3 the longer answer no longer fits the SE
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                if more > 0 {
                    Text("Ezután még \(more) mozgásról kérdezek").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Length, average pulse and energy as three small pressed-in pills, each in its own colour (owner, 2026-12-27); what was
/// not measured has no pill. The day and the clock times stand above
/// them (owner, 2026-12-28: with several in a day he could not tell which one it is).
private struct PMaMozgasFacts: View {
    let movement: DetectedMovement

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { pills }
            VStack(alignment: .leading, spacing: 6) { pills }
        }
    }

    @ViewBuilder private var pills: some View {
        pill("\(movement.minutes) perc", hue: .sleep)
        if let hr = movement.avgHr { pill("\(hr)", icon: "pc-ico-heart", hue: .load) }
        if let kcal = movement.kcal { pill("\(kcal) kcal", hue: .food) }
    }

    private func pill(_ text: String, icon: String? = nil, hue: PCHue) -> some View {
        HStack(spacing: 4) {
            if let icon { PCObject(icon, fallback: "heart.fill", hue: hue, size: 18, plinth: false) }
            Text(text).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(hue.text)
        }
        .lineLimit(1).fixedSize()
        .padding(.horizontal, 10).frame(minHeight: 30)
        .background { PCPressed(radius: 15, tint: hue) }
    }
}
