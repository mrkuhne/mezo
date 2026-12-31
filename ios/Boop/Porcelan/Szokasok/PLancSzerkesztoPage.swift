import SwiftUI
import BoopCore
import BoopDesign

/// **One chain's editor in Porcelán** (row 29, `mezo-r36n9.421.25`): the same changes as `LancSzerkeszto` — rename,
/// pause, reorder (the „Miután …" anchors follow), edit or delete a habit, „Új szokás ebbe a láncba" — each sent to the
/// server at once. The name is typed in a well; the pause is a switch row; the habits are one tray, each row with its
/// round up, down, pencil, pause and bin; a bin asks once more before it deletes. The pause rests a habit at once (its past
/// stays); the resting ones wait in their own tray, „Most pihen", each with „Visszakapcsolom".
struct PLancSzerkesztoPage: View {
    let store: HabitStore
    let chainKey: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var size
    @State private var title = ""
    @State private var armedDelete: String?
    @State private var busy = false
    @State private var opened = false
    @State private var tapped: String?                 // the habit whose change went out last: a failure is said there
    @State private var wizard: SzWizardLaunch?
    @FocusState private var naming: Bool

    private var chain: SzChainView? { store.chains.first { $0.key == chainKey } }

    var body: some View {
        PSzBackPage(title: chain?.title ?? "Lánc", scene: "szokas", onClose: { dismiss() }) {
            if let c = chain {
                name(c)
                pause(c)
                order(c)
                if !c.resting.isEmpty { resting(c) }
                PCPrimaryButton("Új szokás ebbe a láncba", symbol: "plus") { tapped = nil; wizard = SzWizardLaunch.new(store, chainKey: c.key) }
                if tapped == nil { failure }
            }
        }
        .disabled(busy)
        .onAppear {
            title = chain?.title ?? ""
            if !opened { opened = true; store.clearError() }
        }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
    }

