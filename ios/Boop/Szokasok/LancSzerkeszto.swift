import SwiftUI
import BoopCore
import BoopDesign

/// One chain's editor (spec §4.6): rename, pause, reorder (the „Miután …" anchors follow), edit or delete a habit,
/// „Új szokás ebbe a láncba". Every change goes to the server at once and the room refreshes.
struct LancSzerkeszto: View {
    let store: HabitStore
    let chainKey: String
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var armedDelete: String?
    @State private var busy = false
    @State private var wizard: SzWizardLaunch?

    private var chain: SzChainView? { store.chains.first { $0.key == chainKey } }

    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                if let c = chain {
                    head(c)
                    VStack(spacing: VK.gap) {
                        nameCard(c)
                        habitsCard(c)
                        VKButton("Új szokás ebbe a láncba") { wizard = SzWizardLaunch.new(store, chainKey: c.key) }
                        if let line = store.errorLine {
                            Text(line).font(.footnote).foregroundStyle(VK.worse).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                Color.clear.frame(height: 120)   // clear of the „Kérdezd Boopot" bar
            }
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top)
        .overlay(alignment: .topLeading) {
            VKCloseButton(symbol: "chevron.left", label: "Vissza") { dismiss() }.padding(.leading, 16).padding(.top, 8)
        }
        .navigationBarBackButtonHidden()
        .disabled(busy)
        .onAppear { title = chain?.title ?? "" }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
        .vkScheme()
    }

    private func head(_ c: SzChainView) -> some View {
        VStack(spacing: 10) {
            Spacer().frame(height: 56)
            VKGlossIcon(symbol: "circle", hue: c.hue.color, size: 26, art: c.hue.art).frame(width: 64, height: 64)
                .accessibilityHidden(true)
            Text("A lánc szerkesztése").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            Text(c.title).font(.largeTitle.weight(.bold)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
        }
        .padding(.bottom, 24).frame(maxWidth: .infinity)
        .background { RTLivingHero(tone: c.hue == .evening ? .alvas : .terheles) }
    }

    private func nameCard(_ c: SzChainView) -> some View {
        RTCard(tint: c.hue.color) {
            Text("Neve").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            HStack {
                TextField("A lánc neve", text: $title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .submitLabel(.done).onSubmit { rename(c) }
                if title.trimmingCharacters(in: .whitespaces) != c.title, !title.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button("Mentem") { rename(c) }.font(.subheadline.weight(.bold)).foregroundStyle(c.hue.text)
                }
            }
            RTLine()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Szünetel").font(.headline).foregroundStyle(VK.ink)
                    Text(c.isActive ? "Most fut: a Ma oldalon és az emlékeztetőben is ott van."
                                    : "Szünetel: nem számít bele a napba, a sorozatod sem szakad meg.")
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                RTSwitch(label: "Szünetel", on: !c.isActive) {
                    let pause = c.isActive
                    run { cl throws(PlanFetchError) in _ = try await cl.updateChain(id: c.chainId, SzChainPatch(isActive: !pause)) }
                }
            }
        }
    }

    private func habitsCard(_ c: SzChainView) -> some View {
        RTCard(tint: c.hue.color) {
            Text("Sorrend").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            if c.habits.isEmpty {
                Text("Még nincs benne szokás.").font(.subheadline).foregroundStyle(VK.ink2)
            }
            ForEach(Array(c.habits.enumerated()), id: \.element.key) { i, h in
                if i > 0 { RTLine() }
                habitRow(h, i, c)
            }
            Text("Ha átrendezed, a „Miután …” mondatok is követik: mindegyik az előtte lévőhöz kötődik.")
                .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func habitRow(_ h: SzHabitView, _ i: Int, _ c: SzChainView) -> some View {
        let armed = armedDelete == h.key
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: c.hue.color, size: 11, art: h.art(c.hue)).frame(width: 28, height: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.title).font(.headline).foregroundStyle(VK.ink)
                    Text(anchorLine(h, i, c)).font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer(minLength: 4)
                arrow("chevron.up", "Feljebb: \(h.title)", enabled: i > 0) { move(c, i, i - 1) }
                arrow("chevron.down", "Lejjebb: \(h.title)", enabled: i < c.habits.count - 1) { move(c, i, i + 1) }
            }
            HStack(spacing: 10) {
                Button { wizard = SzWizardLaunch(draft: .editing(h, chainKey: c.key, chain: c)) } label: {
                    Text("Szerkesztem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(VK.track))
                }
                .buttonStyle(.plain)
                Button {
                    if armed { armedDelete = nil; run { cl throws(PlanFetchError) in try await cl.deleteDef(id: h.defId) } }
                    else { withAnimation { armedDelete = h.key } }
                } label: {
                    Text(armed ? "Biztosan törlöm" : "Törlöm").font(.subheadline.weight(.semibold))
                        .foregroundStyle(armed ? VK.onHue : VK.worse)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(armed ? VK.worse : VK.worse.opacity(0.15)))
                }
                .buttonStyle(.plain)
                .accessibilityHint(armed ? "a szokás és a múltja törlődik" : "még egy koppintás kell a törléshez")
            }
            .padding(.leading, 38)
        }
        .padding(.vertical, 6)
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.weight(.bold)).foregroundStyle(enabled ? VK.ink : VK.ink3)
                .frame(width: 44, height: 44).background(Circle().fill(VK.track.opacity(enabled ? 1 : 0.4)))
        }
        .buttonStyle(.plain).disabled(!enabled).accessibilityLabel(label)
    }

    /// The same „Miután …" line the room shows.
    private func anchorLine(_ h: SzHabitView, _ i: Int, _ c: SzChainView) -> String {
        if let a = h.anchorCopy, !a.isEmpty { return a }
        if let k = h.anchorKey, let a = c.habits.first(where: { $0.key == k }) { return "miután: \(a.title.lowercased())" }
        return i == 0 ? "a lánc eleje" : "miután: \(c.habits[i - 1].title.lowercased())"
    }

    private func rename(_ c: SzChainView) {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t != c.title else { return }
        run { cl throws(PlanFetchError) in _ = try await cl.updateChain(id: c.chainId, SzChainPatch(title: t)) }
    }

    private func move(_ c: SzChainView, _ from: Int, _ to: Int) {
        let r = ChainEdit.move(c.habits, from: from, to: to)
        run { client throws(PlanFetchError) in
            try await client.reorder(chainId: c.chainId, defIds: r.order)
            for (id, anchor) in r.anchorUpdates {
                _ = try await client.updateDef(id: id, SzDefPatch(anchorHabitKey: anchor ?? ""))
            }
        }
    }

    private func run(_ change: @escaping (HabitClient) async throws(PlanFetchError) -> Void) {
        busy = true
        Task {
            _ = await store.apply(change)
            busy = false
        }
    }
}
