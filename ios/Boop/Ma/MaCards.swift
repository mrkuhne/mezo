import SwiftUI
import BoopCore
import BoopDesign

/// Kaja: kcal so far against the day's target, the three macros as dot matrices, the day's food score
/// (spec §5.2 item 4). Szénhidrát and zsír have no own target on the brief: their share of the kcal target
/// (50 % / 30 %) stands in.
struct MaKajaCard: View {
    let brief: Brief
    let points: Int?
    let onOpen: () -> Void

    var body: some View {
        let d = brief.day
        let carbsTarget = Double(d.kcalTarget) * 0.5 / 4
        let fatTarget = Double(d.kcalTarget) * 0.3 / 9
        Button(action: onOpen) {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "fork.knife", title: "Kaja", trailing: points.map { "Kaja-pontszám \($0)" })
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(maThousands(d.kcalSoFar)).font(.system(.largeTitle, design: .rounded).weight(.semibold))
                            .monospacedDigit().foregroundStyle(VK.ink)
                        Text("/ \(maThousands(d.kcalTarget)) kcal").font(.title3.weight(.medium)).foregroundStyle(VK.ink3)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) { macros(carbsTarget: carbsTarget, fatTarget: fatTarget) }
                        VStack(alignment: .leading, spacing: 12) { macros(carbsTarget: carbsTarget, fatTarget: fatTarget) }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kaja: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából, fehérje \(d.proteinG) gramm, "
                            + "szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm" + (points.map { ", Kaja-pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja a Kaja oldalt")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private func macros(carbsTarget: Double, fatTarget: Double) -> some View {
        let d = brief.day
        macro(d.proteinG, "Fehérje", Double(d.proteinG) / max(Double(d.proteinTarget), 1), VK.protein)
        macro(d.carbsG, "Szénhidrát", Double(d.carbsG) / max(carbsTarget, 1), VK.carbs)
        macro(d.fatG, "Zsír", Double(d.fatG) / max(fatTarget, 1), VK.fat)
    }

    private func macro(_ grams: Int, _ name: String, _ fraction: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(grams) g").font(.headline).monospacedDigit().foregroundStyle(VK.ink)
                Text(name).font(.footnote).foregroundStyle(VK.ink2).lineLimit(1).minimumScaleFactor(0.8)
            }
            VKDots(fraction: fraction, hue: color)
        }
    }
}

