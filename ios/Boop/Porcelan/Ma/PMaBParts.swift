import SwiftUI
import BoopCore
import BoopDesign

// Ma (mezo-r36n9.532): the day's doors, Egészség and the habits card, as roomy full-width cards. One skeleton: the
// shared head (`PCCardHead`: small clay icon, name, coloured state), then one ring with one line. Same data and rules as before;
// what does not fit is behind the door and spoken on the card.

/// The chain the habits card leads with: the one of the time of day (`HabitChains.active`), among the chains that
/// have habits. Everyone has a seeded evening chain; one that was never built must not hide the morning habits.
func maLeadChain(_ chains: [SzChainView], now: Date, eveningFrom: DateComponents, calendar: Calendar = .current) -> SzChainView? {
    HabitChains.active(chains.filter { !$0.habits.isEmpty }, now: now, eveningFrom: eveningFrom, calendar: calendar)
}

/// The shared skeleton. The whole card is the button.
private struct PMaDoorTile<Value: View>: View {
    let icon: String
    let fallback: String
    let hue: PCHue
    let name: String
    /// The short state under the name, in the card's colour.
    var status: String? = nil
    /// The quiet line on what the card is for; the caller puts it in `spoken` too.
    var about: String? = nil
    let spoken: String
    let hint: String
    /// One small graphic in front of the words (the health ring).
    var graphic: AnyView? = nil
    /// Nothing stands under the head: no empty room is kept for it.
    var bare = false
    let onOpen: () -> Void
    @ViewBuilder var value: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let body = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        Button(action: onOpen) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 16) {
                    PCCardHead(icon: icon, fallback: fallback, hue: hue == .action ? .recovery : hue, name: name, status: status, about: about)
                    if !bare {
                        body {
                            if let graphic { graphic }
                            VStack(alignment: .leading, spacing: 4) { value }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

private func pmaValue(_ text: String) -> some View {
    Text(text).font(PCCalm.says).foregroundStyle(PC.ink).multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
}

/// A door on a day that could not be read: its picture and its name, nothing claimed.
struct PMaBareTile: View {
    let icon: String
    let fallback: String
    let hue: PCHue
    let name: String
    let hint: String
    let onOpen: () -> Void

    var body: some View {
        PMaDoorTile(icon: icon, fallback: fallback, hue: hue, name: name, spoken: name, hint: hint, bare: true, onOpen: onOpen) {
            EmptyView()
        }
    }
}

// MARK: - Egészség

/// How many of the measured values sit in their usual range: the ring beside the heart and one line in words; or why
/// there is no summary yet. Today only.
struct PMaEgeszsegTile: View {
    let vitals: VitalsStore?
    let suly: SulyStore?
    let brief: Brief?
    let onOpen: () -> Void

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        // the ring stands right beside the heart; the line says in words what the ring counts
        let ring = summary.map { s in
            AnyView(PCDial(value: Double(s.normal), max: Double(max(s.checked, 1)), hue: s.normal >= s.checked ? .recovery : .load,
                           size: 64, valueText: "\(s.normal)/\(s.checked)", parts: s.checked, accessibilityName: "Egészség"))
        }
        // the ring holds the count; the line names what is off, or says that nothing is
        let line = summary.map { s in
            s.off.isEmpty ? "Minden mért értéked a szokásos sávodban" : bodySummaryText(s).headline
        }
        PMaDoorTile(icon: "pc-ico-heart", fallback: "heart.fill", hue: summary?.off.isEmpty == false ? .load : .recovery,
                    name: "Egészség", status: summary.map { $0.off.isEmpty ? "Rendben" : "\($0.off.count) érték eltér" },
                    spoken: summary.flatMap { s in line.map { "Egészség. \(s.checked) mért értékből \(s.normal) a szokásos sávodban. \($0)" } }
                        ?? "Egészség. \(headline). \(sub)", hint: "Megnyitja a Test oldalt, ahol a mért értékeid vannak",
                    graphic: ring, onOpen: onOpen) {
            if let line {
                pmaValue(line)
            } else if case .loading = gap {
                VStack(alignment: .leading, spacing: 8) { PCBone(height: 14); PCBone(width: 90, height: 10) }
            } else {
                pmaValue(headline)
                if case .learning(let have) = gap {
                    // what there is of the week it needs, in the place of the future ring (mezo-r36n9.526)
                    PCWaitLine(WaitProgress.collecting(have: have, need: vitalsDaysNeeded, .day), hue: .recovery, stacked: true)
                }
            }
        }
    }

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet, or still learning.
    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(min(have, vitalsDaysNeeded)) megvan a \(vitalsDaysNeeded) nap közül. Hét nap után látom, mi nálad a szokásos."
        }
    }
}