    @ViewBuilder private var failure: some View {
        if let line = store.errorLine {
            Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Name and pause

    private func name(_ c: SzChainView) -> some View {
        let t = title.trimmingCharacters(in: .whitespaces)
        let changed = !t.isEmpty && t != c.title
        return PCWell(padding: 14, radius: PC.tileRadius) {
            HStack(spacing: 10) {
                PCGlyphSeat(PSz.symbol(c.hue), hue: PSz.hue(c.hue), size: 40)
                TextField("A lánc neve", text: $title)
                    .font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
                    .focused($naming).submitLabel(.done).onSubmit { rename(c) }
                    .accessibilityLabel("A lánc neve")
                if changed {
                    PCRoundButton("checkmark", label: "Mentem", filled: true, size: 40) { rename(c) }
                }
            }
        }
    }

    private func pause(_ c: SzChainView) -> some View {
        PCTray {
            PCSwitchRow("Szünetel",
                        line: c.isActive ? "Most fut: a Ma oldalon és az emlékeztetőben is ott van."
                                         : "Nem számít bele a napba, a sorozatod sem szakad meg.",
                        isOn: Binding(get: { !c.isActive }, set: { pause in
                            run { cl throws(PlanFetchError) in _ = try await cl.updateChain(id: c.chainId, SzChainPatch(isActive: !pause)) }
                        }))
        }
    }

    // MARK: The order

    private func order(_ c: SzChainView) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Sorrend", icon: "list.bullet", hue: PSz.hue(c.hue), pressed: c.habits.isEmpty, inset: c.habits.isEmpty) {
                if c.habits.isEmpty {
                    Text(c.emptyLine).font(PCFont.body).foregroundStyle(PC.ink2).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(c.habits.enumerated()), id: \.element.key) { i, h in
                        if i > 0 { PCRule(inset: 66) }
                        row(h, i, c)
                    }
                }
            }
            PCSheetNote("Ha átrendezed, a „Miután …” mondatok is követik. A szünet jellel egy szokás pihenhet egy ideig.")
        }
    }

    private func row(_ h: SzHabitView, _ i: Int, _ c: SzChainView) -> some View {
        let armed = armedDelete == h.key
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                PCGlyphSeat(h.pcSymbol(c.hue), hue: PSz.hue(c.hue), size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text(PSzLines.anchor(h, index: i, in: c)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            if armed {
                HStack(spacing: 6) {
                    PCSecondaryButton("Biztosan törlöm", symbol: "trash", destructive: true) {
                        run(at: h) { cl throws(PlanFetchError) in try await cl.deleteDef(id: h.defId) }
                    }
                    .accessibilityLabel("Biztosan törlöm: \(h.title)")
                    .accessibilityHint("a szokás és a múltja törlődik")
                    PCRoundButton("xmark", label: "Mégsem törlöm", size: 36) { armedDelete = nil }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                ViewThatFits(in: .horizontal) {
                    tools(h, i, c, spacing: 6).padding(.leading, 44)
                    tools(h, i, c, spacing: 2)               // the narrowest phone: the five start at the tray's edge
                }
            }
            if tapped == h.key { failure.padding(.leading, 50) }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private func tools(_ h: SzHabitView, _ i: Int, _ c: SzChainView, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            arrow("chevron.up", "Feljebb: \(h.title)", enabled: i > 0) { move(c, i, i - 1) }
            arrow("chevron.down", "Lejjebb: \(h.title)", enabled: i < c.habits.count - 1) { move(c, i, i + 1) }
            PCRoundButton("pencil", label: "Szerkesztem: \(h.title)", size: 36) {
                tapped = nil; wizard = SzWizardLaunch(draft: .editing(h, chainKey: c.key, chain: c))
            }
            PCRoundButton("pause", label: "Pihenjen: \(h.title)", size: 36) { send(h) { await store.rest(h, in: c) } }
                .accessibilityHint("kimarad a napból, bármikor visszakapcsolhatod")
            Spacer(minLength: 0)
            PCRoundButton("trash", label: "Törlöm: \(h.title)", size: 36) {
                withAnimation(reduceMotion ? PCMotion.fade : PCMotion.micro) { armedDelete = h.key }
            }
            .accessibilityHint("még egy koppintás kell a törléshez")
        }
    }

    // MARK: The resting ones

    private func resting(_ c: SzChainView) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Most pihen", icon: "moon.fill", hue: .sleep) {
                ForEach(Array(c.resting.enumerated()), id: \.element.key) { i, h in
                    if i > 0 { PCRule(inset: 66) }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            PCGlyphSeat(h.pcSymbol(c.hue), hue: PSz.hue(c.hue), size: 38).opacity(0.6)
                            Text(h.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        if !c.isFull {
                            PCSecondaryButton("Visszakapcsolom") { send(h) { await store.wake(h, in: c) } }
                                .accessibilityLabel("Visszakapcsolom: \(h.title)")
                                .dynamicTypeSize(...DynamicTypeSize.accessibility1)      // one word: it cannot break
                                .padding(.leading, size.isAccessibilitySize ? 0 : 50)
                        }
                        if tapped == h.key { failure.padding(.leading, 50) }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
            }
            PCSheetNote(c.isFull ? "A lánc tele van. Ha egyet visszahoznál, előbb pihentess egy másikat."
                                 : "Nem számít bele a napba, a múltja megmarad.")
        }
    }

    private func arrow(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        PCRoundButton(symbol, label: label, size: 36, action: action)
            .disabled(!enabled).opacity(enabled ? 1 : 0.35)
    }

    // MARK: Changes (the old editor's)

    private func rename(_ c: SzChainView) {
        naming = false
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t != c.title else { return }
        run { cl throws(PlanFetchError) in _ = try await cl.updateChain(id: c.chainId, SzChainPatch(title: t)) }
    }

    private func move(_ c: SzChainView, _ from: Int, _ to: Int) {
        send(c.habits[from]) { await store.move(c, from: from, to: to) }
    }

    private func run(at habit: SzHabitView? = nil, _ change: @escaping (HabitClient) async throws(PlanFetchError) -> Void) {
        send(habit) { await store.apply(change) }
    }

    private func send(_ habit: SzHabitView?, _ change: @escaping () async -> Bool) {
        busy = true; tapped = habit?.key; armedDelete = nil
        Task {
            if await change() { tapped = nil }
            busy = false
        }
    }
}
