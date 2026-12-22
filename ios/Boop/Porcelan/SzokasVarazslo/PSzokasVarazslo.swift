import SwiftUI
import BoopCore
import BoopDesign

/// **The habit wizard in Porcelán** (row 29b, `mezo-r36n9.421.27`): the seven steps of `SzokasVarazslo` as seven
/// full-screen step pages (`PCStepPage`), one question each, the chapter bar on top with the way back and the round
/// close, the one action at the bottom. Same draft, same store, same rules (`SzWizardRules`): what is saved, kept on
/// close and queued without the net is exactly the old wizard's. Ma's teal (the Szokások page's hue, #282); a chain's
/// own mark keeps its colour (morning rose, evening violet). Opened only through `SzokasVarazslo`'s door.
struct PSzokasVarazslo: View {
    let store: HabitStore
    @Binding var draft: HabitDraft
    var onClose: () -> Void
    var onSaved: () -> Void = {}
    var keepsDraft = true

    @State private var ownAnchor = ""
    @State private var ownCheer = ""
    @State private var vowed = false
    @State private var saving = false
    @State private var saved = 0
    @State private var forward = true
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var rules: SzWizardRules { SzWizardRules(draft: draft, chains: store.chains) }
    private var step: Int { rules.step }
    private var canGo: Bool { rules.canGo(vowed: vowed, saving: saving) }

    /// The step's name, spoken by the chapter bar (the old wizard's eyebrow).
    private static let names = ["Lánc", "Horgony", "Pici tett", "Nehézség", "Pipálás", "Ünneplés", "Vállalom"]
    private var mark: PCStepMark {
        PCStepMark(chapter: step - 1, of: SzWizardRules.count, fraction: 1,
                   name: "\(rules.editing ? "Szokás szerkesztése" : "Új szokás"), \(Self.names[step - 1])")
    }
    /// The old bar's name, in sight only where it says something the page does not: that he is rewriting a habit.
    private var why: String? { rules.editing ? "Szokás szerkesztése" : nil }

    var body: some View {
        ZStack {
            PCGround(lean: .pale)   // stays still under the sliding pages
            page.id(step)
                .transition(reduceMotion ? .opacity
                            : .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                          removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .environment(\.pcSkin, .ma)
        .environment(\.pcStepClose, PCStepClose { close() })
        .sensoryFeedback(.success, trigger: saved)
        .onAppear(perform: seed)
        .onChange(of: draft) { _, d in if !saving, keepsDraft { store.drafts?.save(d) } }
        .vkScheme()
        #if DEBUG
        .task { PSzVarazsloPreview.apply(&draft, &vowed) }
        #endif
    }

    @ViewBuilder private var page: some View {
        switch step {
        case 1: chainPage
        case 2: anchorPage
        case 3: actPage
        case 4: effortPage
        case 5: tickPage
        case 6: cheerPage
        default: vowPage
        }
    }

    private var foot: some View {
        let shown = step, last = shown == SzWizardRules.count
        return PCStepFoot(last ? (rules.editing ? "Mentem" : "Vállalom") : "Tovább", busy: saving, disabled: !canGo,
                          problem: last ? store.errorLine : nil) { go(1, from: shown) }
            // the page scrolls under the foot: its words may not show through a resting action or behind the failure line
            .background {
                if last, store.errorLine != nil { RoundedRectangle(cornerRadius: 28, style: .continuous).fill(PC.ground).padding(-10) }
                else if !canGo, !saving { Capsule().fill(PC.ground) }
            }
    }

    /// The first step has no way back: the round close leaves the wizard (keeping his draft).
    private var back: (() -> Void)? {
        let shown = step
        return shown == 1 ? nil : { go(-1, from: shown) }
    }

    // MARK: 1 · Lánc

    private var chainPage: some View {
        let lanes = store.chains.filter(\.isActive)
        return PCStepPage("Melyik láncba kerül?", why: why, scene: rules.szHue == .evening ? "este" : "reggel", mark: mark, onBack: back) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                ForEach(lanes) { c in
                    PSzChainTile(chain: c, picked: draft.chainKey == c.key, locked: rules.editing) {
                        draft.chainKey = c.key; draft.anchor = nil; draft.parkDefId = nil
                    }
                }
            }
            if let picked = rules.chain {
                PCAtlasNote(title: picked.hue == .morning ? "Miért reggel?" : "Miért este?", text: SzWizardRules.whyChain(picked))
            }
        } foot: { foot }
    }

