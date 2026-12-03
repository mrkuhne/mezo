import SwiftUI
import RpgCore
import RpgDesign

/// Permissions → 60-day backfill. Used after the first weigh-in and from the Nap card.
struct ConnectFlow: View {
    let link: HealthLink
    var showsBack = false
    let onDone: () -> Void
    @State private var step: Step = .permissions
    enum Step { case permissions, backfill }

    var body: some View {
        Group {
            switch step {
            case .permissions:
                PermissionsStep(link: link, showsBack: showsBack, onSkip: onDone) {
                    // The RPG app uploads nothing (spec §5.6): no backfill runs, so its waiting step would never end.
                    guard HealthLink.uploads else { return onDone() }
                    step = .backfill
                    Task { await link.syncNow() }
                }
            case .backfill:
                BackfillStep(link: link, onDone: onDone)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }
}
