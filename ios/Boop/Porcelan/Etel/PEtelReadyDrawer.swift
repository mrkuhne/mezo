import SwiftUI
import BoopCore
import BoopDesign

/// The drawer that rises on the Étel page when a background meal analysis is ready (mezo-r36n9.421.5): the same
/// words and the same two choices as `KajaReadyDrawer`, in Porcelán, signed by Atlas (the old one still says Boop).
struct PEtelReadyDrawer: View {
    let card: PendingDraft
    let onOpen: () -> Void
    let onLater: () -> Void

    var body: some View {
        // scrolls only when large text makes it taller than the drawer
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                PCAtlasMark(size: 30)
                Text("ATLAS · KÉSZ").font(PCFont.display(11, .semibold, relativeTo: .caption2)).tracking(2.4)
                    .foregroundStyle(PC.actionText)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas, kész")
            Text("Kész a naplózás — megnézed?").font(PCFont.group).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true)
            if case .ready(let d) = card.state {
                Text("\(etelSlotLabel(d.slot)) · \(draftTitle(d)) · \(kajaReadySummary(d)).")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                PCPrimaryButton("Megnézem", action: onOpen)
                PCSecondaryButton("Később", action: onLater)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