    // MARK: 2 · Horgony

    private var anchorPage: some View {
        PCStepPage("Mi után jön?", why: why, scene: "naptar", mark: mark, figureShown: !typing, onBack: back) {
            VStack(spacing: 10) {
                ForEach(rules.anchors) { o in
                    PIChoiceRow(symbol: PSzWizardIcons.anchor(o, chain: rules.chain, hue: rules.szHue), title: o.title, line: o.key.hasPrefix("m:") ? nil : o.line,
                                picked: rules.anchorKey == o.key) {
                        if o.key.hasPrefix("h:") { draft.anchor = .habit(String(o.key.dropFirst(2))) }
                        else if o.key.hasPrefix("m:") { draft.anchor = .moment(String(o.key.dropFirst(2))) }
                        else { draft.anchor = .own(ownAnchor); typing = true }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: rules.anchorKey)
            if rules.anchorKey == "own" {
                PCFieldTray {
                    PCField("Saját szavakkal", text: $ownAnchor, prompt: "pl. miután leparkoltam", last: true) { go(1, from: 2) }
                        .focused($typing)
                }
                .onChange(of: ownAnchor) { _, s in draft.anchor = .own(s) }
            }
            PCAtlasNote(title: "Miért jó ez horgonynak?", text: rules.anchorWhy)
        } foot: { foot }
    }

    // MARK: 3 · Pici tett

    private var actPage: some View {
        PCStepPage("Mi a pici tett?", why: why, scene: "iras", mark: mark, figureShown: !typing, onBack: back) {
            PCFieldTray {
                PSzActField(text: $draft.act) { if canGo { go(1, from: 3) } else { typing = false } }
                    .focused($typing)
            }
            let ideas = SzChoices.ideas(rules.szHue)
            LazyVGrid(columns: typeSize.isAccessibilitySize ? [GridItem(.flexible())]
                                                           : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                      spacing: 10) {
                ForEach(ideas) { idea in
                    PSzIdeaTile(symbol: PSzWizardIcons.idea(idea.title), title: idea.title, picked: draft.act == idea.title) {
                        draft.act = idea.title
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: ideas.first { $0.title == draft.act }?.title)   // a picked idea, not each typed letter
            PCAtlasNote(title: rules.actIsSmall ? "Pici, jó" : "Lehetne kisebb",
                        text: rules.actIsSmall ? SzWizardRules.smallWhy : SzWizardRules.bigWhy)
                .accessibilityLabel("Mérete: \(rules.actIsSmall ? "pici, jó" : "lehetne kisebb"). \(rules.actIsSmall ? SzWizardRules.smallWhy : SzWizardRules.bigWhy)")
        } foot: { foot }
    }

    // MARK: 4 · Nehézség

    private var effortPage: some View {
        let level = rules.effortLevel
        return PCStepPage("Mennyire nehéz?", why: why, mark: mark, onBack: back) {
            PSzEffortVerdict(level: level)
            VStack(spacing: 0) {
                ForEach(Array(SzChoices.effortQuestions.enumerated()), id: \.offset) { k, q in
                    if k > 0 { PCRule(inset: 18) }
                    PSzEffortRow(symbol: PSzWizardIcons.effort[k], title: q.title, grades: q.grades, picked: draft.effort[k]) {
                        draft.effort[k] = $0
                    }
                }
            }
            .background { PCRaised() }
            PCAtlasNote(title: "Miért kérdezem?", text: SzChoices.effortWhy[level])
        } foot: { foot }
    }

    // MARK: 5 · Pipálás

    private static let tickHints = (manual: "Egy koppintás a Ma oldalon", data: "Magától kipipálódik")

    private var tickPage: some View {
        let metric = rules.derivedMetric
        return PCStepPage("Honnan tudjuk, hogy megvolt?", why: why, scene: "cel", mark: mark, onBack: back) {
            PCChoiceTiles([true, false], selected: metric == nil, name: { $0 ? "Én pipálom" : "Az adataimból" },
                          hint: { $0 ? Self.tickHints.manual : Self.tickHints.data },
                          onPick: { manual in
                              if manual { draft.tick = .manual }
                              else if metric == nil { draft.tick = .derived(SzDraftTick.derivedNames[0].metric) }
                          }) { manual in
                PCSymbol(manual ? "checklist" : "chart.bar.fill", size: 40).foregroundStyle(PC.actionText)
            }
            // the picked tile's hint in sight (VoiceOver has both on the tiles)
            Text(metric == nil ? Self.tickHints.manual : Self.tickHints.data).font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
            if metric != nil {
                LazyVGrid(columns: typeSize.isAccessibilitySize ? [GridItem(.flexible())]
                                                               : [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                          spacing: 8) {
                    ForEach(SzDraftTick.derivedNames, id: \.metric) { d in
                        PSzMetricChip(symbol: PSzWizardIcons.metric(d.metric), name: d.name, picked: metric == d.metric) {
                            draft.tick = .derived(d.metric)
                        }
                    }
                }
                .sensoryFeedback(.selection, trigger: metric)
            }
            PCAtlasNote(title: metric == nil ? "Miért pipálj te?" : "Honnan látom?",
                        text: metric == nil ? SzWizardRules.manualWhy : SzWizardRules.dataWhy)
        } foot: { foot }
    }

    // MARK: 6 · Ünneplés

    private var cheerPage: some View {
        PCStepPage("Hogyan ünnepled?", why: why, scene: "siker", mark: mark, figureShown: !typing, onBack: back) {
            VStack(spacing: 10) {
                ForEach(rules.cheerOptions) { o in
                    PIChoiceRow(symbol: PSzWizardIcons.cheer(o.key), title: o.title, picked: rules.cheerKey == o.key) {
                        if o.key == "own" { draft.celebration = ownCheer.isEmpty ? " " : ownCheer; typing = true }
                        else { draft.celebration = o.key }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: rules.cheerKey)
            if rules.cheerKey == "own" {
                PCFieldTray {
                    PCField("Saját szavakkal", text: $ownCheer, prompt: "pl. tapsolok egyet", last: true) { go(1, from: 6) }
                        .focused($typing)
                }
                .onChange(of: ownCheer) { _, s in draft.celebration = s.isEmpty ? " " : s }
            }
            PCAtlasNote(title: "Miért ünnepelj?", text: rules.cheerWhy)
        } foot: { foot }
    }

    // MARK: 7 · Vállalom

    private var vowPage: some View {
        let r = rules
        // no scene: the chain itself is the picture of this page, and the promise stays on the first screen
        return PCStepPage("Ilyen lesz a láncod", why: why, mark: mark, onBack: back) {
            PSzRecipe(sentence: r.sentence)
            if !r.editing {
                PSzVowRow(line: r.vowLine, vowed: vowed) { vowed.toggle() }
            }
            if r.needsPark {
                PCAtlasNote(title: "Melyik pihenjen?", text: "A lánc tele van. Koppints arra, amelyiket egy időre pihenteted — bármikor visszakapcsolhatod.")
            }
            PSzChainRope(rules: r, mine: draft.act.isEmpty ? "Új szokás" : draft.act,
                         mineSymbol: PSzWizardIcons.idea(draft.act, fallback: PSz.symbol(r.szHue))) { def in
                draft.parkDefId = draft.parkDefId == def ? nil : def
            }
            PCAtlasNote(title: "Mi történik ezután?", text: r.afterLine)
        } foot: { foot }
    }

    // MARK: Moves

    private func seed() {
        if draft.step < 1 { draft.step = 1 }
        if case .own(let s)? = draft.anchor { ownAnchor = s }
        if rules.cheerKey == "own" { ownCheer = draft.celebration }
        if rules.editing { vowed = true }
    }

    /// `shown` is the page the tap came from: a page still sliding out answers no second tap, so a fast double tap
    /// can neither skip a step nor save without the vow.
    private func go(_ d: Int, from shown: Int) {
        guard shown == step, d < 0 || canGo else { return }
        typing = false
        if d > 0, step == SzWizardRules.count { Task { await save() }; return }
        forward = d > 0
        let next = min(max(step + d, 1), SzWizardRules.count)
        if reduceMotion { draft.step = next } else { withAnimation(PCMotion.navigate) { draft.step = next } }
    }

    private func close() {
        typing = false
        SzWizardRules.close(store, draft, keep: true, keepsDraft: keepsDraft)
        onClose()
    }

    private func save() async {
        saving = true
        let ok = await SzWizardRules.commit(store, draft, keepsDraft: keepsDraft)
        guard ok else { saving = false; return }
        // still „saving" until the page is gone: a second tap may not make the habit twice
        saved += 1; onSaved()
        try? await Task.sleep(for: .milliseconds(450)); onClose()
    }
}
