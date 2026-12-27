import SwiftUI
import BoopCore
import BoopDesign

extension RTJovahagy {
    /// The recap line for „Láncaid".
    @MainActor static func lancaidLine(_ draft: RutinDraft, store: HabitStore?) -> (String, String) {
        guard let plan = LancaidProposal.plan(choice: draft.lancaid, goal: draft.goal, existing: store?.chains ?? [],
                                              resting: store?.restingMetrics ?? []) else {
            return ("Szokásláncok: most nem", draft.lancaid == .skip ? "kihagytad, a Szokások szobában bármikor" : "minden megvan bennük")
        }
        let n = (plan.morning + plan.evening).filter(\.isNew).count
        return ("Szokásláncok: \(n) új szokás", (plan.morning + plan.evening).filter(\.isNew).map(\.title).joined(separator: ", "))
    }
}
