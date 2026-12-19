import Foundation

/// The Szokások release switch (spec 2026-12-11 §8): the Ma card, the room and the wizard hide behind it until the
/// release flips `defaultOn`. `-szokasokEnabled YES|NO` overrides it on a test launch.
enum SzokasokFeature {
    static let defaultOn = true
    static var enabled: Bool {
        let d = UserDefaults.standard
        return d.object(forKey: "szokasokEnabled") == nil ? defaultOn : d.bool(forKey: "szokasokEnabled")
    }
    /// Until the reminders arrive (S2) the evening chain leads Ma from this time.
}

import BoopCore

/// One wizard launch: a resumed, a fresh or an editing draft.
struct SzWizardLaunch: Identifiable {
    let id = UUID()
    let draft: HabitDraft
    /// A kept Szakértők experiment this launch builds into a chain.
    var experimentId: String? = nil
    /// false when he already has a half-done habit draft this launch must not replace.
    var keepsDraft = true

    /// The half-done draft if there is one, else a fresh one in the given (or the morning) chain.
    @MainActor static func new(_ store: HabitStore, chainKey: String? = nil) -> SzWizardLaunch {
        if let d = store.drafts?.load(), d.editingDefId == nil, chainKey == nil || d.chainKey == chainKey {
            return SzWizardLaunch(draft: d)
        }
        let key = chainKey ?? store.chains.first { $0.hue == .morning && $0.isActive }?.key ?? store.chains.first?.key ?? "MORNING"
        var d = HabitDraft(chainKey: key)
        d.step = chainKey == nil ? 1 : 2
        return SzWizardLaunch(draft: d)
    }
}

extension SzWizardLaunch {
    /// „Boop / Atlas javasol": an idea becomes a draft at the anchor step with its act, anchor and celebration, in the
    /// idea's own chain when he has it, else in the chain he picked. Both looks' sheets hand over through here.
    static func suggestion(_ s: SzSuggestion, pickedChain: String, chains: [SzChainView]) -> SzWizardLaunch {
        let key = chains.contains { $0.key == s.chainKey } ? (s.chainKey ?? pickedChain) : pickedChain
        var d = HabitDraft(chainKey: key)
        d.step = 2
        d.act = s.title
        if let a = s.anchorCopy, !a.isEmpty { d.anchor = .own(a) }
        if let c = s.celebration, !c.isEmpty { d.celebration = c }
        return SzWizardLaunch(draft: d)
    }
}
