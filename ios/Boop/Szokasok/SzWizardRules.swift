import Foundation
import Observation
import BoopCore

/// The habit wizard's rules, shared by both looks (`SzokasVarazslo` and Porcelán's `PSzokasVarazslo`, row 29b,
/// `mezo-r36n9.421.27`): the step, the chain, the choices built from his chain, what each step needs before „Tovább",
/// and the saving and closing. Moved out of `SzokasVarazslo` unchanged, so the two screens can never drift apart.
struct SzWizardRules {
    let draft: HabitDraft
    let chains: [SzChainView]

    static let count = 7

    var step: Int { min(max(draft.step, 1), Self.count) }
    var chain: SzChainView? { chains.first { $0.key == draft.chainKey } }
    /// A chain he does not have yet is named by its daypart (`EVENING`), and made on save.
    var szHue: SzHue { chain?.hue ?? (draft.chainKey == "EVENING" || draft.chainKey.contains("esti") ? .evening : .morning) }
    var editing: Bool { draft.editingDefId != nil }

    // MARK: Choices from his chain

    var anchors: [SzOption] {
        var out: [SzOption] = []
        let habits = (chain?.habits ?? []).filter { $0.defId != draft.editingDefId }
        for h in habits.suffix(2) {
            let strong = (h.strengthPct ?? 0) >= 60
            out.append(SzOption(key: "h:\(h.key)", title: "Kész: \(h.title.lowercased())",
                                line: "a lánc \((chain?.habits.firstIndex(of: h) ?? 0) + 1). szeme", art: h.art(szHue),
                                why: strong ? "A lánc előző szeme a legjobb horgony: ez már \(h.strengthPct ?? 0)%-ban magától megy, rá lehet építeni."
                                            : "Pont utána jön, ugyanott vagy. Tedd a kellékét oda, ahol ezt csinálod, és a jel magától ott lesz.",
                                tag: "láncból"))
        }
        out += SzChoices.moments(szHue).map { var o = $0; o.key = "m:\(o.title)"; return o }
        out.append(SzOption(key: "own", title: "Saját szavakkal", line: "bármi, ami naponta megvan", art: "ikon-text",
                            why: SzChoices.ownWhy))
        return out
    }

    var anchorKey: String? {
        switch draft.anchor {
        case .habit(let k)?: "h:\(k)"
        case .moment(let s)?: "m:\(s)"
        case .own?: "own"
        case nil: nil
        }
    }

    var anchorText: String? {
        switch draft.anchor {
        case .habit(let k)?: chain?.habits.first { $0.key == k }.map { "megvolt: \($0.title.lowercased())" }
        case .moment(let s)?: s.lowercased()
        case .own(let s)?: s.isEmpty ? nil : s
        case nil: nil
        }
    }

    var cheerOptions: [SzOption] {
        SzChoices.cheers + [SzOption(key: "own", title: "Saját szavakkal", art: "ikon-text", why: SzChoices.cheerOwnWhy)]
    }

    var cheerKey: String? {
        if draft.celebration.isEmpty { return nil }
        return SzChoices.cheers.contains { $0.key == draft.celebration } ? draft.celebration : "own"
    }

    /// The reason shown for the picked celebration (the second one, „Igen!", before he picks).
    var cheerWhy: String { (cheerOptions.first { $0.key == cheerKey } ?? cheerOptions[1]).why }

    /// The reason shown for the picked anchor (the first choice's before he picks).
    var anchorWhy: String { (anchors.first { $0.key == anchorKey } ?? anchors.first)?.why ?? SzChoices.ownWhy }

    /// What a step needs before „Tovább" (the last one: the vow, not while saving, and a habit to rest when full).
    func canGo(vowed: Bool, saving: Bool) -> Bool {
        switch step {
        case 2:
            if case .own(let s)? = draft.anchor { return !s.trimmingCharacters(in: .whitespaces).isEmpty }
            return draft.anchor != nil
        case 3: return !draft.act.trimmingCharacters(in: .whitespaces).isEmpty
        case 6: return !draft.celebration.trimmingCharacters(in: .whitespaces).isEmpty
        case 7:
            guard vowed, !saving else { return false }
            if let chain, draft.needsPark(chain: chain) { return draft.parkDefId != nil }
            return true
        default: return true
        }
    }

    // MARK: Lines

    static func whyChain(_ c: SzChainView) -> String {
        let base = c.hue == .morning ? "Reggel még tiszta a fejed, és kevesebb dolog szól közbe."
                                     : "Az esti lánc a jó alvást készíti elő: ami este rendben van, az reggel energiaként jön vissza."
        return c.habits.count >= HabitChains.cap
            ? base + " Ebben már \(c.habits.count) szokás van, ez a határ — ha ezt hozzáteszed, egyet pihentetünk."
            : base + " Itt még van hely."
    }

