import SwiftUI
import BoopCore
import BoopDesign

// Ma (mezo-r36n9.532): the day's doors, Egészség and the habits card, as roomy full-width cards. One skeleton: the
// clay icon (with one ring beside it where there is one), the name, then ONE line. Same data and rules as before;
// what does not fit is behind the door and spoken on the card.

/// The chain the habits card leads with: the one of the time of day (`HabitChains.active`), among the chains that
/// have habits. Everyone has a seeded evening chain; one that was never built must not hide the morning habits.
func maLeadChain(_ chains: [SzChainView], now: Date, eveningFrom: DateComponents, calendar: Calendar = .current) -> SzChainView? {
    HabitChains.active(chains.filter { !$0.habits.isEmpty }, now: now, eveningFrom: eveningFrom, calendar: calendar)
}

/// The shared skeleton. The whole row is the button; a corner action (ticking a habit) sits over it as its own button.
private struct PMaDoorTile<Value: View>: View {
    let icon: String
    let fallback: String
    let hue: PCHue
    let name: String
    let spoken: String
    let hint: String
    /// A state mark at the end (nothing to tap).
    var done = false
    /// One small graphic right beside the icon (the health ring).
    var graphic: AnyView? = nil
    /// Room kept free on the right for a corner action laid over the row.
    var trailingRoom: CGFloat = 0
    let onOpen: () -> Void
    @ViewBuilder var value: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let pictures = HStack(spacing: 12) {
            PCObject(icon, fallback: fallback, hue: hue, size: 56, plinth: false)
            if let graphic { graphic }
        }
        let words = VStack(alignment: .leading, spacing: 4) {
            Text(name).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            value
        }
        let mark = Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(PC.better)
        Button(action: onOpen) {
            // a roomy card: the words get air around them (owner, 2026-12-27)
            PCTile {
                Group {
                    if big {
                        // the largest text sizes: pictures on top, the words under them at full width
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 0) { pictures; Spacer(minLength: 0); if done { mark } }
                            words
                        }
                    } else {
                        HStack(alignment: .center, spacing: 14) {
                            pictures
                            words
                            Spacer(minLength: 0)
                            if done { mark }
                        }
                        .padding(.trailing, trailingRoom)
                        .frame(minHeight: 72)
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
    Text(text).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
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
        PMaDoorTile(icon: icon, fallback: fallback, hue: hue, name: name, spoken: name, hint: hint, onOpen: onOpen) {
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
        PMaDoorTile(icon: "pc-ico-heart", fallback: "heart.fill", hue: .recovery, name: "Egészség",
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
    @Environment(\.dynamicTypeSize) private var typeSize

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
        PCTile {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpenRoom) { head(c).contentShape(Rectangle()) }
                    .buttonStyle(PCPress())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken(c))
                    .accessibilityHint("Megnyitja a Szokások szobát")
                    .accessibilityAddTraits(.isButton)
                if let n = HabitChains.next(in: c, after: store.lastTicked) {
                    nextRow(n)
                } else {
                    stateRow(c)
                }
                if let line = store.errorLine { pmaValue(line) }
            }
        }
        .sensoryFeedback(.success, trigger: c.isComplete)
    }

