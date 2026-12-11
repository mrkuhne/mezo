import SwiftUI
import BoopCore
import BoopDesign

/// The Rutin's „Láncaid" step (spec §4.8): the two chains the goal asks for, as bead previews — his own habits and the
/// core ones that would be added („új"). Így jó · Átírom (tap a new bead to leave it out) · Most kihagyom.
/// Nothing is created here; the approve does it (best effort).
struct RTLancaidHero: View {
    var body: some View {
        HStack(spacing: -10) {
            VKGlossIcon(symbol: "circle", hue: VK.terheles, size: 30, art: "ikon-morning").frame(width: 76, height: 76)
            VKGlossIcon(symbol: "circle", hue: VK.alvas, size: 30, art: "ikon-evening").frame(width: 76, height: 76)
        }
        .accessibilityHidden(true)
    }
}

struct RTLancaid: View {
    @Environment(RTModel.self) private var d
    @Environment(HabitStore.self) private var store: HabitStore?
    @State private var editing = false

    private var proposal: (morning: [SzProposedHabit], evening: [SzProposedHabit]) {
        LancaidProposal.make(goal: d.draft.goal, existing: store?.chains ?? [], resting: store?.restingMetrics ?? [])
    }

    /// What is on now: the proposal, or his edited copy.
    private var shown: (morning: [SzProposedHabit], evening: [SzProposedHabit]) {
        if case .edited(let m, let e)? = d.draft.lancaid { return (m, e) }
        return proposal
    }

    private var skipped: Bool { d.draft.lancaid == .skip }

    var body: some View {
        VStack(spacing: 14) {
            chainCard("Reggeli lánc", shown.morning, all: proposal.morning, hue: VK.terheles, evening: false)
            chainCard("Esti lánc", shown.evening, all: proposal.evening, hue: VK.alvas, evening: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { choices }
                VStack(spacing: 10) { choices }
            }
            Text(editing ? "Koppints egy új szokásra, ha most nem kéred. A sajátjaid maradnak."
                 : "Ezek az adataidból pipálódnak — neked csak csinálnod kell. Később a Szokások szobában bármit átírhatsz.")
                .font(.footnote).foregroundStyle(VK.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .task { await store?.refresh() }                          // propose against the chains as they are now
    }

    @ViewBuilder private var choices: some View {
        let accepted = d.draft.lancaid == nil || d.draft.lancaid == .accept
        choice("Így jó", on: accepted && !editing) { editing = false; d.draft.lancaid = .accept }
        choice("Átírom", on: editing || { if case .edited? = d.draft.lancaid { return true } else { return false } }()) {
            editing = true
            if case .edited? = d.draft.lancaid {} else { d.draft.lancaid = .edited(morning: proposal.morning, evening: proposal.evening) }
        }
        choice("Most kihagyom", on: skipped) { editing = false; d.draft.lancaid = .skip }
    }

    private func chainCard(_ title: String, _ habits: [SzProposedHabit], all: [SzProposedHabit], hue: Color, evening: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(VK.ink)
            ForEach(Array(all.enumerated()), id: \.element.id) { i, h in
                let kept = habits.contains(h)
                Button { if editing, h.isNew { toggle(h, evening: evening) } } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            if i < all.count - 1 { Rectangle().fill(hue.opacity(0.4)).frame(width: 3).offset(y: 22) }
                            Circle().fill(kept ? (h.isNew ? hue : hue.opacity(0.25)) : VK.track).frame(width: 30, height: 30)
                            if kept { Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(h.isNew ? VK.onHue : hue) }
                        }
                        .frame(width: 30, height: 40)
                        Text(h.title).font(.subheadline.weight(h.isNew ? .semibold : .regular)).foregroundStyle(kept ? VK.ink : VK.ink3)
                            .strikethrough(!kept)
                        Spacer()
                        if h.isNew {
                            Text(kept ? "új" : "kimarad").font(.caption.weight(.bold)).foregroundStyle(kept ? VK.onHue : VK.ink2)
                                .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(kept ? hue : VK.track))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .allowsHitTesting(editing && h.isNew)
                .accessibilityLabel(h.isNew ? "\(h.title), \(kept ? "új" : "kimarad")" : "\(h.title), már a láncodban")
            }
            if all.isEmpty { Text("Ide most nem kell új szokás.").font(.footnote).foregroundStyle(VK.ink2) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }.vkTint(hue, strength: 0.10)
        .opacity(skipped ? 0.45 : 1)
    }

    private func choice(_ t: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? VK.onHue : VK.ink)
                .lineLimit(1).fixedSize().padding(.horizontal, 12)
                .padding(.vertical, 11).frame(maxWidth: .infinity)
                .background(Capsule().fill(on ? VK.regen : VK.track))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private func toggle(_ h: SzProposedHabit, evening: Bool) {
        guard case .edited(var m, var e)? = d.draft.lancaid else { return }
        if evening { if let i = e.firstIndex(of: h) { e.remove(at: i) } else { e = proposal.evening.filter { e.contains($0) || $0 == h } } }
        else { if let i = m.firstIndex(of: h) { m.remove(at: i) } else { m = proposal.morning.filter { m.contains($0) || $0 == h } } }
        d.draft.lancaid = .edited(morning: m, evening: e)
    }
}

extension RTJovahagy {
    /// The recap line for „Láncaid".
    static func lancaidLine(_ draft: RutinDraft, store: HabitStore?) -> (String, String) {
        guard let plan = LancaidProposal.plan(choice: draft.lancaid, goal: draft.goal, existing: store?.chains ?? [],
                                              resting: store?.restingMetrics ?? []) else {
            return ("Szokásláncok: most nem", draft.lancaid == .skip ? "kihagytad, a Szokások szobában bármikor" : "minden megvan bennük")
        }
        let n = (plan.morning + plan.evening).filter(\.isNew).count
        return ("Szokásláncok: \(n) új szokás", (plan.morning + plan.evening).filter(\.isNew).map(\.title).joined(separator: ", "))
    }
}