/// Sport: today's workout (gym first, else the first sport) with „Indítás", and the steps as a tick bar
/// (spec §5.2 item 5). No workout and no sport → a rest day with the steps alone.
struct MaSportCard: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let icon: String }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, icon: "dumbbell.fill")
        }
        if let sp = d.sport.first {
            let kind = SportKind(wire: sp.sport)
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: kind.name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time, done: sp.done,
                        icon: "sportscourt.fill")
        }
        return nil
    }

    var body: some View {
        let d = brief.day
        Button(action: onOpen) {
            VKCard {
                VStack(alignment: .leading, spacing: 16) {
                    VKCardHead(icon: "figure.run", title: "Sport", trailing: item?.time)
                    if let item {
                        HStack(spacing: 14) {
                            Image(systemName: item.icon).font(.title3.weight(.semibold)).foregroundStyle(VK.terheles2)
                                .frame(width: 52, height: 52).background(.white.opacity(0.08), in: .circle)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                                if !item.detail.isEmpty { Text(item.detail).font(.subheadline).foregroundStyle(VK.ink2) }
                            }
                            Spacer(minLength: 8)
                            if item.done {
                                Label("Kész", systemImage: "checkmark").font(.subheadline.weight(.semibold))
                                    .foregroundStyle(VK.better)
                            } else if today {
                                Text("Indítás").font(.headline).foregroundStyle(.black)
                                    .padding(.horizontal, 18).padding(.vertical, 11)
                                    .background(.white, in: .capsule)
                            }
                        }
                    } else {
                        Text("Ma pihenőnap").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    }
                    if let steps = d.steps {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Lépés").font(.subheadline).foregroundStyle(VK.ink2)
                                Spacer()
                                (Text(maThousands(steps)).foregroundStyle(VK.ink)
                                 + Text(" / \(maThousands(d.stepsGoal))").foregroundStyle(VK.ink3))
                                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                            VKTickBar(fraction: Double(steps) / Double(max(d.stepsGoal, 1)), hue: VK.terheles).frame(height: 30)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityHint("Megnyitja az Edzés fület")
        .accessibilityAddTraits(.isButton)
    }

    private var accessibility: String {
        let d = brief.day
        var parts = ["Sport"]
        if let item { parts.append("\(item.title)\(item.time.map { ", \($0)" } ?? ""), \(item.detail)\(item.done ? ", kész" : "")") }
        else { parts.append("ma pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

/// Egészségfigyelő (spec §5.2 item 6, `mezo-r36n9.288.7`): the same summary as the Test tab's top — the overnight
/// values, last night's length and the recent scale / VO₂max values against your own normal — naming what is off.
struct MaHealthCard: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void

    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let inputs = bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today)
        let summary = maHealthSummary(inputs, load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        Button(action: onOpen) {
            VKCard {
                VStack(alignment: .leading, spacing: 14) {
                    VKCardHead(icon: "waveform.path.ecg", title: "Egészségfigyelő")
                    HStack(alignment: .center, spacing: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(headline).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(sub).font(.subheadline).foregroundStyle(VK.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        if let summary {
                            VKDialRing(value: Double(summary.normal), max: Double(max(summary.checked, 1)), word: "normál",
                                       hue: .regeneracio, size: 96, endLabels: false,
                                       valueText: "\(summary.normal)/\(summary.checked)", accessibilityName: "Egészségfigyelő")
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test fület")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet (a known
    /// normal but nothing to compare), or still learning the usual range.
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
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

/// The day's Idővonal (spec §5.2 item 8).
struct MaTimeline: View {
    let entries: [TimelineEntry]
    var body: some View {
        VStack(spacing: VK.gap) {
            VKSectionTitle("Idővonal")
            VKCard(padding: 10) {
                if entries.isEmpty {
                    Text("Ma még nem történt semmi.").font(.subheadline).foregroundStyle(VK.ink2).padding(12)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                            VKTimelineRow(time: e.time, title: e.title, detail: e.detail, color: e.kind.color,
                                          icon: e.kind.symbol, planned: e.planned, last: i == entries.count - 1)
                        }
                    }
                }
            }
        }
    }
}

/// While the first brief loads: quiet placeholder cards (never made-up numbers).
struct MaPlaceholderCards: View {
    var body: some View {
        VStack(spacing: VK.gap) {
            ForEach(0..<3, id: \.self) { _ in
                VKCard { Color.clear.frame(height: 96) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A nap betöltése folyamatban")
    }
}

extension TimelineEntry.Kind {
    var symbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .checkin: "checkmark"
        case .meal: "fork.knife"
        case .workout: "dumbbell.fill"
        case .sport: "sportscourt.fill"
        case .bedtime: "bed.double.fill"
        }
    }
    var color: Color {
        switch self {
        case .sleep, .bedtime: VK.alvas2
        case .checkin: VK.regen
        case .meal: VK.carbs
        case .workout, .sport: VK.terheles
        }
    }
}

extension VitalKind {
    /// The value's name in the owner's words.
    var name: String {
        switch self {
        case .restingHr: "Nyugalmi pulzus"
        case .hrv: "HRV"
        case .respRate: "Légzésszám"
        case .spo2: "Oxigén"
        case .wristTemp: "Csukló-hőmérséklet"
        case .steps: "Lépés"
        case .activeKcal: "Aktív energia"
        }
    }
    var unit: String {
        switch self {
        case .restingHr: "/perc"
        case .hrv: "ms"
        case .respRate: "/perc"
        case .spo2: "%"
        case .wristTemp: "°C"
        case .steps: "lépés"
        case .activeKcal: "kcal"
        }
    }
    func format(_ v: Double) -> String {
        switch self {
        case .wristTemp, .respRate: String(format: "%.1f", locale: Locale(identifier: "hu_HU"), v)
        case .steps, .activeKcal: maThousands(Int(v.rounded()))
        default: "\(Int(v.rounded()))"
        }
    }
}

/// „6 240", „2 400" — thousands with a space from four digits up (the spike's form).
func maThousands(_ n: Int) -> String {
    let digits = String(abs(n))
    var out = ""
    for (i, ch) in digits.enumerated() {
        if i > 0, (digits.count - i) % 3 == 0 { out.append("\u{00A0}") }
        out.append(ch)
    }
    return n < 0 ? "−" + out : out
}
