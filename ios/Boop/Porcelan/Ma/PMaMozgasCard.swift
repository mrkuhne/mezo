import SwiftUI
import BoopCore
import BoopDesign

/// „Mozgást észleltem" on Ma (mezo-r36n9.547): Atlas noticed a stretch of movement and asks once. White and quiet, the
/// doors' skeleton (clay icon, name, one line) with the two answers under it; the page's filled button stays the lead's.
struct PMaMozgasCard: View {
    let movement: DetectedMovement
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
                    PCObject("pc-ico-walk", fallback: "figure.walk", hue: .load, size: 56, plinth: false).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Mozgást észleltem").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(movement.when(now: now)).font(PCFont.body).foregroundStyle(PC.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mozgást észleltem, \(movement.spokenWhen(now: now))")
                answers {
                    PCSecondaryButton("Mi volt ez?", action: onAnswer)
                        .accessibilityHint("Megadod, mit mozogtál")
                    PCSecondaryButton("Nem edzés volt", action: onDismiss)
                        .accessibilityHint("Elteszi a kérdést, nem kérdezi újra")
                }
                // one line each: past accessibility3 the longer answer no longer fits the SE
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
