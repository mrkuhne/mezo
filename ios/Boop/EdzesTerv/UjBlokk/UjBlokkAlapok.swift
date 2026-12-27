import SwiftUI
import BoopCore
import BoopDesign

// Alapok (spike screens 2 / 2b): how many weeks, how long a session may last, the season's training days, and the
// muscle tiers — each raise checked against the server's heti keret; a raise that does not fit says why, inline.

enum UjBlokkAlapok {

    /// The muscles he sets a tier for, in body order: the landmark groups the plan is built from (core has no band).
    static let muscles = ["back", "chest", "shoulder", "biceps", "triceps", "quad", "ham", "glute", "calf"]

}

/// One muscle and the three-way tier switch: a fixed name column, so every row lines up at any width.
struct UjBlokkTierRow: View {
    let name: String
    let tier: MuscleTier
    var disabled: (MuscleTier) -> Bool = { _ in false }
    let set: (MuscleTier) -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(name).font(.subheadline).foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.8)
                .frame(width: 96, alignment: .leading)
            PlanTierSwitch(tier: tier, compact: true, disabled: disabled, set: set).frame(maxWidth: 240)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// Tartás · Építés · Hangsúly as one switch, the chosen one lit in its own colour; a raise the budget does not allow
/// is dimmed (a tap still answers, with the reason).
struct PlanTierSwitch: View {
    let tier: MuscleTier
    var compact = false
    var disabled: (MuscleTier) -> Bool = { _ in false }
    let set: (MuscleTier) -> Void
    private let all: [MuscleTier] = [.maintain, .grow, .emphasize]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(all, id: \.self) { item in
                let off = item != tier && disabled(item)
                Button { withAnimation(reduceMotion ? nil : .snappy) { set(item) } } label: {
                    Text(item.hungarian).font(.footnote.weight(.semibold))
                        .foregroundStyle(item == tier ? VK.ground : (off ? VK.ink3.opacity(0.6) : VK.ink2))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { if item == tier { Capsule().fill(item == .maintain ? VK.fg : planTierColor(item)) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == tier ? .isSelected : [])
                .accessibilityHint(off ? "Most nem fér bele a heti keretbe" : "")
            }
        }
        .padding(compact ? 3 : 4)
        .background(Capsule().fill(VK.fg.opacity(0.07)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.10))))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

#if DEBUG
#else
#endif
