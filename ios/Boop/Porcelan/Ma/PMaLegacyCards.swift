import SwiftUI
import BoopCore
import BoopDesign

// Cards inside Ma in the Porcelán grammar (mezo-r36n9.438): Rutin (small card + the running one) and Szakértők.
// Raised tile = it opens something, pressed well = read-only, dials / bars / dots instead of sentences; every removed
// sentence is in the spoken label.

// MARK: - Rutin card

struct PMaRutinCard: View {
    let state: RutinCardState
    var overview: EvadOverview?
    let tap: () -> Void

    private var opensPage: Bool {
        switch state {
        case .planned, .active: true
        default: false
        }
    }
    /// The state under the name: the time it takes, the week, the half-done mark or the start day.
    private var status: String? {
        switch state {
        case .none: "Kb. 10 perc"
        case .halfDone: "Félbehagyva"
        case .planned(let start): RutinHub.day(start)
        case .active(let w, _): "\(w). hét"
        case .ended: "Véget ért"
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
    /// What the tap gives, while no Rutin runs; a planned or running one speaks for itself.
    private var about: String? {
        switch state {
        case .none: PAbout.rutin
        case .halfDone: PAbout.rutinHalfDone
        case .ended: PAbout.rutinEnded
        case .planned, .active: nil
        }
    }
    /// The spoken detail: `about`, or what a planned or running Rutin holds (the two kcal figures are drawn).
    private var spoken: String {
        switch state {
        case .none, .halfDone, .ended: about ?? ""
        case .planned: [overview?.season.title, overview?.pillars.block.title].compactMap { $0 }.joined(separator: " · ")
        case .active:
            [overview?.pillars.food.trainDayKcal.map { "edzésnapon \($0) kcal" }, overview?.pillars.food.restDayKcal.map { "pihenőnapon \($0) kcal" }]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    var body: some View {
        Button(action: tap) {
            PCTile(padding: PCCalm.padding, tint: .recovery) {
                VStack(alignment: .leading, spacing: 16) {
                    PCCardHead(icon: "pc-ico-flag", fallback: "flag.fill", hue: .recovery, name: title, status: status, about: about)
                    if case .active = state, let f = overview?.pillars.food, f.trainDayKcal != nil || f.restDayKcal != nil {
                        HStack(spacing: 12) {
                            if let k = f.trainDayKcal { kcal("figure.strengthtraining.traditional", k) }
                            if let k = f.restDayKcal { kcal("bed.double.fill", k) }
                        }
                    }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["Rutin", status, title, spoken].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". "))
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
        Button(action: tap) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 16) {
                    PCCardHead(icon: "pc-ico-flag", fallback: "flag.fill", hue: .recovery, name: h.title, status: "\(h.week). hét")
                    weeks(h.week, h.weeks)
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
                Capsule().fill(i < w ? PCHue.recovery.strong.opacity(0.55) : (i == w ? PCHue.recovery.text : .white.opacity(0.14)))
                    .frame(height: i == w ? 6 : 3)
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
                    .vkZoomSource(Self.zoom, radius: PC.tileRadius)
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

/// The door card: the shared head with one line of what waits; the whole card is the button.
struct PMaSzakertokCard: View {
    let line: String?
    let errorLine: String?
    let onOpenPage: () -> Void

    var body: some View {
        Button(action: onOpenPage) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 10) {
                    PCCardHead(icon: "pc-ico-szakertok", fallback: "person.3.fill", hue: .sky, name: "Szakértők", status: line, about: PAbout.experts)
                    if let errorLine { Text(errorLine).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["Szakértők", line, PAbout.experts, errorLine].compactMap { $0 }.joined(separator: ". "))
        .accessibilityHint("Megnyitja a szakértők oldalát")
        .accessibilityAddTraits(.isButton)
    }
}