// MARK: - Szokások

/// A row of small beads: lit ones in the hue, a forgiven day as a ring, a missed one red, the rest a quiet groove.
private struct PMaBeads: View {
    enum Bead { case done, ring, missed, quiet }
    let beads: [Bead]
    var hue: PCHue
    var size: CGFloat = 9
    var body: some View {
        HStack(spacing: size * 0.55) {
            ForEach(Array(beads.enumerated()), id: \.offset) { _, b in
                switch b {
                case .done: Circle().fill(hue.strong).frame(width: size, height: size)
                case .ring: Circle().strokeBorder(hue.strong, lineWidth: 1.5).frame(width: size, height: size)
                case .missed: Circle().fill(PC.worse.opacity(0.55)).frame(width: size, height: size)
                case .quiet: Circle().fill(PC.ink3.opacity(0.22)).frame(width: size, height: size)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The streak card of the chain this time of day belongs to (owner, 2026-12-27): the morning habits until the evening
/// switch (18:00, or the evening reminder when that is earlier), then the evening ones. The ring counts done habits, the
/// flame the days in a row, the beads the week; under them the next habit with its one tap. The other chain, the best
/// streak and every habit are in the room.
struct PMaSzokasokTile: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }
    /// „Számlálók és ünneplés” on the account sheet (`mezo-r36n9.635.2`): off hides the run and the week.
    @AppStorage(AtlasKapcsolok.countersKey) private var counters = true

    /// stills: `-pMaNapszak este` shows the card as it is in the evening
    private var moment: Date {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pMaNapszak") == "este" {
            return Calendar.current.date(bySettingHour: 19, minute: 30, second: 0, of: now()) ?? now()
        }
        #endif
        return now()
    }

    private func hue(_ h: SzHue) -> PCHue { h == .evening ? .sleep : .load }

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        if chains.allSatisfy({ $0.habits.isEmpty }) {
            empty
        } else if let lead = maLeadChain(chains, now: moment, eveningFrom: store.eveningLead) {
            filled(lead)
        }
    }

    private func filled(_ c: SzChainView) -> some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: PCCalm.padding) {
                Button(action: onOpenRoom) { head(c).contentShape(Rectangle()) }
                    .buttonStyle(PCPress())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(c))
                    .accessibilityHint("Megnyitja a Szokások szobát")
                    .accessibilityAddTraits(.isButton)
                if let n = HabitChains.next(in: c, after: store.lastTicked) {
                    nextRow(n)
                }
                if let line = store.errorLine { pmaValue(line) }
            }
        }
        .pcHaptic(.success, trigger: c.isComplete) { _, now in now }
    }

    /// The shared head, under it the ring of done habits with the streak and the week.
    private func head(_ c: SzChainView) -> some View {
        let h = hue(c.hue)
        let days = c.streak?.streakDays ?? 0
        let restart = days == 0 && (c.streak?.bestStreakDays ?? 0) > 0
        let week = c.streak?.week.map(\.state) ?? []
        let beads: [PMaBeads.Bead] = (week.count == 7 ? week : Array(repeating: SzWeekState.ahead, count: 7)).map {
            switch $0 {
            case .done: .done
            case .forgiven: .ring
            case .missed: .missed
            case .skipped, .ahead: .quiet
            }
        }
        let ring = PCDial(value: Double(c.done), max: Double(max(c.total, 1)), hue: h, size: 64, valueText: "\(c.done)/\(c.total)",
                          parts: c.total, accessibilityName: c.title)
        let streak = HStack(spacing: 5) {
            PCSymbol(restart ? "arrow.counterclockwise" : "flame.fill").font(.subheadline.weight(.semibold))
                .foregroundStyle(restart ? PC.ink3 : h.strong)
            if !restart {
                // the number says what it counts: days in a row
                Text("\(Text("\(days)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)) \(Text("nap").font(PCFont.body).foregroundStyle(PC.ink2))")
                    .fixedSize()
            }
        }
        return VStack(alignment: .leading, spacing: 16) {
            PCCardHead(icon: "pc-ico-clipboard", fallback: "checklist", hue: h, name: c.title, status: state(c))
            HStack(alignment: .center, spacing: 14) {
                ring
                // the flame and the week: next to each other when they fit, else under each other
                // counters off (`mezo-r36n9.635.2`): the run and the week step out, today's own ring stays
                if counters {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { streak; PMaBeads(beads: beads, hue: h) }
                        VStack(alignment: .leading, spacing: 8) { streak; PMaBeads(beads: beads, hue: h) }
                    }
                }
                Spacer(minLength: 0)
                if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Nothing to tap now: what is left decides itself later.
    private func waits(_ c: SzChainView) -> Bool { !c.isComplete && HabitChains.next(in: c, after: store.lastTicked) == nil }

    private func state(_ c: SzChainView) -> String {
        if c.isComplete { return c.hue.perfect }
        if waits(c) { return c.done == 0 ? "Később dől el" : "Mostanra kész" }
        return c.done == 0 ? "Még előtted" : "Folyamatban"
    }

    /// The next habit and its one tap, across the foot: a tick for a habit he ticks, a plus for one that is recorded.
    @ViewBuilder private func nextRow(_ n: SzHabitView) -> some View {
        let sub = (n.anchorCopy?.isEmpty == false ? n.anchorCopy : nil) ?? n.sourceLine
        let spoken = "Most jön: \(n.title)" + (sub.map { ", \($0)" } ?? "") + ", \(n.accessibilityState)"
        if !n.derived {
            PCQuietButton(title: "Most jön: \(n.title)", symbol: "circle") { Task { await store.tick(n.key) } }
                .accessibilityElement(children: .ignore).accessibilityLabel(spoken)
                .accessibilityHint("Megvan, koppints a pipáláshoz").accessibilityAddTraits(.isButton)
        } else if let target = SzLogTarget.of(metric: n.metric) {
            PCQuietButton(title: "Most jön: \(n.title)", symbol: "plus") { onOpenLog(target) }
                .accessibilityElement(children: .ignore).accessibilityLabel(spoken)
                .accessibilityHint("Koppints a rögzítéshez").accessibilityAddTraits(.isButton)
        } else {
            pmaValue("Most jön: \(n.title)").accessibilityLabel(spoken)
        }
    }

    private var empty: some View {
        PMaDoorTile(icon: "pc-ico-clipboard", fallback: "checklist", hue: .action, name: "Szokások", status: "Építsd fel a reggeli láncod",
                    about: PAbout.habitsEmpty, spoken: "Szokások. Építsd fel a reggeli láncod. \(PAbout.habitsEmpty)",
                    hint: "Elindítja a lánc felépítését", bare: store.phase != .offline && store.errorLine == nil, onOpen: onOpenWizard) {
            if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            if let error = store.errorLine { pmaValue(error) }
        }
    }

    private func spoken(_ c: SzChainView) -> String {
        let days = c.streak?.streakDays ?? 0
        var parts = ["\(c.title). \(state(c))", "\(c.done) kész, összesen \(c.total)"]
        if counters { parts.append(days == 0 ? "még nincs sorozat" : "\(days) napos sorozat") }
        if waits(c) { parts.append("Most nincs teendőd. A többi este dől el, vagy holnap reggel az alvásodból") }
        if counters, c.streak?.forgivenThisWeek == true { parts.append("egy kihagyást ezen a héten elengedtünk") }
        if store.phase == .offline { parts.append("nincs net") }
        return parts.joined(separator: ". ")
    }
}

/// The Rutin's chains could not all be created: the remaining number and a retry, on a card like the others.
struct PMaLancaidLine: View {
    let store: HabitStore
    @State private var finishing = false

    var body: some View {
        if let plan = store.lancaidPending, !store.lancaidRunning || finishing {
            let left = store.lancaidRemaining
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: PCCalm.padding) {
                    PCCardHead(icon: "pc-ico-clipboard", fallback: "checklist", hue: .recovery, name: "Fejezd be a láncaid",
                            status: left > 0 ? "\(left) szokás még hiányzik" : "Minden szokás bent van", end: .none)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(left > 0 ? "Fejezd be a láncaid. A Rutinodból \(left) szokás még nem került be."
                                                     : "Fejezd be a láncaid. Minden szokás bent van, egy koppintás, és kész.")
                    PCQuietButton(title: finishing ? "Befejezem…" : "Befejezem") {
                        guard !finishing else { return }
                        finishing = true
                        Task { _ = await store.applyLancaid(plan); finishing = false }
                    }
                    .disabled(finishing)
                }
            }
        }
    }
}
