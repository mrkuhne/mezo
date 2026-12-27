import SwiftUI
import BoopCore
import BoopDesign

// The cards that still wore the old glass look inside Ma, now in the Porcelán grammar (mezo-r36n9.438):
// Rutin (small card + the running one) and Szakértők. The same inputs, the same stores, the same callbacks
// as the shipping `RutinMaCard` / `MaRutinScene` / `SzakertokRow` — raised tile = it opens something,
// pressed well = read-only, dials / bars / dots instead of sentences; every removed sentence is in the spoken label.

/// The chevron-in-a-disc that marks a whole raised card as a door (the card itself is the button).
struct PMaDoorDisc: View {
    var symbol = "arrow.right"
    var body: some View {
        PCSymbol(symbol, size: 16, weight: .bold).foregroundStyle(PC.actionText)
            .frame(width: 40, height: 40).background(PCSeatDisc(fill: PC.actionSoft, size: 40)).accessibilityHidden(true)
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

/// Variant B: one slim card — the title, the week and the week road. Weight, energy, sleep and workouts are on the
/// Rutin page and spoken here.
struct PMaRutinScene: View {
    let overview: EvadOverview
    let tap: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let h = overview.head, p = overview.pillars, wt = overview.weight
        let kg = { (v: Double) in String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") }
        let spokenSleep = p.sleep.needMin.map { "\($0 / 60) óra \($0 % 60) perc" }
        let label = [
            "Rutin, \(h.week). hét a \(h.weeks)-ből", h.title,
            wt.trendKg.map { "súlytrend \(kg($0)) kilogramm" }, wt.targetKg.map { "cél \(kg($0)) kilogramm" },
            p.food.trainDayKcal.map { "\($0) kilokalória edzésnapon" },
            spokenSleep.map { "alvás \($0)" + (p.sleep.bedtime.map { ", lefekvés \($0)" } ?? "") },
            "\(p.block.gymDays.count) edzés a héten",
        ].compactMap { $0 }.joined(separator: ". ")
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                : AnyLayout(HStackLayout(spacing: 12))
        Button(action: tap) {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    line {
                        PCObject("pc-ico-flag", fallback: "flag.fill", hue: .recovery, size: 44, plinth: false)
                        Text(h.title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    line {
                        Text("\(h.week). hét").font(PCFont.number(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                            .fixedSize()
                        weeks(h.week, h.weeks)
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
                // the grey line only when something waits: the page model's line for „no cards" means nothing new, and a
                // card that is only collecting data waits on nobody
                let line = PSzkPageModel.maLine(today.cards.filter { $0.kind != .waiting })
                PMaSzakertokCard(line: line == PSzkPageModel.maLine([]) ? nil : line, errorLine: store.errorLine,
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
    let line: String?
    let errorLine: String?
    let onOpenPage: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                               : AnyLayout(HStackLayout(spacing: 14))
        Button(action: onOpenPage) {
            PCTile {
                VStack(alignment: .leading, spacing: 10) {
                    row {
                        PSzkIcon(art: .szakertok, size: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Szakértők").font(PCFont.tile).foregroundStyle(PC.ink)
                            if let line {
                                Text(line).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !typeSize.isAccessibilitySize {
                            Spacer(minLength: 0)
                            PMaDoorDisc()
                        }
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
