import SwiftUI
import BoopCore
import BoopDesign

/// **The food goals in Porcelán** (row 12, `mezo-r36n9.421.17`): the same three groups, numbers and rule as
/// `KajaGoalsPage`. While the Rutin is on, the goals are set there, so the rows are read (pressed-in wells) and one
/// line says where to change them; with the Rutin off every row has a pencil that opens the goal's editor.
struct PEtelGoalsPage: View {
    let model: KVModel
    let onClose: () -> Void
    let onSet: (String, Double?) async -> Bool
    @State private var editing: KVGoal?

    /// Goals and limits are set in the Rutin while it is on (spec §7), as on the old page.
    private var inRutin: Bool { RutinFeature.enabled }

    var body: some View {
        PEtelBackPage(title: "Étel-célok", scene: "cel", onClose: onClose) {
            Text("A célokat a korod, a súlyod és az edzésnapjaid alapján számoljuk az európai ajánlásból."
                 + (inRutin ? " A Rutinban módosítod őket." : " Bármelyiket átírhatod."))
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            group("Energia és makrók", model.goalsEnergy)
            group("Érd el", model.goalsTarget)
            group("Ne lépd túl", model.goalsLimit)
        }
        .sheet(item: $editing) { g in
            PEtelGoalEditor(goal: g, onSet: onSet) { editing = nil }
                .pcSheetStyle()
        }
        #if DEBUG
        // stills: `-pEtelGoalEdit <key>` opens that goal's editor (even with the Rutin on, to look at it)
        .task {
            guard let key = UserDefaults.standard.string(forKey: "pEtelGoalEdit") else { return }
            try? await Task.sleep(for: .seconds(0.8))
            editing = (model.goalsEnergy + model.goalsTarget + model.goalsLimit).first { $0.key == key }
        }
        #endif
    }

    @ViewBuilder private func group(_ title: String, _ goals: [KVGoal]) -> some View {
        if !goals.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                PCGroupHead(title)
                if inRutin {
                    PCWell(padding: 0, radius: PC.tileRadius) { rows(goals) }
                } else {
                    PCTray { rows(goals) }
                }
            }
        }
    }

    private func rows(_ goals: [KVGoal]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(goals.enumerated()), id: \.element.id) { i, g in
                if i > 0 { PCRule(inset: 18) }
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        PEtelGoalRow(goal: g)
                        if g.own {
                            Text("Automatikus: \(KVGoalEditor.fmt(g.auto)) \(g.unit)").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(g.own ? "" : "Automatikusan számolva")
                    if !inRutin {
                        PCRoundButton("pencil", label: "\(g.name) célját átírom", size: 38) { editing = g }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        }
    }
}

/// One goal's number in Porcelán: the ruler (a tap on the number types it), the computed value under it, „Mentem" as
/// the sheet's one action, and the way back to the computed goal when it is his own. No scene: a small number editor
/// (`kanon.md` §6). The same save as `KVGoalEditor`, water in litres on screen and millilitres to the server.
struct PEtelGoalEditor: View {
    let goal: KVGoal
    let onSet: (String, Double?) async -> Bool
    let onDone: () -> Void
    @State private var value: Double
    @State private var saving = false

    init(goal: KVGoal, onSet: @escaping (String, Double?) async -> Bool, onDone: @escaping () -> Void) {
        self.goal = goal; self.onSet = onSet; self.onDone = onDone
        _value = State(initialValue: goal.goal)
    }

    private var scale: Double { goal.unit == "l" ? 1000 : 1 }
    private var step: Double { PEtelGoalScale.step(unit: goal.unit, auto: goal.auto) }

    var body: some View {
        PCSheetPage(goal.name, onClose: onDone) {
            PCScale(label: "Új cél, \(goal.unit)", value: value, step: step,
                    range: PEtelGoalScale.range(goal: goal.goal, auto: goal.auto, step: step), hue: .food,
                    format: { "\(KVGoalEditor.fmt($0)) \(goal.unit)" },
                    onChange: { value = $0 },
                    onSet: { text in if let v = PEtelGoalScale.parse(text) { value = v } })
            PCSheetNote("Automatikusan: \(KVGoalEditor.fmt(goal.auto)) \(goal.unit)")
            if goal.own {
                PCSecondaryButton("Vissza az automatikusra") {
                    Task { saving = true; if await onSet(goal.key, nil) { onDone() }; saving = false }
                }
                .disabled(saving)
            }
        } foot: {
            // nothing to save until the number differs from the goal (the old editor was off until he typed one)
            PCSheetFoot("Mentem", busy: saving, disabled: value <= 0 || abs(value - goal.goal) < step / 2) {
                Task { saving = true; if await onSet(goal.key, value * scale) { onDone() }; saving = false }
            }
        }
    }
}

/// The goal editor's ruler: a step that fits the unit, a range that holds the goal and the computed value with room
/// above, and a typed number read with a comma.
enum PEtelGoalScale {
    static func step(unit: String, auto: Double) -> Double {
        switch unit {
        case "kcal": return 10
        case "l": return 0.1
        default: return auto < 10 ? 0.1 : 1
        }
    }

    static func range(goal: Double, auto: Double, step: Double) -> ClosedRange<Double> {
        let top = (max(goal, auto, step) * 3 / step).rounded(.up) * step
        return step...top
    }

    static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)).flatMap { $0 > 0 ? $0 : nil }
    }
}
