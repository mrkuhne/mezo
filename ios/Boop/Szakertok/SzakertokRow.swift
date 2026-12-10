import SwiftUI
import BoopCore
import BoopDesign

/// „Szakértők” — Boop speaks, each card names the expert it speaks for. One full-width card per swipe, dots under
/// (mezo-r36n9.362). The title with its chevron opens „Boop szakértői”.
struct SzakertokRow: View {
    let store: SzakertokStore
    @State private var pageOpen = false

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
                VKSceneCarousel(items: today.cards, height: 360, fullBleed: true) { card in
                    SzCardView(card: card,
                               onAnswer: { answer in
                                   if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                               },
                               onAll: { pageOpen = true })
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
