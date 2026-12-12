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
    @Environment(\.dynamicTypeSize) private var typeSize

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

    /// The Rutin's chains could not all be created: one quiet line and a retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Fejezd be a láncaid").font(.headline).foregroundStyle(VK.ink)
                Text(store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                : "Minden szokás bent van, egy koppintás, és kész.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            // the whole pill answers, on 44 pt (it used to be the word only)
            Button {
                finishing = true
                Task { _ = await store.applyLancaid(plan); finishing = false }
            } label: {
                Text(finishing ? "…" : "Befejezem").font(.subheadline.weight(.bold)).foregroundStyle(VK.onHue)
                    .padding(.horizontal, 14).padding(.vertical, 9).background(Capsule().fill(VK.regen))
                    .atTouch(vertical: 3)
            }
            .buttonStyle(.plain)
            .disabled(finishing)
        }
        .padding(14).background { VKGlass() }
    }

    // MARK: Filled

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        let hue = lead?.hue ?? .morning
        // the layout exploration (mezo-r36n9.415): the same chains, step and button on the canvas, or as two tiles
        switch MaLayout.form(.szokasok) {
        case .open: return AnyView(canvas(chains, lead: lead))
        case .module: return AnyView(tiles(chains, lead: lead))
        case .card: break
        }
        return AnyView(VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpenRoom) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        MaChip(text: "Szokások")
                        if store.phase == .offline {
                            Text("nincs net").font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                                .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(VK.track))
                        }
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                        Spacer(minLength: 0)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            ForEach(Array(chains.prefix(2).enumerated()), id: \.element.key) { i, c in
                                if i > 0 { Rectangle().fill(VK.hairline).frame(width: 1, height: 70) }
                                half(c)
                            }
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(chains.prefix(2)) { half($0) }
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
                Text(line).font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        .maPainted(hue.color, art: "kaja-\(hue.art)", plate: MaPlate.szokasok)   // the Ma painted card (mezo-r36n9.400)
        .sensoryFeedback(.success, trigger: lead?.isComplete == true))
    }

    /// The block's name, the offline mark and the arrow: the head that opens the room (canvas and tiles).
    private var openHead: some View {
        Button(action: onOpenRoom) {
            HStack(spacing: 8) {
                ATCanvasHead(title: "Szokások", chevron: true).fixedSize()
                if store.phase == .offline {
                    Text("nincs net").font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(VK.track))
                }
                Spacer(minLength: 0)
            }
            .atTouch(vertical: 10)   // the head is one line of type: its touch area is 44 pt
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a Szokások szobát")
    }

    /// What the leading chain asks for now: the next habit with its button, the finished chain, or the wait.
    @ViewBuilder private func status(_ lead: SzChainView?, boxed: Bool, stacked: Bool = false) -> some View {
        if let lead {
            if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                nextRow(n, hue: lead.hue, boxed: boxed, stacked: stacked)
            } else if lead.isComplete {
                perfect(lead, boxed: boxed)
            } else {
                waiting(lead, boxed: boxed)
            }
        }
    }

    /// On the canvas: each chain as a line of segments with its count and streak, then the next step as one line.
    private func canvas(_ chains: [SzChainView], lead: SzChainView?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            openHead
            Button(action: onOpenRoom) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 18) { ForEach(chains.prefix(2)) { strip($0) } }
                    VStack(alignment: .leading, spacing: 14) { ForEach(chains.prefix(2)) { strip($0) } }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a Szokások szobát")
            status(lead, boxed: false, stacked: typeSize.isAccessibilitySize)
            if let line = store.errorLine { Text(line).font(.footnote).foregroundStyle(VK.ink2) }
        }
        .padding(.horizontal, 6)
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    private func strip(_ c: SzChainView) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(c.title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text("\(c.done) / \(c.total)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(VK.ink2)
                    .accessibilityHidden(true)
            }
            SzBar(total: c.total, done: c.done, hue: c.hue.color)
            SzStreakView(streak: c.streak, hue: c.hue.color, compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Two tiles leaning together: the chain that leads now is the wide one and carries the next step; the other
    /// is a narrow tile with its ring and streak.
    private func tiles(_ chains: [SzChainView], lead: SzChainView?) -> some View {
        let pair = Array(chains.prefix(2))
        return VStack(alignment: .leading, spacing: 10) {
            openHead.padding(.horizontal, 6)
            // the organic bento of the shared kit: side by side while the tiles fit, stacked when they do not
            ATBento { row in tilePair(pair, lead: lead, row: row) }
            if let line = store.errorLine { Text(line).font(.footnote).foregroundStyle(VK.ink2).padding(.horizontal, 6) }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    @ViewBuilder private func tilePair(_ pair: [SzChainView], lead: SzChainView?, row: Bool) -> some View {
        ForEach(Array(pair.enumerated()), id: \.element.key) { i, c in
            let leads = c.key == lead?.key || pair.count == 1
            let lean: ATLean = !row || pair.count == 1 ? .none : (i == 0 ? .leading : .trailing)
            VStack(alignment: .leading, spacing: 12) {
                Button(action: onOpenRoom) {
                    Group {
                        if leads || !row { half(c, capUnit: MaLayout.isFinal) } else {
                            VStack(alignment: .leading, spacing: 8) {
                                SzRing(total: c.total, done: c.done, hue: c.hue.color)
                                Text(c.title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                                SzStreakView(streak: c.streak, hue: c.hue.color, compact: true)
                                    .dynamicTypeSize(...(MaLayout.isFinal ? DynamicTypeSize.xxLarge : DynamicTypeSize.accessibility5))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a Szokások szobát")
                if leads { status(lead, boxed: false, stacked: row || typeSize.isAccessibilitySize) }
            }
            .modifier(SzTileForm(leads: leads, morning: c.hue == .morning, lean: lean))
            .frame(minWidth: row && !leads ? 118 : nil, maxWidth: row && !leads ? 128 : .infinity)
        }
    }

    /// `capUnit`: the streak's unit never outgrows its (fixed-size) number at the accessibility text sizes.
    private func half(_ c: SzChainView, capUnit: Bool = false) -> some View {
        HStack(spacing: 10) {
            SzRing(total: c.total, done: c.done, hue: c.hue.color)
            VStack(alignment: .leading, spacing: 4) {
                Text(c.title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                SzStreakView(streak: c.streak, hue: c.hue.color, compact: true)
                    .dynamicTypeSize(...(capUnit ? DynamicTypeSize.xxLarge : DynamicTypeSize.accessibility5))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func nextRow(_ n: SzHabitView, hue: SzHue, boxed: Bool = true, stacked: Bool = false) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        // in a tile the button stands under the words; elsewhere beside them
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
            VKGlossIcon(symbol: "circle", hue: hue.color, size: 15, art: n.art(hue)).frame(width: 38, height: 38)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Most jön").font(.caption.weight(.semibold)).foregroundStyle(hue.text)
                Text(n.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                if let a = n.anchorCopy, !a.isEmpty { Text(a).font(.caption).foregroundStyle(VK.ink2) }
                else if let s = n.sourceLine { Text(s).font(.caption).foregroundStyle(VK.ink2) }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            }
            if !n.derived {
                pill("Megvan", hue: hue) { Task { await store.tick(n.key) } }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a pipáláshoz")
            } else if let target {
                pill("Rögzítem", hue: hue) { onOpenLog(target) }
                    .accessibilityLabel("\(n.title), \(n.accessibilityState), koppints a rögzítéshez")
            }
        }
        .modifier(SzInset(on: boxed, fill: VK.track))
    }

    @ViewBuilder private func pill(_ title: String, hue: SzHue, action: @escaping () -> Void) -> some View {
        if VKLook.current.grafit {
            // Graphite: a small capsule with a check, forest for the morning chain and petrol for the evening one
            Button(action: action) {
                GRCapsuleLabel(title, kind: hue == .morning ? .go : .action, size: .small, arrow: "checkmark")
            }
            .buttonStyle(GRPress())
        } else { pillClassic(title, hue: hue, action: action) }
    }

    private func pillClassic(_ title: String, hue: SzHue, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.bold)).foregroundStyle(VK.onHue)
                .padding(.horizontal, 16).padding(.vertical, 10).background(Capsule().fill(hue.color))
                .atTouch(vertical: 3)   // a 40 pt pill answers on 46
        }
        .buttonStyle(.plain)
    }

    private func perfect(_ c: SzChainView, boxed: Bool = true) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return HStack(spacing: 10) {
            RTTick(color: c.hue.color, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(c.hue.perfect).font(.headline).foregroundStyle(VK.ink)
                Text("Ünneplésül: \(cheer)").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SzInset(on: boxed, fill: c.hue.color.opacity(0.18)))
        .scaleEffect(celebrate || reduceMotion ? 1 : 0.96).opacity(celebrate || reduceMotion ? 1 : 0.6)
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.4)) { celebrate = true } }
        .accessibilityElement(children: .combine)
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView, boxed: Bool = true) -> some View {
        HStack(spacing: 10) {
            VKGlossIcon(symbol: "circle", hue: c.hue.color, size: 14, art: c.hue.art).frame(width: 34, height: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Minden megvan, amit most tehetsz").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text("A többi este dől el, vagy holnap reggel az alvásodból.").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SzInset(on: boxed, fill: VK.track))
        .accessibilityElement(children: .combine)
    }

    // MARK: Empty

    private var empty: some View {
        Button(action: onOpenWizard) {
            HStack(spacing: 12) {
                ZStack {
                    SzRing(total: 3, done: 0, hue: VK.terheles, size: 52, line: 6, label: "")
                    VKGlossIcon(symbol: "circle", hue: VK.terheles, size: 14, art: "ikon-morning").frame(width: 30, height: 30)
                }
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Szokások").font(.caption.weight(.semibold)).foregroundStyle(VKHue.terheles.text)
                    Text("Építsd fel a reggeli láncod").font(.headline).foregroundStyle(VK.ink)
                    Text("3 pici lépés, egymásra fűzve. Kb. 3 perc.").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
            }
            .maPainted(VK.terheles, art: nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// The inset under a status row (the card), or nothing (the row stands on the canvas or in its tile).
private struct SzInset: ViewModifier {
    let on: Bool
    let fill: Color
    func body(content: Content) -> some View {
        if on { content.padding(12).background(RoundedRectangle(cornerRadius: 18).fill(fill)) } else { content }
    }
}

/// A chain as a line of segments, one per habit, the done ones lit (the ring, laid out flat).
struct SzBar: View {
    let total: Int, done: Int, hue: Color
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Capsule().fill(i < done ? hue : VK.track).frame(height: 7)
            }
        }
        .accessibilityElement().accessibilityLabel("\(done) kész a \(total)-ból")
    }
}

/// A habit tile's surface by look: the Living Atlas bento tile, or — in the Graphite look — a soft tinted tile with
/// faint contours (forest wash for the morning chain, blue wash for the evening one), no border, no plate.
private struct SzTileForm: ViewModifier {
    let leads: Bool
    let morning: Bool
    let lean: ATLean
    func body(content: Content) -> some View {
        if VKLook.current.grafit {
            content.padding(15)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .grTile(morning ? .forest : .ocean, lean: lean == .trailing, contours: leads, seed: morning ? 1.4 : 3.1)
        } else {
            content.atTile(leads ? .pigment(morning ? .ocean : .sea, .corner) : .calm, lean: lean, padding: 14) {
                if leads { MaPlate.szokasok }
            }
        }
    }
}
