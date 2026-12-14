import SwiftUI
import BoopCore
import BoopDesign

/// Page-local pieces of the Étel page, in the kit's voice (the kit has no meal-with-a-photo card, no job card).

/// The object that stands for a meal slot.
func mentaMealObject(_ slot: String) -> String {
    switch slot {
    case "breakfast": "breakfast"
    case "dinner": "dinner"
    case "snack": "snack"
    case "drink": "glass"
    default: "bowl"   // "plate" is the gym weight plate
    }
}

/// A logged meal in the rail: its photo (when it has one) or its object, name, time, kcal, the server's score chip.
struct MentaEtelMealCard: View {
    let meal: KajaMeal
    let time: String
    var photo: UIImage? = nil
    let action: () -> Void

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            VStack(alignment: .leading, spacing: MT.s2) {
                ZStack {
                    if let photo {
                        Color.clear.frame(maxWidth: .infinity).frame(height: 92)
                            .overlay { Image(uiImage: photo).resizable().scaledToFill() }
                            .clipShape(.rect(cornerRadius: 18, style: .continuous))
                            .accessibilityHidden(true)
                    } else {
                        MTObject(name: mentaMealObject(meal.slot), size: 74)
                            .frame(maxWidth: .infinity).frame(height: 92)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if let s = meal.score { MTChip(text: "\(s)", ink: .leaf).padding(6) }
                }
                Text(meal.name).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                Text("\(time) · \(etelSlotLabel(meal.slot))").font(MT.caption).foregroundStyle(MT.ink3).lineLimit(1)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(huInt(meal.kcal)).font(MT.num).foregroundStyle(MT.ink).monospacedDigit()
                    Text("kcal").font(MT.caption).foregroundStyle(MT.ink2)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 30)
            }
            .padding(MT.s3)
            .frame(width: 160, alignment: .leading)
            .mtMilk(radius: 24)
            .contentShape(.rect(cornerRadius: 24))
        }
        .mtPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time), \(meal.name), \(meal.kcal) kilokalória" + (meal.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityAddTraits(.isButton)
    }
}

/// A background meal analysis (waiting, ready, failed, photo waiting) as a slab with its own actions.
struct MentaEtelJobCard: View {
    let card: PendingDraft
    let online: Bool
    let onAction: (PendingCardAction, PendingDraft) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MT.s3) {
            HStack(spacing: MT.s3) {
                MTObject(name: object, size: 38, grounded: false)
                    .frame(width: 52, height: 52)
                    .background(MT.milkStrong, in: .rect(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(heading).font(MT.over).tracking(1.4).foregroundStyle(MT.leafText)
                    Text(kajaJobTitle(card)).font(MT.bodyStrong).foregroundStyle(MT.ink).lineLimit(2)
                    Text(kajaJobLine(card, online: online)).font(MT.caption).foregroundStyle(MT.ink3).lineLimit(3)
                }
                Spacer(minLength: 0)
                if case .waiting = card.state, online { ProgressView().tint(MT.leafText) }
            }
            HStack(spacing: MT.s2) { actions }
        }
        .padding(MT.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mtMilk()
        .accessibilityElement(children: .contain)
    }

    private var object: String {
        switch card.state {
        case .waiting: "hourglass"
        case .ready: "bowl"
        case .failed: "bell"
        case .photoWaiting: "camera"
        }
    }

    private var heading: String {
        switch card.state {
        case .waiting: online ? "ATLAS ELEMZI" : "A TELEFONON VAN"
        case .ready: "KÉSZ · JÓVÁHAGYÁSRA VÁR"
        case .failed: "NEM SIKERÜLT"
        case .photoWaiting: "FOTÓ FELTÖLTÉSE"
        }
    }

    @ViewBuilder private var actions: some View {
        switch card.state {
        case .waiting:
            icon("xmark", "Elvetem", .quiet) { onAction(.discard, card) }
        case .ready:
            icon("chevron.right", "Megnézem", .soft) { onAction(.edit, card) }
            icon("xmark", "Elvetem", .quiet) { onAction(.discard, card) }
        case .failed:
            icon("arrow.clockwise", "Újra", .soft) { onAction(.retry, card) }
            icon("xmark", "Elvetem", .quiet) { onAction(.discard, card) }
        case .photoWaiting:
            icon("arrow.up", "Fotó feltöltése", .soft) { onAction(.retryPhoto, card) }
        }
    }

    private func icon(_ symbol: String, _ label: String, _ kind: MTIconPill.Kind, _ action: @escaping () -> Void) -> some View {
        MTIconPill(symbol: symbol, label: label, kind: kind, action: action)
    }
}

/// A goal as a bar: value against the day's goal, a limit turning berry when over. `nil` value = „nincs adat".
struct MentaEtelGoalBar: View {
    let goal: KVGoal

    var body: some View {
        MTBar(label: goal.name + (goal.own ? " · saját cél" : ""),
              value: valueText,
              fraction: goal.value.map { goal.goal > 0 ? min($0 / goal.goal, 1) : 0 },
              ink: ink)
    }

    private var ink: MTInk {
        guard let v = goal.value else { return .neutral }
        if goal.kind == .limit { return v > goal.goal ? .berry : .leaf }
        return .leaf
    }

    private var valueText: String {
        guard let v = goal.value else { return "nincs adat" }
        return "\(Self.num(v)) / \(Self.num(goal.goal)) \(goal.unit)"
    }

    static func num(_ v: Double) -> String {
        v >= 100 || v == v.rounded() ? "\(Int(v.rounded()))" : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}

/// One quality factor as a tappable bar: signed points, never-sent factors dimmed with a dash.
struct MentaEtelFactorRow: View {
    let factor: KVFactor
    let action: () -> Void

    var body: some View {
        Button { MTHaptic.tick(); action() } label: {
            HStack(spacing: MT.s3) {
                Image(systemName: factor.icon).font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(factor.hasData ? ink.text : MT.ink3)
                    .frame(width: 32, height: 32).background(factor.hasData ? ink.soft : MT.track, in: .circle)
                    .accessibilityHidden(true)
                MTBar(label: factor.name, value: valueText, fraction: fraction, ink: ink)
                MTChevron()
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
            .opacity(factor.hasData ? 1 : 0.6)
        }
        .mtPressable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(factor.name)
        .accessibilityValue(factor.hasData ? "\(valueText) pont" : "nincs adat")
        .accessibilityAddTraits(.isButton)
    }

    private var ink: MTInk { factor.points < 0 || (factor.isLimit && factor.points != 0) ? .berry : .leaf }

    private var fraction: Double? {
        guard factor.hasData, factor.max > 0 else { return nil }
        return min(1, abs(factor.points) / factor.max)
    }

    private var valueText: String {
        guard factor.hasData else { return "–" }
        let r = Int(factor.points.rounded())
        return r > 0 ? "+\(r)" : r < 0 ? "−\(abs(r))" : "0"
    }
}