    var actWords: Int { draft.act.split(separator: " ").count }
    var actIsSmall: Bool { actWords <= 6 }
    static let smallWhy = "A pici tettet a legrosszabb napon is megcsinálod — így nem szakad meg a sorozat. Ha kedved van, csinálj többet; a pipához ennyi elég."
    static let bigWhy = "Ez már egy egész feladat. Vedd ki belőle az első mozdulatot: ne „edzek”, hanem „felveszem a cipőm”."

    var effortLevel: Int { let t = draft.effort.reduce(0, +); return t <= 2 ? 0 : (t <= 5 ? 1 : 2) }

    var derivedMetric: String? { if case .derived(let m) = draft.tick { return m } else { return nil } }
    static let manualWhy = "Amit a telefon nem lát, azt te pipálod. A koppintás egyben a pillanat is, amikor megünnepled."
    static let dataWhy = "Ha a tett nyomot hagy — mérlegelés, edzés, fehérjés reggeli, lefekvés —, a pipa magától jön, neked csak csinálnod kell."

    var needsPark: Bool { chain.map { draft.needsPark(chain: $0) } ?? false }

    /// „Mi történik ezután?" on the last step.
    var afterLine: String {
        let habits = (chain?.habits ?? []).filter { $0.defId != draft.editingDefId }
        return editing ? "A helye a láncban nem változik — a sorrendet a lánc szerkesztőjében állíthatod. A sorozatod és az eddigi pipáid megmaradnak."
                       : "A Ma oldalon a \(habits.count - (needsPark && draft.parkDefId != nil ? 1 : 0) + 1). helyen vár. Az első 5 pipa után megmutatom, mennyire megy már magától — és szólok, ha a horgony nem működik."
    }

    /// The habit as one sentence, for reading only (what is saved stays word for word his): a habit's title loses its
    /// capital inside the sentence, a typed „miután" and a typed full stop are not doubled.
    var sentence: String {
        func lowerFirst(_ s: String) -> String {
            // „B12-vitamin" and „TRX" keep their capitals
            guard let second = s.dropFirst().first, second.isLowercase else { return s }
            return s.prefix(1).lowercased() + s.dropFirst()
        }
        func trimmed(_ s: String) -> String {
            var t = s.trimmingCharacters(in: .whitespaces)
            while t.hasSuffix(".") { t.removeLast() }
            return t
        }
        var anchor = trimmed(anchorText ?? "")
        if anchor.lowercased().hasPrefix("miután ") { anchor = trimmed(String(anchor.dropFirst("miután ".count))) }
        let act = trimmed(draft.act), cheer = trimmed(draft.celebration)
        var s = anchor.isEmpty ? "" : "Miután \(lowerFirst(anchor)), "
        s += act.isEmpty ? "…" : (anchor.isEmpty ? act : lowerFirst(act)) + "."
        if !cheer.isEmpty { s += " Ünneplésül: \(lowerFirst(cheer))." }
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    var vowLine: String { szHue == .morning ? "Holnap reggeltől a láncom része" : "Ma estétől a láncom része" }

    // MARK: Saving and closing

    /// Closing mid-way keeps a new habit's draft, unless this launch must not touch his draft. An edit is not kept, and
    /// leaves the half-done new habit as it was.
    @MainActor static func close(_ store: HabitStore, _ draft: HabitDraft, keepsDraft: Bool) {
        guard keepsDraft, draft.editingDefId == nil else { return }
        store.drafts?.save(draft)
    }

    /// „Vállalom": saves through the store (its own offline line on failure); after the first vow the chain reminders
    /// are worth asking for (once; the system remembers the answer).
    @MainActor static func commit(_ store: HabitStore, _ draft: HabitDraft, keepsDraft: Bool,
                                  center: ReminderCenter = SystemReminderCenter()) async -> Bool {
        let ok = await store.save(draft, clearingDraft: keepsDraft)
        if ok { Task { await SzokasReminders.refresh(store, askPermission: true, center: center) } }
        return ok
    }
}

/// One „Vállalom" of either look's wizard: busy from the tap until the wizard is gone. A success stays busy, because the
/// page is still there for its celebration and a second tap would make the habit twice; a failure frees it to try again.
@MainActor @Observable final class SzWizardSave {
    private(set) var busy = false
    private var done = false
    private var closed = false

    func run(_ store: HabitStore, _ draft: HabitDraft, keepsDraft: Bool, center: ReminderCenter = SystemReminderCenter()) async -> Bool {
        guard !busy else { return false }
        busy = true
        let ok = await SzWizardRules.commit(store, draft, keepsDraft: keepsDraft, center: center)
        if ok { done = true } else { busy = false }
        return ok
    }

    /// The celebration's moment, then the wizard goes, unless he closed it himself: another may be open by now.
    func finish(after pause: Duration = .milliseconds(450), _ onClose: () -> Void) async {
        try? await Task.sleep(for: pause)
        if !closed { onClose() }
    }

    /// Closing once the habit is in keeps nothing half-done.
    func close(_ store: HabitStore, _ draft: HabitDraft, keepsDraft: Bool) {
        closed = true
        guard !done else { return }
        SzWizardRules.close(store, draft, keepsDraft: keepsDraft)
    }
}
