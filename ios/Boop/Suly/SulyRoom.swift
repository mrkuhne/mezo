import SwiftUI
import BoopCore
import BoopDesign

/// The Súly room (`mezo-r36n9.158`, owner 2026-11-24; new look S6 `mezo-r36n9.288.10`): a lit gold head whose ring
/// carries the pace score (how well the weight follows the season's plan), Ma · Test · Napló under it. Data: `SulyStore` — the season, the trend, the weigh-ins, the body samples.
struct SulyRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.closeRoom) private var closeRoom
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openPick) private var openPick
    @Environment(SulyStore.self) private var store: SulyStore?
    @SceneStorage("suly.tab") private var selected: String = "Ma"
    @State private var toast: String?
    @State private var info: SulyInfo?

    init() {
        #if DEBUG
        // Simulator review: `-sulyTab Test|Napló` opens the room on that tab.
        let preview = UserDefaults.standard.string(forKey: "sulyTab")
        _selected = SceneStorage(wrappedValue: preview ?? "Ma", "suly.tab")
        #endif
    }

    private var head: (headline: String, sentence: String) {
        if let store, store.snapshot != nil { let h = store.head; return (h.headline, h.sentence) }
        if let p = store?.problem {
            return ("A súlyodat most nem érem el", p == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.")
        }
        return ("A súlyod", "Töltöm a trendedet…")
    }

    var body: some View {
        let h = head
        let score = store?.score
        ScrollView {
            VStack(spacing: VK.gap) {
                hero(h, score: score)
                VStack(spacing: VK.gap) {
                    VKSegments(["Ma", "Test", "Napló"], selected: $selected)
                    switch selected {
                    case "Test": SulyTest(store: store, openInfo: { info = $0 }, ask: { openDestination(.chat) })
                    case "Napló": SulyNaplo(store: store, capture: { openPick(.quick(.weight)) })
                    default: SulyMa(store: store, openInfo: { info = $0 }, openEvad: { openDestination(.room(RoomEntry(.evad, tab: "Terv"))) },
                                    capture: { openPick(.quick(.weight)) }, ask: { openDestination(.chat) })
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .overlay(alignment: .top) { topButtons.padding(.horizontal, 16).padding(.top, 4) }
        .toolbar(.hidden, for: .navigationBar)
        .background(RoomSwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
        .vkToast($toast)
        // Opening the room reads again: the scale's morning weigh-in reaches the server through the Health sync, which
        // bumps no tick. A weigh-in queued on the phone is followed by the ring under this room (`weightTick`).
        .task { await store?.load(force: true) }
        // page-level presentation (boop-ios.md §9)
        .sheet(item: Binding(get: { [i = info] in i }, set: { info = $0 })) { i in
            VKSheetFrame(tone: .terheles, eyebrow: "Súly", title: i.title) {
                VKTintCard(hue: sulyGold) {
                    ((try? AttributedString(markdown: i.body, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))).map(Text.init)
                     ?? Text(i.body))
                        .font(.body).foregroundStyle(VK.ink.opacity(0.88)).lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .vkSheetStyle()
        }
        .preferredColorScheme(.dark)
    }

    /// Back on the left; refresh and „Súly rögzítése" on the right (the old head's two actions).
    private var topButtons: some View {
        HStack(spacing: 10) {
            VKCloseButton(symbol: "chevron.left", label: "Vissza") { if let closeRoom { closeRoom() } else { dismiss() } }
            Spacer()
            VKCloseButton(symbol: "arrow.clockwise", label: "Frissítés") { Task { await store?.load(force: true) } }
            VKCloseButton(symbol: "plus", label: "Súly rögzítése") { openPick(.quick(.weight)) }
        }
    }

    private func hero(_ h: (headline: String, sentence: String), score: Int?) -> some View {
        VStack(spacing: 12) {
            Text("Súly").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 58)
            // the app's one dial (owner 2026-12-07, `.288.16`)
            VKDialRing(value: score.map(Double.init), word: nil, hue: VKHue(strong: VK.terheles, light: sulyGold),
                       state: score == nil ? .nodata : .normal, size: 170, accessibilityName: "Ütem")
            .frame(height: 176)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(score.map { "Ütem: \($0) a százból — mennyire tartod az évad tervét" } ?? "Ütem: nincs évad vagy kevés a mérés")
            VStack(spacing: 4) {
                Text(h.headline).font(.title3.weight(.bold)).foregroundStyle(VK.ink).multilineTextAlignment(.center)
                if !h.sentence.isEmpty {
                    Text(h.sentence).font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20).padding(.bottom, 24)
        .background { VKHeroPanel(tone: score == nil ? .nodata : .terheles) }
    }
}
