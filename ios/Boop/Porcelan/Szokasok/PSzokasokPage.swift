import SwiftUI
import BoopCore
import BoopDesign

/// **The Szokások page in Porcelán** (row 29, `mezo-r36n9.421.25`): the same store, ticks, routes and states as
/// `SzokasokRoom`. The two chains' dials, streaks and weeks lead in one pressed-in card (the figure on it); each chain is
/// a rope of its habits on one tray — the round tick on the left, the rope between them, a row opens the habit; the
/// reminders, „Atlas javasol" with Atlas's mark and the one primary action „Új szokás" follow.
struct PSzokasokPage: View {
    let store: HabitStore
    var onOpenLog: (SzLogTarget) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var habit: SzHabitView?
    @State private var habitHue: SzHue = .morning
    @State private var wizard: SzWizardLaunch?
    @State private var editChain: String?
    @State private var javasol = false
    /// Counts his own ticks: the success haptic answers his tap, not a tick that arrives from data.
    @State private var ticked = 0
    #if DEBUG
    @State private var debugOpened = false
    #endif

    var body: some View {
        PSzBackPage(title: "Szokások", scene: "szokas", onClose: { dismiss() }) {
            lead
            if !chains.isEmpty {
                ForEach(chains) { chain($0) }
                reminders
            }
            PCAtlasNote(title: "Atlas javasol", text: "Pár pici szokás, ami a láncodhoz illik. Te döntesz.",
                        door: "Mutasd", doorSymbol: "arrow.right") { javasol = true }
            VStack(alignment: .leading, spacing: 10) {
                PCPrimaryButton("Új szokás", symbol: "plus") { wizard = SzWizardLaunch.new(store) }
                    .accessibilityHint("A varázslóval, kb. 3 perc")
                if let line = store.errorLine {
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                }
                Text("Egy kihagyott nap hetente nem szakítja meg a sorozatot. A kímélő napok nem számítanak.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
        .task { await store.refresh(); await store.loadYesterday() }
        .refreshable { await store.refresh(); await store.loadYesterday() }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
        .sheet(isPresented: $javasol) {
            PAtlasJavasolSheet(store: store) { l in
                Task { try? await Task.sleep(for: .milliseconds(450)); wizard = l }   // after the sheet is gone
            }
            .pcSheetStyle([.large])
        }
        .pcHaptic(.success, trigger: ticked)
        .navigationDestination(item: $editChain) { k in PLancSzerkesztoPage(store: store, chainKey: k).vkPage() }
        .navigationDestination(item: $habit) { h in PSzokasHabitPage(store: store, habit: h, hue: habitHue).vkPage() }
        #if DEBUG
        // stills: `-pSzOpen habit|lanc|lancEste|javasol|wizard|edit` opens that screen over the page
        .task {
            guard !debugOpened, let what = UserDefaults.standard.string(forKey: "pSzOpen") else { return }
            debugOpened = true
            try? await Task.sleep(for: .seconds(0.9))
            switch what {
            case "javasol": javasol = true
            case "lanc": editChain = store.chains.first?.key
            case "lancEste": editChain = store.chains.last?.key
            case "wizard": wizard = SzWizardLaunch.new(store)          // row 29b's stills
            case "edit":
                if let c = store.chains.first, let h = c.habits.last { wizard = SzWizardLaunch(draft: .editing(h, chainKey: c.key, chain: c)) }
            default:
                if let c = store.chains.first, let h = c.habits.dropFirst().first { habitHue = c.hue; habit = h }
            }
        }
        #endif
    }

    /// The chains and the load state the page shows; a DEBUG still can force a state (`-pSzState failed|offline|loading|empty`).
    private var chains: [SzChainView] {
        #if DEBUG
        switch PSzokasokPreview.state {
        case "failed", "offline", "loading": return []
        case "empty": return store.chains.map { var c = $0; c.habits = []; c.streak = nil; return c }
        default: break
        }
        #endif
        return store.chains
    }
    private var phase: HabitStore.Phase {
        #if DEBUG
        switch PSzokasokPreview.state {
        case "failed": return .failed
        case "offline": return .offline
        case "loading": return .idle
        default: break
        }
        #endif
        return store.phase
    }

    // MARK: The lead: both chains at a glance

    @ViewBuilder private var lead: some View {
        if chains.isEmpty {
            status
        } else {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: PSz.lead, lead: PSz.lead != nil) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { ForEach(chains) { leadChain($0).frame(maxWidth: .infinity) } }
                    VStack(spacing: 18) { ForEach(chains) { leadChain($0) } }
                }
                .frame(maxWidth: .infinity)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Pici lépések, egymásra fűzve")
        }
    }

    private func leadChain(_ c: SzChainView) -> some View {
        let h = PSz.hue(c.hue)
        let days = c.streak?.streakDays ?? 0
        let restart = days == 0 && (c.streak?.bestStreakDays ?? 0) > 0
        return VStack(spacing: 8) {
            PCDial(value: Double(c.done), max: Double(max(c.total, 1)), hue: h, size: 96, valueText: "\(c.done)/\(c.total)",
                   parts: c.total, accessibilityName: c.title)
            Text(c.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).multilineTextAlignment(.center)
            HStack(spacing: 4) {
                PCSymbol(restart ? "arrow.counterclockwise" : "flame.fill").font(.subheadline.weight(.semibold))
                    .foregroundStyle(restart ? PC.ink3 : h.strong)
                if !restart {
                    Text("\(days)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                }
                if let best = c.streak?.bestStreakDays, best > 0 {
                    PCSymbol("trophy.fill").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3).padding(.leading, 6)
                    Text("\(best)").font(PCFont.number(14, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                }
            }
            PSzWeekBeads(streak: c.streak, hue: h)
            if !c.isActive { PCStatusPill("szünetel", hue: .neutral) }
        }
        .opacity(c.isActive ? 1 : 0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title), \(c.done) kész a \(c.total)-ból. \(PSzWeekBeads.spoken(c.streak))"
                            + (c.isActive ? "" : ". Szünetel"))
    }

    @ViewBuilder private var status: some View {
        switch phase {
        case .failed:
            PCWell {
                HStack(spacing: 12) {
                    Text("Most nem értem el a szokásaidat.").font(PCFont.body).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    PCSecondaryButton("Újra", symbol: "arrow.clockwise") { Task { await store.refresh() } }
                }
            }
        case .offline:
            PCWell {
                Text("Nincs net, és még nincs elmentett állapot.").font(PCFont.body).foregroundStyle(PC.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        default:
            VStack(spacing: PC.gap) {
                PCBone(height: 200, radius: PC.tileRadius)
                PCBone(height: 260, radius: PC.tileRadius)
            }
            .accessibilityElement().accessibilityLabel("Töltöm a szokásaidat")
        }
    }

    // MARK: A chain: its head and its rope

    private func chain(_ c: SzChainView) -> some View {
        let h = PSz.hue(c.hue)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                PCGlyphSeat(PSz.symbol(c.hue), hue: h, size: 40)
                Text(c.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    .lineLimit(2).minimumScaleFactor(0.8)
                if !c.isActive { PCStatusPill("szünetel", hue: .neutral) }
                Spacer(minLength: 8)
                // a visible way in (owner 2026-12-11: the small arrow was not found): a round pencil beside the name
                PCRoundButton("pencil", label: "\(c.title) szerkesztése", size: 40) { editChain = c.key }
                    .accessibilityHint("Átnevezés, szünet, sorrend, szokások pihentetése és törlése")
            }
            if c.habits.isEmpty {
                PCWell { Text(c.emptyLine).font(PCFont.body).foregroundStyle(PC.ink2).frame(maxWidth: .infinity, alignment: .leading) }
            } else {
                PCTray {
                    ForEach(Array(c.habits.enumerated()), id: \.element.key) { i, hv in
                        row(hv, index: i, chain: c)
                    }
                }
                .opacity(c.isActive ? 1 : 0.7)
            }
            if c.overCap {
                Text("Ebben a láncban több mint \(HabitChains.cap) szokás van, egyet érdemes pihentetni.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ hv: SzHabitView, index i: Int, chain c: SzChainView) -> some View {
        let h = PSz.hue(c.hue)
        let last = i == c.habits.count - 1
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                tick(hv, index: i, chain: c)
                if !last {
                    // the rope to the next habit: in the chain's colour when that one is anchored to this one
                    Rectangle().fill(c.habits[i + 1].anchorKey != nil ? h.strong.opacity(0.55) : PC.ink3.opacity(0.22))
                        .frame(width: 3).frame(maxHeight: .infinity)
                        .padding(.bottom, -20)
                        .accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Button { habitHue = c.hue; habit = hv } label: {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hv.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 6) {
                                if hv.derived {
                                    PCSymbol("sparkle").font(.caption.weight(.semibold)).foregroundStyle(h.strong)
                                        .accessibilityLabel("adatból")
                                }
                                Text(PSzLines.caption(hv, index: i, in: c)).font(PCFont.footnote).foregroundStyle(PC.ink3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 4)
                        if let s = hv.strengthPct {
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("\(s)%").font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink2)
                                PCBar(fraction: Double(s) / 100, hue: h, height: 5).frame(width: 40)
                            }
                            .accessibilityElement().accessibilityLabel("erősség \(s) százalék")
                        }
                    }
                    .padding(.top, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityHint("Megnyitja a szokás oldalát")
                if !hv.derived, let y = store.yesterday[hv.key] { yesterday(hv, y, hue: h) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    /// The round tick: a raised disc he taps (the habit's place in the chain on it), filled once done; a habit that
    /// ticks itself from data sits pressed in — read-only, as the grammar says.
    private func tick(_ hv: SzHabitView, index i: Int, chain c: SzChainView) -> some View {
        let h = PSz.hue(c.hue)
        let done = hv.status == .done
        return Button { toggle(hv) } label: {
            ZStack {
                if done {
                    Circle().fill(h.strong)
                    Image(systemName: "checkmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                } else if hv.derived || !c.isActive {
                    PCPressed(radius: 20)
                    Text("\(i + 1)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink3)
                } else {
                    PCRaised(radius: 20)
                    Text("\(i + 1)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink2)
                }
            }
            .frame(width: 40, height: 40)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(PCPress())
        .disabled(hv.derived || !c.isActive)
        .accessibilityLabel("\(hv.title), \(hv.accessibilityState)")
        .accessibilityHint(hv.derived ? "" : (done ? "koppints a visszavonáshoz" : "koppints a pipáláshoz"))
    }

    private func yesterday(_ hv: SzHabitView, _ s: SzStatus, hue: PCHue) -> some View {
        Button { Task { await store.toggleYesterday(hv.key) } } label: {
            HStack(spacing: 5) {
                Image(systemName: s == .done ? "checkmark.circle.fill" : "circle").font(.caption.weight(.semibold))
                Text(s == .done ? "Tegnap megvolt" : "Tegnap is megvolt?").font(PCFont.label)
            }
            .foregroundStyle(s == .done ? hue.text : PC.ink2)
            .frame(minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPlain())
        .accessibilityLabel(s == .done ? "\(hv.title) tegnap megvolt, koppints a visszavonáshoz"
                                       : "\(hv.title) tegnap is megvolt? Koppints a pipáláshoz")
    }

    private func toggle(_ hv: SzHabitView) {
        if hv.status != .done { ticked += 1 }
        Task { if hv.status == .done { await store.untick(hv.key) } else { await store.tick(hv.key) } }
    }

    // MARK: Emlékeztetők

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCCalmCard("Emlékeztetők", icon: "bell.fill", hue: .food) {
                reminderRow(evening: false)
                PCRule(inset: 56)
                reminderRow(evening: true)
            }
        }
    }

    private func reminderRow(evening: Bool) -> some View {
        let hue: SzHue = evening ? .evening : .morning
        let on = evening ? store.reminders.eveningOn : store.reminders.morningOn
        let own = evening ? store.reminders.eveningAt : store.reminders.morningAt
        let at = evening ? store.reminderTimes.evening : store.reminderTimes.morning
        let source: String = own != nil ? "a saját időpontod"
            : evening ? (store.bed.map { "lefekvés (\($0.text)) előtt egy órával" } ?? "nincs lefekvési célod, ezért 22:30")
                      : (store.wake.map { "ébredés (\($0.text)) után 10 perccel" } ?? "nincs ébredési időd, ezért 06:30")
        let title = evening ? HabitReminders.eveningTitle : HabitReminders.morningTitle
        return VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { on }, set: { _ in
                if evening { store.reminders.eveningOn.toggle() } else { store.reminders.morningOn.toggle() }
                if !on { Task { await SzokasReminders.refresh(store, askPermission: true) } }
            }).haptic()) {
                HStack(spacing: 12) {
                    PCGlyphSeat("bell.fill", hue: PSz.hue(hue), size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Text(on ? "\(at.text) · \(source)" : "kikapcsolva").font(PCFont.footnote).foregroundStyle(PC.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .tint(PC.action)
            .accessibilityLabel(evening ? "Esti emlékeztető" : "Reggeli emlékeztető")
            .accessibilityValue(on ? "bekapcsolva, \(at.text), \(source)" : "kikapcsolva")
            if on {
                HStack(spacing: 10) {
                    DatePicker("Időpont", selection: Binding(
                        get: { Calendar.current.date(bySettingHour: at.hour, minute: at.minute, second: 0, of: Date()) ?? Date() },
                        set: { d in
                            let comps = Calendar.current.dateComponents([.hour, .minute], from: d)
                            let clock = SzClock(comps.hour ?? 0, comps.minute ?? 0)
                            if evening { store.reminders.eveningAt = clock } else { store.reminders.morningAt = clock }
                        }).haptic(), displayedComponents: .hourAndMinute)
                        .labelsHidden().pcOpenTap().tint(PC.action)
                    if own != nil {
                        Button("Rutin szerint") {
                            if evening { store.reminders.eveningAt = nil } else { store.reminders.morningAt = nil }
                        }
                        .buttonStyle(PCPlain())
                        .font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.actionText)
                        .frame(minHeight: 44)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 40)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
}
