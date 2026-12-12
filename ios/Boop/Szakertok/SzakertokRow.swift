import SwiftUI
import BoopCore
import BoopDesign

/// „Szakértők” on Ma: the compact card (mezo-r36n9.400, replacing the full-width carousel of mezo-r36n9.362). The
/// card's head opens „Boop szakértői”; „Most jön” and „+N további ma” open today's cards in a sheet.
struct SzakertokRow: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false
    @State private var todayOpen = false
    @Environment(RitmusRouter.self) private var router: RitmusRouter?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let today = store.today {
                SzakertokMaCard(cards: today.cards, errorLine: store.errorLine,
                                onOpenPage: { pageOpen = true }, onOpenToday: { todayOpen = true },
                                onTick: { did in Task { await store.tick(did: did) } },
                                onCheckin: router.map { r in { r.open(.checkin) } })
                // the card's sky stays night in the light look, so its words stay light; the Graphite look has no
                // deep card here — the block sits open on the canvas in the page's own mode
                .environment(\.colorScheme, VKLook.current.grafit ? scheme : .dark)
                // the open band runs off both edges: its zoom source has no rounded clip, and it reaches past the page's margin
                .vkZoomSource(Self.zoom, radius: MaLayout.form(.szakertok) == .open ? 0 : VK.cardRadius)
                .padding(.horizontal, MaLayout.form(.szakertok) == .open ? -16 : 0)
            } else if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 4)
            }
        }
        .navigationDestination(isPresented: $pageOpen) {
            SzakertokPage(store: store, onClose: { pageOpen = false }).vkZoomPage(Self.zoom).vkPage()
        }
        .sheet(isPresented: $todayOpen) {
            SzakertokTodaySheet(store: store, onAll: { todayOpen = false; pageOpen = true },
                                onCheckin: router.map { r in { todayOpen = false; r.open(.checkin) } })
                .vkSheetStyle([.large])
        }
        .task { await store.load() }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        .task { if UserDefaults.standard.bool(forKey: "szakertokToday") { todayOpen = true } }
        #endif
    }
}

/// „Ma a szakértőktől” — today's cards, one full-width card per swipe with the dots under it, every answer and
/// decision as before (mezo-r36n9.362).
struct SzakertokTodaySheet: View {
    let store: SzakertokStore
    let onAll: () -> Void
    var onCheckin: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(HabitStore.self) private var szokasok: HabitStore?
    /// „Megtartom" opens the habit wizard pre-filled (spec §4.10); the experiments that made it into a chain.
    @State private var keepWizard: SzWizardLaunch?

    /// One height for the carousel: a tick card with its extra measurement row needs more room than the others.
    private func height(of cards: [SzCardData]) -> CGFloat {
        if cards.contains(where: { $0.kind == .tick && $0.ask != nil }) { return 470 }
        if cards.contains(where: { $0.kind == .waiting && !$0.ready }) { return 440 }
        // a long opinion or prediction sentence gets a taller card rather than a cramped one
        if cards.contains(where: { ($0.body?.count ?? 0) > 110 }) { return 420 }
        return 360
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Ma a szakértőktől").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Kész") { dismiss() }.font(.headline).foregroundStyle(VK.ink)
            }
            .padding(.horizontal, 20).padding(.top, 22)
            if let today = store.today {
                VKSceneCarousel(items: today.cards, height: height(of: today.cards), fullBleed: true) { card in
                    SzCardView(card: card,
                               decision: card.experimentId.flatMap { store.decisions[$0] },
                               builtIn: SzokasokFeature.enabled && szokasok != nil ? card.experimentId.map { szokasok?.builtInExperiments.contains($0) ?? false } : nil,
                               onAnswer: { answer in
                                   if let id = card.claimId { Task { await store.answer(claimID: id, kind: answer) } }
                               },
                               onTick: { did in Task { await store.tick(did: did) } },
                               onMeasure: { value in Task { await store.measure(value) } },
                               onDecide: { decision in
                                   if let id = card.experimentId { Task { await store.decide(experimentID: id, decision) } }
                                   if decision == .keep, SzokasokFeature.enabled, let szokasok, let title = card.title {
                                       let d = HabitDraft.kept(title: title, hints: [card.metricLabel, card.body].compactMap { $0 },
                                                               chains: szokasok.chains)
                                       keepWizard = SzWizardLaunch(draft: d, experimentId: card.experimentId,
                                                                   keepsDraft: szokasok.drafts?.load() == nil)
                                   }
                               },
                               onAll: onAll,
                               onCheckin: onCheckin)
                        .padding(.horizontal, 16)
                }
            }
            if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 20)
            }
            Spacer(minLength: 0)
        }
        .fullScreenCover(item: $keepWizard) { l in
            if let szokasok {
                SzokasVarazslo(store: szokasok, draft: l.draft, onClose: { keepWizard = nil },
                               onSaved: { if let id = l.experimentId { szokasok.markBuiltIn(id) } },
                               keepsDraft: l.keepsDraft)
            }
        }
    }
}
