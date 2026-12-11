import SwiftUI
import BoopCore
import BoopDesign

/// The Szokások room (spec 2026-12-11 §4.3): both chains' rings and best streaks in the hero, then each chain as a
/// rope of its habits — ticks, „adatból", what it follows, how strong it is — with yesterday's forgotten ticks.
struct SzokasokRoom: View {
    let store: HabitStore
    var onOpenLog: (SzLogTarget) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var habit: SzHabitView?
    @State private var habitHue: SzHue = .morning
    @State private var wizard: SzWizardLaunch?
    @State private var editChain: String?
    @State private var javasol = false

    var body: some View {
        ScrollView {
            VStack(spacing: VK.gap) {
                hero
                VStack(spacing: VK.gap) {
                    if store.chains.isEmpty {
                        status
                    }
                    ForEach(store.chains) { c in chain(c) }
                    if !store.chains.isEmpty { reminders }
                    VKSectionTitle("Építs újat")
                    HStack(spacing: 12) {
                        build("Új szokás", "a varázslóval, 3 perc", "ikon-target", VK.regen) { wizard = SzWizardLaunch.new(store) }
                        build("Boop javasol", "pár ötlet a láncodhoz", "ikon-experts", VK.alvas) { javasol = true }
                    }
                    if let line = store.errorLine {
                        Text(line).font(.footnote).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("Egy kihagyott nap hetente nem szakítja meg a sorozatot. A kímélő napok nem számítanak.")
                        .font(.footnote).foregroundStyle(VK.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea()).ignoresSafeArea(edges: .top)
        .overlay(alignment: .topLeading) {
            VKCloseButton(symbol: "chevron.left", label: "Vissza") { dismiss() }.padding(.leading, 16).padding(.top, 8)
        }
        .navigationBarBackButtonHidden()
        .task { await store.refresh(); await store.loadYesterday() }
        .refreshable { await store.refresh(); await store.loadYesterday() }
        .fullScreenCover(item: $wizard) { l in SzokasVarazslo(store: store, draft: l.draft) { wizard = nil } }
        .sheet(isPresented: $javasol) {
            BoopJavasolSheet(store: store) { l in
                Task { try? await Task.sleep(for: .milliseconds(450)); wizard = l }   // after the sheet is gone
            }
        }
        .navigationDestination(item: $editChain) { k in LancSzerkeszto(store: store, chainKey: k).vkPage() }
        .navigationDestination(item: $habit) { h in SzokasHabitPage(store: store, habit: h, hue: habitHue).vkPage() }
        .vkScheme()
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 12) {
            Spacer().frame(height: 64)
            Text("Szokások").font(.largeTitle.weight(.bold)).foregroundStyle(.white)
            Text("Pici lépések, egymásra fűzve").font(.subheadline).foregroundStyle(.white.opacity(0.85))
            if !store.chains.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 28) { ForEach(store.chains) { heroChain($0) } }
                    VStack(spacing: 18) { ForEach(store.chains) { heroChain($0) } }
                }
                .padding(.top, 6)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 26).frame(maxWidth: .infinity)
        .background { RTLivingHero(tone: .ma) }
    }

    private func heroChain(_ c: SzChainView) -> some View {
        VStack(spacing: 8) {
            SzRing(total: c.total, done: c.done, hue: c.hue.color, size: 104, line: 11)
            Text(c.title).font(.subheadline.weight(.bold)).foregroundStyle(.white)
            HStack(spacing: 4) {
                Text("\(c.streak?.streakDays ?? 0) nap").font(.footnote.weight(.bold))
                if let best = c.streak?.bestStreakDays, best > 0 { Text("· legjobb \(best)").font(.footnote) }
            }
            .foregroundStyle(.white.opacity(0.9))
            if !c.isActive { Text("szünetel").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8)) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var status: some View {
        switch store.phase {
        case .failed:
            RTCard(tint: VK.terheles) {
                Text("Most nem értem el a szokásaidat.").font(.subheadline).foregroundStyle(VK.ink)
                Button("Újra") { Task { await store.refresh() } }.font(.subheadline.weight(.bold)).foregroundStyle(VKHue.terheles.text)
            }
        case .offline:
            RTCard(tint: VK.terheles) { Text("Nincs net, és még nincs elmentett állapot.").font(.subheadline).foregroundStyle(VK.ink) }
        default:
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 30)
        }
    }

    // MARK: A chain

    private func chain(_ c: SzChainView) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VKGlossIcon(symbol: "circle", hue: c.hue.color, size: 15, art: c.hue.art).frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                    Text(c.isActive ? "\(c.done) / \(c.total) ma" : "szünetel").font(.footnote).foregroundStyle(VK.ink2)
                }
                Spacer()
                SzStreakView(streak: c.streak, hue: c.hue.color)
            }
            if c.habits.isEmpty {
                Text("Még nincs benne szokás.").font(.subheadline).foregroundStyle(VK.ink2)
            }
            VStack(spacing: 0) {
                ForEach(Array(c.habits.enumerated()), id: \.element.key) { i, h in
                    row(h, index: i, chain: c)
                }
            }
            if c.overCap {
                Text("Ebben a láncban több mint \(HabitChains.cap) szokás van — egyet érdemes pihentetni.")
                    .font(.footnote).foregroundStyle(VK.ink2)
            }
            // a visible way in (owner 2026-12-11: the small arrow was not found)
            Button { editChain = c.key } label: {
                HStack(spacing: 8) {
                    Text("Lánc szerkesztése").font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
                }
                .foregroundStyle(VK.ink)
                .padding(.horizontal, 14).frame(minHeight: 44)
                .background(Capsule().fill(VK.track))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(c.title) szerkesztése")
            .accessibilityHint("Átnevezés, szünet, sorrend, szokások törlése")
        }
        .padding(16).background { VKGlass() }.vkTint(c.hue.color, strength: 0.10)
        .opacity(c.isActive ? 1 : 0.7)
    }

    private func row(_ h: SzHabitView, index i: Int, chain c: SzChainView) -> some View {
        let last = i == c.habits.count - 1
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Button { tap(h) } label: {
                    ZStack {
                        if h.status == .done { RTTick(color: c.hue.color, size: 30) }
                        else {
                            Circle().fill(VK.track).frame(width: 30, height: 30)
                            Text("\(i + 1)").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                        }
                    }
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(h.derived || !c.isActive)
                .accessibilityLabel("\(h.title), \(h.accessibilityState)")
                .accessibilityHint(h.derived ? "" : (h.status == .done ? "koppints a visszavonáshoz" : "koppints a pipáláshoz"))
                if !last {
                    Rectangle().fill(c.habits[i + 1].anchorKey != nil ? c.hue.color.opacity(0.55) : VK.track)
                        .frame(width: 3, height: 26)
                }
            }
            Button { habitHue = c.hue; habit = h } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(h.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            if h.derived {
                                Text("adatból").font(.caption2.weight(.bold)).foregroundStyle(c.hue.text)
                                    .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(c.hue.color.opacity(0.15)))
                            }
                            Text(caption(h, index: i, chain: c)).font(.caption).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !h.derived, let y = store.yesterday[h.key] { yesterdayToggle(h, y, hue: c.hue) }
                    }
                    Spacer()
                    if let s = h.strengthPct {
                        VStack(alignment: .trailing, spacing: 3) {
                            Text("\(s)%").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                            RTFillLine(fraction: Double(s) / 100, color: c.hue.color, delay: 0.4 + Double(i) * 0.05).frame(width: 44)
                        }
                        .accessibilityElement().accessibilityLabel("erősség \(s) százalék")
                    }
                }
                .padding(.top, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja a szokás oldalát")
        }
    }

    private func yesterdayToggle(_ h: SzHabitView, _ s: SzStatus, hue: SzHue) -> some View {
        Button { Task { await store.toggleYesterday(h.key) } } label: {
            HStack(spacing: 5) {
                Image(systemName: s == .done ? "checkmark.circle.fill" : "circle").font(.caption)
                Text(s == .done ? "Tegnap megvolt" : "Tegnap is megvolt?").font(.caption.weight(.semibold))
            }
            .foregroundStyle(s == .done ? hue.text : VK.ink2)
            .padding(.top, 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s == .done ? "\(h.title) tegnap megvolt, koppints a visszavonáshoz" : "\(h.title) tegnap is megvolt? Koppints a pipáláshoz")
    }

    private func caption(_ h: SzHabitView, index i: Int, chain c: SzChainView) -> String {
        if let s = h.sourceLine, h.timing != .now { return s }
        if let a = h.anchorCopy, !a.isEmpty { return a }
        if let k = h.anchorKey, let anchor = c.habits.first(where: { $0.key == k }) { return "miután: \(anchor.title.lowercased())" }
        return i == 0 ? "a lánc eleje" : "miután: \(c.habits[i - 1].title.lowercased())"
    }

    // MARK: Emlékeztetők

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle("Emlékeztetők")
            VStack(spacing: 0) {
                reminderRow(evening: false)
                RTLine()
                reminderRow(evening: true)
            }
            .background { VKGlass() }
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
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "circle", hue: hue.color, size: 13, art: "ikon-bell").frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(evening ? HabitReminders.eveningTitle : HabitReminders.morningTitle).font(.headline).foregroundStyle(VK.ink)
                    Text(on ? "\(at.text) · \(source)" : "kikapcsolva").font(.footnote).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                RTSwitch(label: evening ? "Esti emlékeztető" : "Reggeli emlékeztető", on: on) {
                    if evening { store.reminders.eveningOn.toggle() } else { store.reminders.morningOn.toggle() }
                    if !on { Task { await SzokasReminders.refresh(store, askPermission: true) } }
                }
            }
            if on {
                HStack(spacing: 10) {
                    DatePicker("Időpont", selection: Binding(
                        get: { Calendar.current.date(bySettingHour: at.hour, minute: at.minute, second: 0, of: Date()) ?? Date() },
                        set: { d in
                            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                            let clock = SzClock(c.hour ?? 0, c.minute ?? 0)
                            if evening { store.reminders.eveningAt = clock } else { store.reminders.morningAt = clock }
                        }), displayedComponents: .hourAndMinute)
                        .labelsHidden().tint(hue.color)
                    if own != nil {
                        Button("Rutin szerint") {
                            if evening { store.reminders.eveningAt = nil } else { store.reminders.morningAt = nil }
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(hue.text)
                    }
                    Spacer()
                }
                .padding(.leading, 44)
            }
        }
        .padding(14)
    }

    private func build(_ t: String, _ l: String, _ art: String, _ hue: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                VKGlossIcon(symbol: "circle", hue: hue, size: 16, art: art).frame(width: 40, height: 40).accessibilityHidden(true)
                Text(t).font(.headline).foregroundStyle(VK.ink)
                Text(l).font(.footnote).foregroundStyle(VK.ink2)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }.vkTint(hue, strength: 0.12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func tap(_ h: SzHabitView) {
        Task { if h.status == .done { await store.untick(h.key) } else { await store.tick(h.key) } }
    }
}
