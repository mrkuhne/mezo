import SwiftUI
import BoopCore

/// mezo-r36n9.458: keeps the credit counter current — on open and on every return to the foreground. Gated actions
/// and saved captures refresh it themselves when they answer.
struct CreditTriggers: View {
    let store: CreditStore
    @Environment(\.scenePhase) private var phase
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?

    var body: some View {
        Color.clear
            .task { await store.refresh() }
            .onChange(of: phase) { _, now in
                if now == .active { Task { await store.refresh() } }
            }
            // a saved log earns silently on the server; the counter rolls up when it re-reads
            .onChange(of: ritmus?.deliveredTick) { Task { await store.refresh() } }
            .onChange(of: ritmus?.shellMealTick) { Task { await store.refresh() } }
            .onChange(of: ritmus?.edzesTick) { Task { await store.refresh() } }
            .accessibilityHidden(true)
    }
}
