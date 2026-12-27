import SwiftUI
import BoopCore
import BoopDesign

// „Mit tud rólam Boop” (mezo-r36n9.319) — the shelves page: „Így ismerlek”, the „Igaz még?” review entry, fresh / most
// used shelves, one shelf of group tiles per topic, „Még nem kellett” and the people. Look = spike rounds 2–3.

/// The row in the account sheet and the chat settings that opens the page full-screen.
struct TudasEntryRow: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @State private var open = false

    var body: some View {
        if store != nil {
            Button { open = true } label: {
                HStack(spacing: 12) {
                    VKGlossIcon(symbol: "brain", hue: VK.alvas, size: 22, art: "ikon-memory")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mit tud rólam Boop").font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                        Text("Amit megjegyeztem rólad, és hol használom").font(.footnote).foregroundStyle(VK.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink3)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background { VKCardBackground(radius: 20) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fullScreenCover(isPresented: $open) { TudasScreen() }
        }
    }
}

/// Which group the deck shows, and on which fact it opens.
struct TudasDeckTarget: Equatable {
    let groupID: String
    let startFactID: String?
}

struct TudasScreen: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var deck: TudasDeckTarget?
    @State private var reviewing = false
    @State private var toast: String?
    /// Everything forgotten in the open undo window: „Visszavonom” takes all of it back (a double tap may hit two rows).
    @State private var lastForgotten: [TudasForgotten] = []
    @State private var forgetCount = 0
    var initialDeck: TudasDeckTarget?

    /// The door of the area (Átépítés 6, `mezo-r36n9.421.35`): every entry opens `TudasScreen`, so with the new look on
    /// each of them lands on the Porcelán page; off, this screen as it always was.
    var body: some View {
        PTudasScreen(initialDeck: initialDeck)
    }

}