    /// The clay icon, the ring of done habits, then the chain's name over its streak and week.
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
        let big = typeSize.isAccessibilitySize
        let pictures = HStack(spacing: 12) {
            PCObject("pc-ico-clipboard", fallback: "checklist", hue: .action, size: 56, plinth: false)
            PCDial(value: Double(c.done), max: Double(max(c.total, 1)), hue: h, size: 64, valueText: "\(c.done)/\(c.total)",
                   parts: c.total, accessibilityName: c.title)
        }
        let streak = HStack(spacing: 5) {
            PCSymbol(restart ? "arrow.counterclockwise" : "flame.fill").font(.subheadline.weight(.semibold))
                .foregroundStyle(restart ? PC.ink3 : h.strong)
            if !restart {
                // the number says what it counts: days in a row
                Text("\(Text("\(days)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)) \(Text("nap").font(PCFont.body).foregroundStyle(PC.ink2))")
                    .fixedSize()
            }
        }
        let words = VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(c.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            }
            // the flame and the week: next to each other when they fit, else under each other
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { streak; PMaBeads(beads: beads, hue: h) }
                VStack(alignment: .leading, spacing: 8) { streak; PMaBeads(beads: beads, hue: h) }
            }
        }
        return Group {
            if big {
                VStack(alignment: .leading, spacing: 10) { pictures; words }
            } else {
                HStack(alignment: .center, spacing: 14) { pictures; words; Spacer(minLength: 0) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The next habit and its one tap: a tick for a habit he ticks, a plus for one that is recorded.
    private func nextRow(_ n: SzHabitView) -> some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        let sub = (n.anchorCopy?.isEmpty == false ? n.anchorCopy : nil) ?? n.sourceLine
        return PCWell(padding: 12) {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Most jön").font(PCFont.body).foregroundStyle(PC.ink2)
                    Text(n.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Most jön: \(n.title)" + (sub.map { ", \($0)" } ?? ""))
                // quiet: the page's one filled button is the lead card's „Következik"
                if !n.derived {
                    PCRoundButton("checkmark", label: "Megvan, \(n.title), \(n.accessibilityState), koppints a pipáláshoz", size: 48) {
                        Task { await store.tick(n.key) }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                } else if let target = SzLogTarget.of(metric: n.metric) {
                    PCRoundButton("plus", label: "Rögzítem, \(n.title), \(n.accessibilityState), koppints a rögzítéshez", size: 48) {
                        onOpenLog(target)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
        }
    }

    /// Nothing to tap now: the chain is whole, or what is left decides itself later.
    private func stateRow(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return PCWell(padding: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat(c.isComplete ? "checkmark" : "hourglass", hue: hue(c.hue), size: 36)
                Text(c.isComplete ? c.hue.perfect : "Mostanra kész").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.isComplete ? "\(c.hue.perfect). Ünneplésül: \(cheer)"
                                         : "Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból.")
    }

    private var empty: some View {
        PMaDoorTile(icon: "pc-ico-clipboard", fallback: "checklist", hue: .action, name: "Szokások",
                    spoken: "Szokások. Építsd fel a reggeli láncod. 3 pici lépés, egymásra fűzve. Kb. 3 perc.",
                    hint: "Elindítja a lánc felépítését", trailingRoom: 52, onOpen: onOpenWizard) {
            pmaValue("Építsd fel a reggeli láncod")
            if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            if let error = store.errorLine { pmaValue(error) }
        }
        .accessibilitySortPriority(1)
        .overlay(alignment: typeSize.isAccessibilitySize ? .topTrailing : .trailing) {
            // quiet: the page's one filled button is the lead card's „Következik"
            PCRoundButton("plus", label: "Építsd fel a reggeli láncod", size: 48, action: onOpenWizard)
                .padding(12).accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }

    private func spoken(_ c: SzChainView) -> String {
        let days = c.streak?.streakDays ?? 0
        var parts = ["\(c.title): \(c.done) kész, összesen \(c.total)", days == 0 ? "még nincs sorozat" : "\(days) napos sorozat"]
        if c.streak?.forgivenThisWeek == true { parts.append("egy kihagyást ezen a héten elengedtünk") }
        if store.phase == .offline { parts.append("nincs net") }
        return parts.joined(separator: ". ")
    }
}

/// The Rutin's chains could not all be created: one quiet line, the remaining number and a retry.
struct PMaLancaidLine: View {
    let store: HabitStore
    @State private var finishing = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let plan = store.lancaidPending, !store.lancaidRunning {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                      : AnyLayout(HStackLayout(spacing: 12))
            PCWell(padding: 12) {
                layout {
                    PCGlyphSeat("link", hue: .action, size: 34)
                    Text("Fejezd be a láncaid").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    PCRoundButton(finishing ? "ellipsis" : "checkmark", label: "Befejezem", filled: true, size: 44) {
                        guard !finishing else { return }
                        finishing = true
                        Task { _ = await store.applyLancaid(plan); finishing = false }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                           : "Minden szokás bent van, egy koppintás, és kész.")
        }
    }
}
