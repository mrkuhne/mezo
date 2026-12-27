import SwiftUI
import BoopCore
import BoopDesign

// mezo-r36n9.421.24 — the area's two shared doors. Every place that opens Keretem or the unlock sheet goes through
// one of these, so with the new look on each of them lands on the Porcelán screen, and with it off on today's.

/// Keretem as a sheet's content, in the look that is on.
struct KeretemSheet: View {
    let store: CreditStore

    var body: some View {
        PKeretemPage(store: store).pcSheetStyle([.large])
    }
}

/// The unlock moment („Ez 1,0 kredit”) as a sheet's content, in the look that is on.
struct CreditUnlockDoor: View {
    let denial: CreditDenial
    let storeEnabled: Bool
    let what: String
    let why: String
    var onUnlock: () -> Void = {}

    var body: some View {
        PCreditUnlockSheet(denial: denial, storeEnabled: storeEnabled, what: what, why: why, onUnlock: onUnlock)
            .pcSheetStyle([.height(PCreditUnlockSheet.height), .large])
    }
}
