import SwiftUI
import BoopCore
import BoopDesign

/// **„Atlas javasol" in Porcelán** (row 29, `mezo-r36n9.421.25`): the same ideas, chain choice and hand-over as
/// `BoopJavasolSheet`. A Porcelán sheet; the chains are chips; each idea is a raised tile (its name, what it follows
/// in the chain's colour, Atlas's reason) with a round arrow — a tap opens the wizard filled in with it. Nothing is
/// saved from here. No answer → one quiet well.
struct PAtlasJavasolSheet: View {
    let store: HabitStore
    var onPick: (SzWizardLaunch) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var chainKey: String = ""
    @State private var ideas: [SzSuggestion]?
    @State private var loading = false
    @State private var failed = false

    private var chain: SzChainView? { store.chains.first { $0.key == chainKey } }
    private var hue: PCHue { PSz.hue(chain?.hue ?? .morning) }

    var body: some View {
        PCSheetPage("Atlas javasol", scene: "tervez", onClose: { dismiss() }) {
            Text("Pár pici szokás, ami a láncodhoz illik. Koppints arra, ami tetszik: a varázsló kitöltve nyílik, te döntesz.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true).lineSpacing(2)
            chainPicker
            if loading {
                PCWell {
                    HStack(spacing: 10) {
                        ProgressView().tint(PC.action)
                        Text("Gondolkodom…").font(PCFont.body).foregroundStyle(PC.ink2)
                        Spacer(minLength: 0)
                    }
                }
            } else if failed || ideas?.isEmpty == true {
                PCWell {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Most nem érek rá javasolni").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text("Próbáld kicsit később, vagy építs egyet a varázslóval.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            } else if let ideas {
                VStack(spacing: PC.gap) { ForEach(ideas) { idea($0) } }
            }
        }
        .task(id: chainKey) { await load() }
        .onAppear { if chainKey.isEmpty { chainKey = store.chains.first(where: \.isActive)?.key ?? "" } }
    }

    private var chainPicker: some View {
        HStack(spacing: 10) {
            ForEach(store.chains.filter(\.isActive)) { c in
                PCChip(c.title, selected: c.key == chainKey) { chainKey = c.key }
            }
            Spacer(minLength: 0)
        }
    }

    private func idea(_ s: SzSuggestion) -> some View {
        Button { pick(s) } label: {
            PCTile(padding: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(s.title).font(PCFont.tile).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if let a = s.anchorCopy, !a.isEmpty {
                            Text("Miután \(a.lowercased())").font(PCFont.bodyStrong).foregroundStyle(hue.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let w = s.why, !w.isEmpty {
                            Text(w).font(PCFont.footnote).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.right").font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(PC.onAction)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom)))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ezt építem: megnyitja a varázslót ezzel a szokással")
    }

    private func load() async {
        guard !chainKey.isEmpty else { return }
        loading = true; failed = false
        var got = await store.suggest(chainKey: chainKey)
        #if DEBUG
        if got == nil, PSzokasokPreview.on { got = PSzokasokPreview.ideas(chainKey: chainKey) }
        #endif
        ideas = got; failed = got == nil; loading = false
    }

    private func pick(_ s: SzSuggestion) {
        dismiss()
        onPick(.suggestion(s, pickedChain: chainKey, chains: store.chains))
    }
}
