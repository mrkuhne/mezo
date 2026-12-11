import SwiftUI
import BoopCore
import BoopDesign

/// „Szakértők” — Boop speaks, each card names the expert it speaks for. One full-width card per swipe, dots under
/// (mezo-r36n9.362). The title with its chevron opens „Boop szakértői”.
struct SzakertokRow: View {
    let store: SzakertokStore
    @State private var pageOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?

    /// One height for the carousel: a tick card with its extra measurement row needs more room than the others.
    private func height(of cards: [SzCardData]) -> CGFloat {
        if cards.contains(where: { $0.kind == .tick && $0.ask != nil }) { return 470 }
        if cards.contains(where: { $0.kind == .waiting && !$0.ready }) { return 440 }
        // a long opinion or prediction sentence gets a taller card rather than a cramped one
        if cards.contains(where: { ($0.body?.count ?? 0) > 110 }) { return 420 }
        return 360
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { pageOpen = true } label: {
                HStack(spacing: 6) {
                    Text("Szakértők").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink3)
                    Spacer(minLength: 0)
                }
                .padding(.top, 14).padding(.horizontal, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint("Megnyitja Boop szakértőinek oldalát")
            if let today = store.today {
                VKSceneCarousel(items: today.cards, height: height(of: today.cards), fullBleed: true) { card in
                    SzCardView(card: card,
                               decision: card.experimentId.flatMap { store.decisions[$0] },
                               onAnswer: { answer in
                                   if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                               },
                               onTick: { did in Task { await store.tick(did: did) } },
                               onMeasure: { value in Task { await store.measure(value) } },
                               onDecide: { decision in
                                   if let id = card.experimentId { Task { await store.decide(experimentID: id, decision) } }
                               },
                               onAll: { pageOpen = true },
                               onCheckin: router.map { r in { r.open(.checkin) } })
                        .padding(.horizontal, 16)
                }
            }
            if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
        }
        .fullScreenCover(isPresented: $pageOpen) { SzakertokPage(store: store, onClose: { pageOpen = false }) }
        .task { await store.load() }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        #endif
    }
}
