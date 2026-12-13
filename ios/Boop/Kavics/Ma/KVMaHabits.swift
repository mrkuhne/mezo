import SwiftUI
import BoopCore
import BoopDesign

// Szokások on Ma in the Kavics look: „Most jön” (the next habit step, with every state of the old card) and the
// chains as a two-column grid. Same store, same actions.

extension SzHue {
    /// Morning sage, evening lavender.
    var kvMaHue: KVHue { self == .evening ? .lavender : .sage }
}

/// „Most jön”: the leading chain's next step with its one button — or the celebration, the waiting line, the wizard
/// door when there are no chains yet, and the „Fejezd be a láncaid” line.
struct KVMaNext: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    @State private var celebrate = false
    @State private var finishing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        VStack(spacing: KV.s12) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) {
                empty
            } else if let lead {
                if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                    next(n, in: lead)
                } else if lead.isComplete {
                    perfect(lead)
                } else {
                    waiting(lead)
                }
            }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    /// The Rutin's chains could not all be created: one quiet line and a retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        KVNotice(text: "Fejezd be a láncaid. " + (store.lancaidRemaining > 0
                                                      ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                      : "Minden szokás bent van, egy koppintás, és kész."),
                 symbol: "link", hue: .sage, actionTitle: finishing ? "…" : "Befejezem") {
            guard !finishing else { return }
            finishing = true
            Task { _ = await store.applyLancaid(plan); finishing = false }
        }
    }

    private func next(_ n: SzHabitView, in lead: SzChainView) -> some View {
        let hue = lead.hue.kvMaHue
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        return VStack(alignment: .leading, spacing: KV.s16) {
            HStack(alignment: .center, spacing: KV.s16) {
                KVRing(value: lead.total > 0 ? Double(lead.done) / Double(lead.total) : 0, hue: hue, size: 68, line: 8) {
                    Text("\(lead.done)/\(lead.total)").font(KVType.numS).foregroundStyle(KV.ink)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(lead.done) kész a \(lead.total)-ból")
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Most jön").kvLabel(hue.ink)
                        if store.phase == .offline { KVChip(text: "nincs net") }
                    }
                    Text(n.title).font(KVType.headline).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                    if let a = n.anchorCopy, !a.isEmpty {
                        Text(a).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                    } else if let s = n.sourceLine {
                        Text(s).font(KVType.caption).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            if !n.derived {
                KVPillButton(title: "Megvan", kind: .primary, symbol: "checkmark", hue: hue) { Task { await store.tick(n.key) } }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a pipáláshoz")
            } else if let target {
                KVPillButton(title: "Rögzítem", kind: .secondary) { onOpenLog(target) }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a rögzítéshez")
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvRaised(tint: hue.tint)
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        let hue = c.hue.kvMaHue
        return HStack(spacing: KV.s12) {
            Image(systemName: "checkmark.circle").font(.system(size: 26, weight: .light)).foregroundStyle(hue.ink)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.hue.perfect).font(KVType.headline).foregroundStyle(KV.ink)
                Text("Ünneplésül: \(cheer)").font(KVType.caption).foregroundStyle(KV.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(KV.s16).frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: hue.tint)
        .scaleEffect(celebrate || reduceMotion ? 1 : 0.96).opacity(celebrate || reduceMotion ? 1 : 0.6)
        .onAppear { withAnimation(KVMotion.pick(KVMotion.settle, reduce: reduceMotion)) { celebrate = true } }
        .accessibilityElement(children: .combine)
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView) -> some View {
        HStack(spacing: KV.s12) {
            KVIcon(glyph: .leaf, size: 24).foregroundStyle(c.hue.kvMaHue.ink)
            VStack(alignment: .leading, spacing: 2) {
                Text("Minden megvan, amit most tehetsz").font(KVType.bodyStrong).foregroundStyle(KV.ink)
                Text("A többi este dől el, vagy holnap reggel az alvásodból.").font(KVType.caption).foregroundStyle(KV.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(KV.s16).frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
        .accessibilityElement(children: .combine)
    }

    /// No chains yet: the door to the wizard.
    private var empty: some View {
        Button(action: onOpenWizard) {
            HStack(spacing: KV.s16) {
                KVRing(value: 0, hue: .sage, size: 60, line: 7) { KVIcon(glyph: .leaf, size: 22).foregroundStyle(KVHue.sage.ink) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Szokások").kvLabel(KVHue.sage.ink)
                    Text("Építsd fel a reggeli láncod").font(KVType.headline).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading)
                    Text("3 pici lépés, egymásra fűzve. Kb. 3 perc.").font(KVType.caption).foregroundStyle(KV.ink2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KV.ink3)
            }
            .padding(KV.s20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .kvRaised(tint: KVHue.sage.tint)
            .contentShape(RoundedRectangle(cornerRadius: KV.rCard, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .combine)
    }
}

/// The chains as a grid of raised tiles: the filling ring, the name, the forgiving streak, this week's seven days.
struct KVMaHabits: View {
    let store: HabitStore
    let index: Int
    let onOpenRoom: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let chains = Array(store.chains.filter(\.isActive).prefix(2))
        let stacked = typeSize.isAccessibilitySize
        KVMaSection(index: index, title: "SZOKÁSOK", trailing: {
            if store.phase == .offline { KVChip(text: "nincs net") }
        }, content: {
            VStack(alignment: .leading, spacing: KV.s12) {
                (stacked ? AnyLayout(VStackLayout(spacing: KV.s12)) : AnyLayout(HStackLayout(alignment: .top, spacing: KV.s12))) {
                    ForEach(chains) { tile($0) }
                    if chains.count == 1, !stacked { Color.clear.frame(maxWidth: .infinity) }
                }
                .fixedSize(horizontal: false, vertical: !stacked)
                if let line = store.errorLine {
                    Text(line).font(KVType.caption).foregroundStyle(KV.ink2)
                }
            }
        })
    }

    private func tile(_ c: SzChainView) -> some View {
        let hue = c.hue.kvMaHue
        let days = c.streak?.streakDays ?? 0
        let week = weekStates(c.streak)
        return Button(action: onOpenRoom) {
            VStack(alignment: .leading, spacing: KV.s12) {
                HStack(spacing: KV.s12) {
                    KVRing(value: c.total > 0 ? Double(c.done) / Double(c.total) : 0, hue: hue, size: 54, line: 7) {
                        Text("\(c.done)/\(c.total)").font(KVType.caption).foregroundStyle(KV.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(c.title).font(KVType.bodyStrong).foregroundStyle(KV.ink)
                        .multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.85)
                    if days == 0, (c.streak?.bestStreakDays ?? 0) > 0 {
                        Text("Kezdjük újra").font(KVType.caption).foregroundStyle(KV.ink2)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(days)").font(KVType.numM).foregroundStyle(KV.ink)
                            Text("nap").font(KVType.caption).foregroundStyle(KV.ink2)
                        }
                    }
                }
                HStack(spacing: 4) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, s in
                        switch s {
                        case .done: Circle().fill(hue.strong).frame(width: 8, height: 8)
                        case .forgiven: Circle().strokeBorder(hue.strong, lineWidth: 1.5).frame(width: 8, height: 8)
                        case .missed: Circle().fill(KVHue.brick.soft).frame(width: 8, height: 8)
                        case .skipped, .ahead: Circle().fill(KV.well).frame(width: 8, height: 8)
                        }
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(KV.s16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .kvRaised(radius: KV.rTile, lift: 0.8)
            .contentShape(RoundedRectangle(cornerRadius: KV.rTile, style: .continuous))
        }
        .buttonStyle(.kvPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title). \(c.done) kész a \(c.total)-ból. " + streakLabel(c.streak, days: days))
        .accessibilityHint("Megnyitja a Szokások szobát")
        .accessibilityAddTraits(.isButton)
    }

    private func weekStates(_ streak: SzStreak?) -> [SzWeekState] {
        let w = streak?.week.map(\.state) ?? []
        return w.count == 7 ? w : Array(repeating: .ahead, count: 7)
    }

    private func streakLabel(_ streak: SzStreak?, days: Int) -> String {
        var s = days == 0 ? "Még nincs sorozat" : "\(days) napos sorozat"
        if streak?.forgivenThisWeek == true { s += ", egy kihagyást ezen a héten elengedtünk" }
        return s
    }
}
