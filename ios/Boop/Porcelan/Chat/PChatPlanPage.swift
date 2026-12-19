import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Átépítés 3b · a recept és a heti menü oldala (`mezo-r36n9.421.20`)
//
// What does not fit a phone card, on a page of its own: a proposed recipe (servings, every ingredient with its amount,
// the steps) or a proposed week (every day's meals). The chat's own page: it opens from the plan card's „Megnézem"
// and writes nothing until the round button at the bottom. The canon's sheet, neutral (#274); the food's marks wear
// honey. A recipe page has no character on purpose (`kanon.md` §6); the week has the planner with his calendar.
// Same content and edits as `ChatPlanPage`, one to one.

struct PChatPlanPage: View {
    let action: ChatAction
    let now: Date
    @Binding var payload: ChatActionPayload
    let online: Bool
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let t = ChatActionText(action, payload: payload, now: now) {
            PCSheetPage(t.kind == .recipe ? t.value : "Heti menü", scene: t.kind == .recipe ? nil : "naptar",
                        onClose: { dismiss() }) {
                if t.kind == .recipe { recipe(t) } else { week(t) }
            } foot: {
                PCSheetFoot(t.confirm, disabled: !online,
                            problem: online ? nil : "Nincs net. Amint visszajön, itt folytathatod.", action: onConfirm)
            }
        }
    }

    // MARK: Recipe

    @ViewBuilder private func recipe(_ t: ChatActionText) -> some View {
        let per = Double(t.servings)
        PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("kb.").font(.title3.weight(.medium)).foregroundStyle(PC.ink2)
                    Text("\(Int((t.kcal / per).rounded()))").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(PC.ink).contentTransition(.numericText())
                    Text("kcal egy adag").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                }
                .accessibilityElement(children: .combine)
                PChatMacros(protein: t.protein / per, carbs: t.carbs / per, fat: t.fat / per)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        PCStepper(label: "Adag", value: "\(t.servings)", onDown: { servings(t, -1) }, onUp: { servings(t, 1) })
        group("Hozzávalók")
        PCTray {
            ForEach(Array(t.foods.enumerated()), id: \.element.id) { i, f in
                if i > 0 { PCRule() }
                PChatAmountRow(name: f.name, amount: f.amountText, changed: t.changed("item:" + f.name), onDown: {
                    // below one step the ingredient leaves the recipe
                    payload = f.amount - f.step > 0 ? ChatActionText.setting(payload, food: f.id, amount: f.amount - f.step)
                        : ChatActionText.removing(payload, food: f.id)
                }, onUp: { payload = ChatActionText.setting(payload, food: f.id, amount: f.amount + f.step) })
            }
        }
        group("Így készül")
        PCWell(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(t.steps.enumerated()), id: \.offset) { i, s in
                    if i > 0 { PCRule(inset: 52) }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("\(i + 1)").font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PCHue.food.text)
                            .frame(minWidth: 24, alignment: .leading)
                        Text(s).font(.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// The amounts follow the servings, so one serving stays what it was.
    private func servings(_ t: ChatActionText, _ by: Int) {
        let next = min(12, max(1, t.servings + by))
        guard next != t.servings, let items = payload["items"]?.list else { return }
        let ratio = Double(next) / Double(t.servings)
        payload["items"] = .list(items.map { v in
            guard var o = v.object, let a = o["amount"]?.number else { return v }
            o["amount"] = .number((a * ratio * 100).rounded() / 100)
            return .object(o)
        })
        payload["servings"] = .number(Double(next))
    }

    // MARK: Week

    @ViewBuilder private func week(_ t: ChatActionText) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t.dates(t.text("weekStart"), days: 7)).font(PCFont.tile).foregroundStyle(PC.ink)
            Text("A jóváhagyás után kerül a napi tervedbe, és elkészül a bevásárlólista \(t.whole("shoppingCount") ?? 0) tétellel.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(t.menuDays) { d in
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(d.name).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        PCSymbol("flame.fill").font(.footnote).accessibilityHidden(true)
                        Text("kb. \(d.kcal) kcal").font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
                PCWell(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(d.meals.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { PCRule() }
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.slot).font(PCFont.label).foregroundStyle(PC.ink3)
                                    Text(m.name).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                                if m.changed { PCStatusPill("változott", hue: .load).fixedSize() }
                                Spacer(minLength: 8)
                                Text("\(m.kcal)").font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 11)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func group(_ s: String) -> some View {
        Text(s).font(PCFont.group).foregroundStyle(PC.ink).padding(.top, 6).accessibilityAddTraits(.isHeader)
    }
}

/// One ingredient on the recipe's tray: its name (and „változott"), its amount, round − / +. VoiceOver adjusts it
/// with a swipe, as `PCStepper`.
struct PChatAmountRow: View {
    let name: String
    let amount: String
    var changed = false
    let onDown: () -> Void
    let onUp: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if changed { PCStatusPill("változott", hue: .load).fixedSize() }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            HStack(spacing: 8) {
                PCRoundButton("minus", label: "Kevesebb", size: 36, action: onDown)
                Text(amount).font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                    .frame(minWidth: 62).contentTransition(.numericText())
                PCRoundButton("plus", label: "Több", size: 36, action: onUp)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + (changed ? ", változott" : "") + ": " + amount)
        .accessibilityAdjustableAction { d in
            switch d {
            case .increment: onUp()
            case .decrement: onDown()
            default: break
            }
        }
    }
}
