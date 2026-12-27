import SwiftUI
import BoopCore
import BoopDesign

// Ma variant B (mezo-r36n9.532): the day's doors as slim rows. One skeleton: the clay icon (with one small graphic
// beside it where there is one), the name, then ONE line. Same data and rules as before; what does not fit one line is
// behind the door and spoken on the row.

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
        let pictures = HStack(spacing: 10) {
            PCObject(icon, fallback: fallback, hue: hue, size: 44, plinth: false)
            if let graphic { graphic }
        }
        let words = VStack(alignment: .leading, spacing: 4) {
            Text(name).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            value
        }
        let mark = Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(PC.better)
        Button(action: onOpen) {
            PCTile(padding: 14) {
                Group {
                    if big {
                        // the largest text sizes: pictures on top, the words under them at full width
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 0) { pictures; Spacer(minLength: 0); if done { mark } }
                            words
                        }
                    } else {
                        HStack(alignment: .center, spacing: 12) {
                            pictures
                            words
                            Spacer(minLength: 0)
                            if done { mark }
                        }
                        .padding(.trailing, trailingRoom)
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
                           size: 44, valueText: "", accessibilityName: "Egészség"))
        }
        let line = summary.map { s in
            s.normal >= s.checked ? "Mind \([1, 5].contains(s.checked) ? "az" : "a") \(s.checked) mért értéked a szokásos sávodban"
                                  : "\(s.checked) mért értékből \(s.normal) a szokásos sávodban"
        }
        PMaDoorTile(icon: "pc-ico-heart", fallback: "heart.fill", hue: .recovery, name: "Egészség",
                    spoken: line.map { "Egészség. \($0)" } ?? "Egészség. \(headline). \(sub)", hint: "Megnyitja a Test oldalt, ahol a mért értékeid vannak",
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

/// The next habit to tick, with its round check at the end of the row. Counts, streaks and the week are in the room.
struct PMaSzokasokTile: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }
    @Environment(\.dynamicTypeSize) private var typeSize

    /// stills: `-pMaNapszak este` shows the row as it is in the evening
    private var moment: Date {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "pMaNapszak") == "este" {
            return Calendar.current.date(bySettingHour: 19, minute: 30, second: 0, of: now()) ?? now()
        }
        #endif
        return now()
    }

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        let empty = chains.allSatisfy { $0.habits.isEmpty }
        // the morning habits until the evening switch (18:00 or the evening reminder, whichever is earlier), then the
        // evening ones: the row's name and its count follow the time of day (owner, 2026-12-27)
        let lead = empty ? nil : HabitChains.active(chains, now: moment, eveningFrom: store.eveningLead)
        let next = lead.flatMap { HabitChains.next(in: $0, after: store.lastTicked) }
        let left = lead.map { $0.total - $0.done } ?? 0
        let line: String = if empty {
            "Építsd fel a reggeli láncod"
        } else if let lead, lead.isComplete {
            lead.hue.perfect
        } else if next != nil {
            "Még \(left) van hátra"
        } else {
            "Mostanra kész, \(left) később dől el"
        }
        let name = lead.map { $0.hue == .evening ? "Esti szokások" : "Reggeli szokások" } ?? "Szokások"
        PMaDoorTile(icon: "pc-ico-clipboard", fallback: "checklist", hue: .action, name: name,
                    spoken: spoken(chains, empty: empty, lead: lead, next: next),
                    hint: empty ? "Elindítja a lánc felépítését" : "Megnyitja a Szokások szobát",
                    done: !empty && next == nil && lead?.isComplete == true,
                    trailingRoom: empty || next != nil ? 52 : 0,
                    onOpen: empty ? onOpenWizard : onOpenRoom) {
            pmaValue(line)
            if let next { pmaValue("Most jön: \(next.title)") }
            if store.phase == .offline { PCSymbol("wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3) }
            if let error = store.errorLine { pmaValue(error) }
        }
        .accessibilitySortPriority(1)
        .overlay(alignment: typeSize.isAccessibilitySize ? .topTrailing : .trailing) {
            corner(empty: empty, next: next).padding(12).accessibilitySortPriority(0)
        }
        .accessibilityElement(children: .contain)
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    @ViewBuilder private func corner(empty: Bool, next: SzHabitView?) -> some View {
        if empty {
            // quiet: the page's one filled button is the lead card's „Következik"
            PCRoundButton("plus", label: "Építsd fel a reggeli láncod", size: 48, action: onOpenWizard)
        } else if let n = next {
            if !n.derived {
                Button { Task { await store.tick(n.key) } } label: {
                    Circle().strokeBorder(PC.ink3, lineWidth: 2.5).frame(width: 34, height: 34)
                        .frame(width: 48, height: 48).contentShape(Circle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(n.title), \(n.accessibilityState)")
                .accessibilityHint("Koppints a pipáláshoz")
            } else if let target = SzLogTarget.of(metric: n.metric) {
                PCRoundButton("plus", label: "Rögzítem, \(n.title), \(n.accessibilityState), koppints a rögzítéshez", size: 48) {
                    onOpenLog(target)
                }
            }
        }
    }

    private func spoken(_ chains: [SzChainView], empty: Bool, lead: SzChainView?, next: SzHabitView?) -> String {
        if empty { return "Szokások. Építsd fel a reggeli láncod. 3 pici lépés, egymásra fűzve. Kb. 3 perc." }
        var parts = [lead.map { $0.hue == .evening ? "Esti szokások" : "Reggeli szokások" } ?? "Szokások"]
        if let lead, next != nil { parts.append("Még \(lead.total - lead.done) van hátra") }
        if let next {
            let sub = (next.anchorCopy?.isEmpty == false ? next.anchorCopy : nil) ?? next.sourceLine
            parts.append("Most jön: \(next.title)" + (sub.map { ", \($0)" } ?? ""))
        } else if let lead, lead.isComplete {
            let cheer = lead.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
            parts.append("\(lead.hue.perfect). Ünneplésül: \(cheer)")
        } else {
            parts.append("Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból")
        }
        for c in chains {
            let days = c.streak?.streakDays ?? 0
            var chain = "\(c.title): \(c.done) kész, összesen \(c.total), " + (days == 0 ? "még nincs sorozat" : "\(days) napos sorozat")
            if c.streak?.forgivenThisWeek == true { chain += ", egy kihagyást ezen a héten elengedtünk" }
            parts.append(chain)
        }
        if store.phase == .offline { parts.append("nincs net") }
        if let error = store.errorLine { parts.append(error) }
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
