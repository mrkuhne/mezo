import SwiftUI
import BoopCore
import BoopDesign

/// Ma's Szokások card (spec 2026-12-11 §4.2): the two chains side by side — ring and forgiving streak — and the
/// habit that comes next in the leading chain with its one button. The card itself opens the room.
struct SzokasokMaCard: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    @State private var celebrate = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var finishing = false

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: 10) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) {
                empty
            } else {
                filled(chains)
            }
        }
    }

    /// The Rutin's chains could not all be created: one quiet capsule and a retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        RZPillRow(symbol: "link", medal: .cocoa, title: "Fejezd be a láncaid",
                  detail: store.lancaidRemaining > 0 ? "\(store.lancaidRemaining) szokás még nincs bent."
                                                     : "Egy koppintás, és kész.") {
            RZIconAction(finishing ? "ellipsis" : "checkmark", label: "Befejezem", style: .white, size: 44) {
                finishing = true
                Task { _ = await store.applyLancaid(plan); finishing = false }
            }
            .disabled(finishing)
        }
    }

    // MARK: Filled

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        return VStack(alignment: .leading, spacing: 14) {
            // the two chains as one pane: serif names, a ring and the forgiving streak each
            Button(action: onOpenRoom) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        Text("SZOKÁSOK").rzLabel(RZ.copperText, tracking: 2)
                        if store.phase == .offline {
                            Image(systemName: "wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(RZ.ink3)
                                .accessibilityLabel("Nincs net")
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.vk(.white.opacity(0.05), light: .white.opacity(0.35))))
                            .overlay(Circle().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            ForEach(Array(chains.prefix(2).enumerated()), id: \.element.key) { i, c in
                                if i > 0 { Rectangle().fill(RZ.hairline).frame(width: 1, height: 70) }
                                half(c)
                            }
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(chains.prefix(2)) { half($0) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .rzPane(padding: 18, radius: RZ.Radius.hero)
                .contentShape(Rectangle())
            }
            .buttonStyle(RZPress(scale: 0.985))
            .accessibilityHint("Megnyitja a Szokások szobát")

            if let lead {
                if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                    nextRow(n, hue: lead.hue)
                } else if lead.isComplete {
                    perfect(lead)
                } else {
                    waiting(lead)
                }
            }
            if let line = store.errorLine {
                Text(line).font(.footnote).foregroundStyle(RZ.ink2)
            }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    private func half(_ c: SzChainView) -> some View {
        HStack(spacing: 10) {
            SzRing(total: c.total, done: c.done, hue: c.hue.color)
            VStack(alignment: .leading, spacing: 4) {
                Text(c.title).font(RZType.rowTitle).foregroundStyle(RZ.ink).lineLimit(2).minimumScaleFactor(0.8)
                SzStreakView(streak: c.streak, hue: c.hue.color, compact: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// The habit that comes next: a cocoa capsule row with the white pill on its right.
    private func nextRow(_ n: SzHabitView, hue: SzHue) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        let sub = (n.anchorCopy.flatMap { $0.isEmpty ? nil : $0 }) ?? n.sourceLine
        return RZPillRow(symbol: "circle.dotted", medal: .cocoa, title: n.title,
                         detail: sub) {
            if !n.derived {
                RZIconAction("checkmark", label: "Megvan", style: .white, size: 44) { Task { await store.tick(n.key) } }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a pipáláshoz")
            } else if let target {
                RZIconAction("plus", label: "Rögzítem", style: .white, size: 44) { onOpenLog(target) }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a rögzítéshez")
            }
        }
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return RZPillRow(symbol: "checkmark", medal: .copper, title: c.hue.perfect, detail: cheer)
            .scaleEffect(celebrate || reduceMotion ? 1 : 0.96).opacity(celebrate || reduceMotion ? 1 : 0.6)
            .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.4)) { celebrate = true } }
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView) -> some View {
        RZPillRow(symbol: "clock", medal: .cocoa, title: "Minden megvan, amit most tehetsz",
                  detail: "A többi este vagy holnap dől el.")
    }

    // MARK: Empty

    private var empty: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SZOKÁSOK").rzLabel(RZ.copperText, tracking: 2).padding(.horizontal, 4)
            RZPillRow(symbol: "sunrise", medal: .cocoa, title: "Építsd fel a reggeli láncod",
                      detail: "3 pici lépés · kb. 3 perc", action: onOpenWizard)
        }
    }
}
