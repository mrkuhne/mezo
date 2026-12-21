import SwiftUI
import BoopCore
import BoopDesign

// The four cards that still wore the old glass look inside Ma, now in the Porcelán grammar (mezo-r36n9.438):
// Rutin (small card + the running scene), Szakértők and Szokások. The same inputs, the same stores, the same callbacks
// as the shipping `RutinMaCard` / `MaRutinScene` / `SzakertokRow` / `SzokasokMaCard` — raised tile = it opens something,
// pressed well = read-only, dials / bars / dots instead of sentences; every removed sentence is in the spoken label.

private func pmaKg(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }

/// A row of small beads: lit ones in the hue, hollow ones as a ring, the rest a quiet groove.
private struct PMaBeads: View {
    enum Bead { case done, ring, missed, open, quiet }
    let beads: [Bead]
    var hue: PCHue
    var size: CGFloat = 10
    var body: some View {
        HStack(spacing: size * 0.55) {
            ForEach(Array(beads.enumerated()), id: \.offset) { _, b in
                switch b {
                case .done: Circle().fill(hue.strong).frame(width: size, height: size)
                case .ring: Circle().strokeBorder(hue.strong, lineWidth: 1.5).frame(width: size, height: size)
                case .missed: Circle().fill(PC.worse.opacity(0.55)).frame(width: size, height: size)
                case .open: Circle().strokeBorder(PC.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5])).frame(width: size, height: size)
                case .quiet: Circle().fill(PC.ink3.opacity(0.22)).frame(width: size, height: size)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The chevron-in-a-disc that marks a whole raised card as a door (the card itself is the button).
private struct PMaDoorDisc: View {
    var symbol = "arrow.right"
    var body: some View {
        PCSymbol(symbol).font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
            .frame(width: 40, height: 40).background(Circle().fill(PC.actionSoft)).accessibilityHidden(true)
    }
}

// MARK: - Rutin card (RutinMaCard)

struct PMaRutinCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void

    private var progress: (done: Double, max: Double, text: String)? {
        switch state {
        case .halfDone(let step): (Double(step), Double(RutinStep.count), "\(step)")
        case .active(let w, let n): (Double(w), Double(max(n, 1)), "\(w)")
        default: nil
        }
    }
    private var opensPage: Bool {
        switch state {
        case .planned, .active: true
        default: false
        }
    }
    private var seat: String {
        switch state {
        case .none: "sparkles"
        case .planned: "calendar"
        case .ended: "checkmark"
        default: "leaf"
        }
    }
    /// The small pill: the week, the half-done mark or the start day.
    private var pill: String? {
        switch state {
        case .none: nil
        case .halfDone: "félbehagyva"
        case .planned(let start): RutinHub.day(start)
        case .active(let w, let n): "\(w). hét / \(n)"
        case .ended: "véget ért"
        }
    }
    private var title: String {
        switch state {
        case .none: "Építsük fel a Rutinod"
        case .halfDone(let step): "Folytasd (\(step) / \(RutinStep.count))"
        case .planned: "Hamarosan indul a Rutinod"
        case .active: overview?.head.title ?? "A Rutinod"
        case .ended: "Jöhet a következő Rutin"
        }
    }
    /// The shipping sentence — now spoken only, except the two kcal figures that are drawn.
    private var spoken: String {
        switch state {
        case .none: "Kb. 10 perc, és mindent beállítok: kalóriát, edzést, menüt, alvást."
        case .halfDone: "Ott folytatod, ahol abbahagytad."
        case .planned: [overview?.season.title, overview?.pillars.block.title].compactMap { $0 }.joined(separator: " · ")
        case .active:
            [overview?.pillars.food.trainDayKcal.map { "edzésnapon \($0) kcal" }, overview?.pillars.food.restDayKcal.map { "pihenőnapon \($0) kcal" }]
                .compactMap { $0 }.joined(separator: " · ")
        case .ended: "Az előzőből kitöltöm az újat, csak át kell nézned."
        }
    }

    var body: some View {
        Button(action: tap) {
            PCTile(tint: .recovery) {
                HStack(spacing: 14) {
                    if let p = progress {
                        PCDial(value: p.done, max: p.max, hue: .recovery, size: 64, valueText: p.text, accessibilityName: "Rutin")
                    } else {
                        PCGlyphSeat(seat, hue: .recovery, size: 52)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        if let pill { PCStatusPill(pill, hue: .recovery) }
                        Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        if case .active = state, let f = overview?.pillars.food, f.trainDayKcal != nil || f.restDayKcal != nil {
                            HStack(spacing: 12) {
                                if let k = f.trainDayKcal { kcal("figure.strengthtraining.traditional", k) }
                                if let k = f.restDayKcal { kcal("bed.double.fill", k) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    PMaDoorDisc()
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["Rutin", pill, title, spoken].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". "))
        .accessibilityHint(opensPage ? "Megnyitja a Rutint" : "Elindítja a Rutin felépítését")
        .accessibilityAddTraits(.isButton)
    }

    private func kcal(_ symbol: String, _ k: Int) -> some View {
        HStack(spacing: 4) {
            PCSymbol(symbol).font(.caption.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text("\(maThousands(k))").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
        }
    }
}

// MARK: - The running Rutin (MaRutinScene)

struct PMaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void

    var body: some View {
        let h = overview.head, p = overview.pillars, wt = overview.weight
        let spokenSleep = p.sleep.needMin.map { "\($0 / 60) óra \($0 % 60) perc" }
        let label = [
            "Rutin, \(h.week). hét a \(h.weeks)-ből", h.title,
            wt.trendKg.map { "súlytrend \(pmaKg($0)) kilogramm" }, wt.targetKg.map { "cél \(pmaKg($0)) kilogramm" },
            p.food.trainDayKcal.map { "\($0) kilokalória edzésnapon" },
            spokenSleep.map { "alvás \($0)" + (p.sleep.bedtime.map { ", lefekvés \($0)" } ?? "") },
            "\(p.block.gymDays.count) edzés a héten",
        ].compactMap { $0 }.joined(separator: ". ")
        Button(action: tap) {
            PCTile(tint: .recovery) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(h.title).font(PCFont.display(24, .semibold, relativeTo: .title))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    weeks(h.week, h.weeks)
                    weight
                    HStack(alignment: .top, spacing: 8) {
                        figure("flame.fill", p.food.trainDayKcal.map { maThousands($0) } ?? "–", sub: nil)
                        figure("moon.fill", p.sleep.needMin.map { "\($0 / 60):" + String(format: "%02d", $0 % 60) } ?? "–", sub: nil)
                        figure("figure.strengthtraining.traditional", "\(p.block.gymDays.count)×", sub: nil)
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityHint("Megnyitja a Rutint")
        .accessibilityAddTraits(.isButton)
    }

    /// The weeks as a road: done filled, this week taller, the rest a groove.
    private func weeks(_ w: Int, _ n: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(1...max(n, 1), id: \.self) { i in
                Capsule().fill(i < w ? PC.recovery : (i == w ? PC.action : PC.ink3.opacity(0.22)))
                    .frame(height: i == w ? 12 : 8)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var weight: some View {
        let wt = overview.weight
        let pts: [Double?] = (wt.series + wt.projection).map { Optional($0.kg) }
        if pts.count > 1 {
            PCWell(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(wt.trendKg.map(pmaKg) ?? "–").font(PCFont.number(32, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        Text("kg").font(PCFont.body).foregroundStyle(PC.ink3)
                        Spacer(minLength: 0)
                        if let t = wt.targetKg {
                            HStack(spacing: 4) {
                                PCSymbol("flag.fill").font(.caption.weight(.semibold)).accessibilityHidden(true)
                                Text(pmaKg(t)).font(PCFont.number(17, .semibold, relativeTo: .subheadline))
                            }
                            .foregroundStyle(PC.actionText)
                        }
                    }
                    PCSpark(values: pts, hue: .recovery, target: wt.targetKg).frame(height: 56)
                }
            }
        }
    }

    private func figure(_ symbol: String, _ value: String, sub: String?) -> some View {
        VStack(spacing: 4) {
            PCSymbol(symbol).font(.subheadline.weight(.semibold)).foregroundStyle(PCHue.recovery.text).accessibilityHidden(true)
            Text(value).font(PCFont.number(20, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            if let sub { Text(sub).font(.caption).foregroundStyle(PC.ink2) }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Szakértők (SzakertokRow + SzakertokMaCard)

/// The row (owner round 2026-12-21: „csak egy sima kártya … egy új saját képpel / ikonnal and that's it"): one
/// raised door to the Szakértők page, its clay icon, the name and one line of what waits today. The day's cards are
/// answered in the page's hero; the same loading and navigation as `SzakertokRow`.
struct PMaSzakertokRow: View {
    private static let zoom = "szakertok-card"
    let store: SzakertokStore
    @State private var pageOpen = false

    var body: some View {
        Group {
            if let today = store.today {
                PMaSzakertokCard(line: PSzkPageModel.maLine(today.cards), errorLine: store.errorLine,
                                 onOpenPage: { pageOpen = true })
                    .vkZoomSource(Self.zoom)
            } else if let line = store.errorLine {
                Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).padding(.horizontal, 4)
            }
        }
        .navigationDestination(isPresented: $pageOpen) {
            SzakertokDoor.page(store: store, zoom: Self.zoom, onClose: { pageOpen = false })
        }
        .task { await store.load() }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "szakertokPage") { pageOpen = true } }
        #endif
    }
}

/// The door card: the area's clay icon on a seat, „Szakértők", one line, the round arrow — the whole card is the button.
struct PMaSzakertokCard: View {
    /// The area's own icon (a stand-in until the new one, `kepek.md`).
    static let symbol = "brain.fill"
    let line: String
    let errorLine: String?
    let onOpenPage: () -> Void

    var body: some View {
        Button(action: onOpenPage) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        PCGlyphSeat(Self.symbol, hue: .recovery, size: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Szakértők").font(PCFont.tile).foregroundStyle(PC.ink)
                            Text(line).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        PMaDoorDisc()
                    }
                    if let errorLine { Text(errorLine).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["Szakértők", line, errorLine].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a szakértők oldalát")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Szokások (SzokasokMaCard)

struct PMaSzokasokCard: View {
    let store: HabitStore
    let onOpenRoom: () -> Void
    let onOpenWizard: () -> Void
    let onOpenLog: (SzLogTarget) -> Void
    var now: () -> Date = { Date() }

    @State private var finishing = false

    private func hue(_ h: SzHue) -> PCHue { h == .evening ? .sleep : .load }

    var body: some View {
        let chains = store.chains.filter(\.isActive)
        VStack(spacing: PC.gap) {
            if let pending = store.lancaidPending, !store.lancaidRunning { unfinished(pending) }
            if chains.allSatisfy({ $0.habits.isEmpty }) { empty } else { filled(chains) }
        }
    }

    /// The Rutin's chains could not all be created: one quiet line, the remaining number and a retry.
    private func unfinished(_ plan: LancaidPlan) -> some View {
        PCWell(padding: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("link", hue: .action, size: 34)
                Text("Fejezd be a láncaid").font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2)
                Spacer(minLength: 8)
                if store.lancaidRemaining > 0 {
                    Text("\(store.lancaidRemaining)").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink2)
                }
                PCRoundButton(finishing ? "ellipsis" : "checkmark", label: "Befejezem", filled: true, size: 44) {
                    guard !finishing else { return }
                    finishing = true
                    Task { _ = await store.applyLancaid(plan); finishing = false }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(store.lancaidRemaining > 0 ? "A Rutinodból \(store.lancaidRemaining) szokás még nem került be."
                                                       : "Minden szokás bent van, egy koppintás, és kész.")
    }

    // MARK: Filled

    private func filled(_ chains: [SzChainView]) -> some View {
        let lead = HabitChains.active(chains, now: now(), eveningFrom: store.eveningLead)
        return PCTile {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: onOpenRoom) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Text("Szokások").font(PCFont.tile).foregroundStyle(PC.ink)
                            if store.phase == .offline {
                                Image(systemName: "wifi.slash").font(.caption.weight(.semibold)).foregroundStyle(PC.ink3)
                                    .accessibilityLabel("nincs net")
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 12) { ForEach(chains.prefix(2)) { half($0) } }
                            VStack(alignment: .leading, spacing: 12) { ForEach(chains.prefix(2)) { half($0) } }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityHint("Megnyitja a Szokások szobát")

                if let lead {
                    if let n = HabitChains.next(in: lead, after: store.lastTicked) {
                        nextRow(n, hue: hue(lead.hue))
                    } else if lead.isComplete {
                        perfect(lead)
                    } else {
                        waiting(lead)
                    }
                }
                if let line = store.errorLine { Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2) }
            }
        }
        .sensoryFeedback(.success, trigger: lead?.isComplete == true)
    }

    /// One chain: the dial of done habits, its name, the forgiving streak as a flame, a number and the week's beads.
    private func half(_ c: SzChainView) -> some View {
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
        var spoken = "\(c.title), \(c.done) kész a \(c.total)-ból. "
        spoken += days == 0 ? "Még nincs sorozat" : "\(days) napos sorozat"
        if c.streak?.forgivenThisWeek == true { spoken += ", egy kihagyást ezen a héten elengedtünk" }
        return HStack(spacing: 10) {
            PCDial(value: Double(c.done), max: Double(max(c.total, 1)), hue: h, size: 60, valueText: "\(c.done)/\(c.total)",
                   accessibilityName: c.title)
            VStack(alignment: .leading, spacing: 5) {
                Text(c.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2).minimumScaleFactor(0.8)
                HStack(spacing: 4) {
                    PCSymbol(restart ? "arrow.counterclockwise" : "flame.fill").font(.caption.weight(.semibold))
                        .foregroundStyle(restart ? PC.ink3 : h.strong).accessibilityHidden(true)
                    if !restart { Text("\(days)").font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink) }
                }
                PMaBeads(beads: beads, hue: h, size: 7)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func nextRow(_ n: SzHabitView, hue h: PCHue) -> some View {
        let target = n.derived ? SzLogTarget.of(metric: n.metric) : nil
        let sub = (n.anchorCopy?.isEmpty == false ? n.anchorCopy : nil) ?? n.sourceLine
        return PCWell(padding: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("circle", hue: h, size: 38)
                Text(n.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Most jön: \(n.title)" + (sub.map { ", \($0)" } ?? ""))
                Spacer(minLength: 4)
                if !n.derived {
                    PCRoundButton("checkmark", label: "Megvan, \(n.title), \(n.accessibilityState), koppints a pipáláshoz", filled: true, size: 44) {
                        Task { await store.tick(n.key) }
                    }
                } else if let target {
                    PCRoundButton("plus", label: "Rögzítem, \(n.title), \(n.accessibilityState), koppints a rögzítéshez", filled: true, size: 44) {
                        onOpenLog(target)
                    }
                }
            }
        }
    }

    private func perfect(_ c: SzChainView) -> some View {
        let cheer = c.habits.compactMap(\.celebration).first { !$0.isEmpty } ?? "„Igen!”"
        return PCWell(padding: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("checkmark", hue: hue(c.hue), size: 38)
                Text(c.hue.perfect).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.hue.perfect). Ünneplésül: \(cheer)")
    }

    /// Only habits that decide themselves later are left (the evening): nothing to tap now.
    private func waiting(_ c: SzChainView) -> some View {
        PCWell(padding: 12) {
            HStack(spacing: 12) {
                PCGlyphSeat("hourglass", hue: hue(c.hue), size: 34)
                Text("Mostanra kész").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Minden megvan, amit most tehetsz. A többi este dől el, vagy holnap reggel az alvásodból.")
    }

    // MARK: Empty

    private var empty: some View {
        Button(action: onOpenWizard) {
            PCTile {
                HStack(spacing: 14) {
                    PCDial(value: 0, max: 3, hue: .load, size: 60, valueText: "0/3", accessibilityName: "Szokások")
                    Text("Építsd fel a reggeli láncod").font(PCFont.tile).foregroundStyle(PC.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    PMaDoorDisc(symbol: "plus")
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Szokások. Építsd fel a reggeli láncod. 3 pici lépés, egymásra fűzve. Kb. 3 perc.")
        .accessibilityAddTraits(.isButton)
    }
}
