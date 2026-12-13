import SwiftUI
import BoopCore
import BoopDesign

/// „Boop javasol" (spec §4.5): a few habit ideas for a chain from the AI; a tap opens the wizard filled in with it
/// (he still walks it and says „Vállalom"). Nothing is saved from here. No answer → one quiet card.
struct BoopJavasolSheet: View {
    let store: HabitStore
    var onPick: (SzWizardLaunch) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var chainKey: String = ""
    @State private var ideas: [SzSuggestion]?
    @State private var loading = false
    @State private var failed = false

    private var chain: SzChainView? { store.chains.first { $0.key == chainKey } }
    private var hue: SzHue { chain?.hue ?? .morning }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    VKCloseButton(label: "Bezárom") { dismiss() }
                }
                VKGlossIcon(symbol: "circle", hue: hue.color, size: 24, art: "ikon-experts").frame(width: 60, height: 60)
                    .accessibilityHidden(true)
                Text("Boop javasol").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Text("Pár pici szokás, ami a láncodhoz illik. Koppints arra, ami tetszik — a varázsló kitöltve nyílik, te döntesz.")
                    .font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                chainPicker
                if loading {
                    HStack(spacing: 10) { ProgressView(); Text("Gondolkodom…").foregroundStyle(VK.ink2) }
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
                } else if failed || ideas?.isEmpty == true {
                    RTCard(tint: hue.color) {
                        Text("Most nem érek rá javasolni").font(.headline).foregroundStyle(VK.ink)
                        Text("Próbáld kicsit később, vagy építs egyet a varázslóval.").font(.footnote).foregroundStyle(VK.ink2)
                    }
                } else if let ideas {
                    ForEach(ideas) { idea in card(idea) }
                }
            }
            .padding(20)
        }
        .scrollIndicators(.hidden).background(PRGround().ignoresSafeArea())
        .task(id: chainKey) { await load() }
        .onAppear { if chainKey.isEmpty { chainKey = store.chains.first(where: \.isActive)?.key ?? "" } }
        .vkScheme()
    }

    private var chainPicker: some View {
        HStack(spacing: 10) {
            ForEach(store.chains.filter(\.isActive)) { c in
                let on = c.key == chainKey
                Button { chainKey = c.key } label: {
                    Text(c.title).font(.subheadline.weight(.semibold)).foregroundStyle(on ? VK.onHue : VK.ink)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Capsule().fill(on ? c.hue.color : VK.track))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private func card(_ s: SzSuggestion) -> some View {
        Button { pick(s) } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(s.title).font(.headline).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                if let a = s.anchorCopy, !a.isEmpty {
                    Text("Miután \(a.lowercased())").font(.subheadline).foregroundStyle(hue.text)
                }
                if let w = s.why, !w.isEmpty {
                    Text(w).font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Text("Ezt építem").font(.subheadline.weight(.bold)).foregroundStyle(hue.text)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(hue.text)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }.vkTint(hue.color, strength: 0.10)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("megnyitja a varázslót ezzel a szokással")
    }

    private func load() async {
        guard !chainKey.isEmpty else { return }
        loading = true; failed = false
        let got = await store.suggest(chainKey: chainKey)
        ideas = got; failed = got == nil; loading = false
    }

    private func pick(_ s: SzSuggestion) {
        let key = store.chains.contains { $0.key == s.chainKey } ? (s.chainKey ?? chainKey) : chainKey
        var d = HabitDraft(chainKey: key)
        d.step = 2
        d.act = s.title
        if let a = s.anchorCopy, !a.isEmpty { d.anchor = .own(a) }
        if let c = s.celebration, !c.isEmpty { d.celebration = c }
        dismiss()
        onPick(SzWizardLaunch(draft: d))
    }
}
