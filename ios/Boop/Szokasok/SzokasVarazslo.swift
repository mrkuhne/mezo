import SwiftUI
import BoopCore
import BoopDesign

/// The habit wizard (spec 2026-12-11 §4.4, look = spike round 3): lánc · horgony · pici tett · nehézség · pipálás ·
/// ünneplés · vállalom. Every step is saved to the draft, so closing it keeps what he typed.
struct SzokasVarazslo: View {
    let store: HabitStore
    @State var draft: HabitDraft
    var onClose: () -> Void
    /// Called once the habit is saved (before the cover closes).
    var onSaved: () -> Void = {}
    /// false: closing leaves the saved half-done draft alone (a kept experiment must not overwrite his own draft).
    var keepsDraft = true

    @State private var ownAnchor = ""
    @State private var ownCheer = ""
    @State private var vowed = false
    @State private var vowBurst = 0
    @State private var landed = false
    @State private var scrolling = false
    @State private var vow = SzWizardSave()
    @State private var saved = 0
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    let count = SzWizardRules.count

// MARK: Body

    /// **The wizard's door**: every caller opens the wizard through this view, so with „Új kinézet" on every entry
    /// lands on Porcelán's step pages (row 29b); off, the classic wizard below, unchanged.
    var body: some View {
        PSzokasVarazslo(store: store, draft: $draft, onClose: onClose, onSaved: onSaved, keepsDraft: keepsDraft)
    }

}

extension HabitDraft {
    /// A draft that edits an existing habit: opens at „Vállalom" with its fields.
    static func editing(_ h: SzHabitView, chainKey: String, chain: SzChainView? = nil) -> HabitDraft {
        var d = HabitDraft(chainKey: chainKey)
        d.step = 7; d.editingDefId = h.defId; d.act = h.title; d.celebration = h.celebration ?? ""
        if let k = h.anchorKey { d.anchor = .habit(k) } else if let a = h.anchorCopy, !a.isEmpty { d.anchor = .own(a) }
        else if let c = chain, let i = c.habits.firstIndex(of: h), i > 0 { d.anchor = .habit(c.habits[i - 1].key) }
        d.tick = h.derived ? .derived(h.metric) : .manual
        return d
    }
}
