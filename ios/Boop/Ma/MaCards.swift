import SwiftUI
import BoopCore
import BoopDesign

/// Kaja: kcal so far against the day's target, the three macros with their drawn icons and a thin bar each, the day's
/// food score (spec §5.2 item 4, Kaja-minta §12.6: one icon per macro, never words or dot matrices). Szénhidrát and zsír
/// have no own target on the brief: their share of the kcal target (50 % / 30 %) stands in.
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
                    VKGlossCardHead(symbol: "fork.knife", art: "meal-main", hue: VKHue.kaja.light, title: "Kaja",
                                    trailing: points.map { "Kaja-pontszám \($0)" })
                    HStack(alignment: .center, spacing: 10) {
                        VKMacroIcon(macro: .kcal, size: 34)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(maThousands(d.kcalSoFar)).font(.system(.largeTitle, design: .rounded).weight(.semibold))
                                .monospacedDigit().foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.6)
                            Text("/ \(maThousands(d.kcalTarget)) kcal").font(.title3.weight(.medium)).foregroundStyle(VK.ink3)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 14) { macros(carbsTarget: carbsTarget, fatTarget: fatTarget) }
                        VStack(alignment: .leading, spacing: 12) { macros(carbsTarget: carbsTarget, fatTarget: fatTarget) }
                    }
                }
            }
            .vkTint(VKHue.kaja.strong, at: .topLeading, strength: 0.18)
            .vkTint(VK.protein, at: .bottomTrailing, strength: 0.10)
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
        macro(.protein, d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1))
        macro(.carbs, d.carbsG, Double(d.carbsG) / max(carbsTarget, 1))
        macro(.fat, d.fatG, Double(d.fatG) / max(fatTarget, 1))
    }

    private func macro(_ m: VKMacro, _ grams: Int, _ fraction: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VKMacroChip(macro: m, amount: Double(grams), iconSize: 20, font: .headline.monospacedDigit(), capsule: false)
            MaMacroBar(fraction: fraction, hue: m.hue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A macro's share of its target as a thin glowing bar (the Kaja-célok bar, §12.6a).
struct MaMacroBar: View {
    let fraction: Double
    let hue: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(VK.track)
                Capsule().fill(hue).frame(width: max(5, g.size.width * min(max(fraction, 0), 1)))
                    .shadow(color: hue.opacity(0.6), radius: 4)
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

/// Sport: today's workout (gym first, else the first sport) with „Indítás", and the steps as a tick bar
/// (spec §5.2 item 5). No workout and no sport → a rest day with the steps alone.
struct MaSportCard: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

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
                    VKGlossCardHead(symbol: "figure.run", art: "edzes-run", hue: VK.terheles2, title: "Sport", trailing: item?.time)
                    if let item {
                        // at the accessibility text sizes the button goes under the title (it broke into syllables)
                        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                                  : AnyLayout(HStackLayout(spacing: 14))
                        layout {
                            VKGlossIcon(symbol: item.icon, hue: VK.terheles2, size: 24, art: item.icon == "dumbbell.fill" ? "edzes-dumbbell" : "edzes-run").frame(width: 52, height: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                                if !item.detail.isEmpty { Text(item.detail).font(.subheadline).foregroundStyle(VK.ink2) }
                            }
                            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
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
            .vkTint(VK.terheles, at: .topLeading, strength: 0.18)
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
                    VKGlossCardHead(symbol: "waveform.path.ecg", art: "ikon-ecg", hue: VK.regen2, title: "Egészségfigyelő")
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
            .vkTint(VK.regen, at: .topLeading, strength: 0.16)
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

/// The day's Idővonal (spec §5.2 item 8) as Kaja timeline items (§12.4, `mezo-r36n9.288.24`): glass, the kind's tint,
/// the 3D icon, a meal's macro chips, the sleep's score — and no hour grid (owner decision).
struct MaTimeline: View {
    let entries: [TimelineEntry]
    /// The brief the entries came from: a meal's grams and the night's score are read from it.
    var brief: Brief?
    var body: some View {
        VStack(spacing: VK.gap) {
            VKSectionTitle("Idővonal")
            VKGlassCard(padding: 12) {
                if entries.isEmpty {
                    Text("Ma még nem történt semmi.").font(.subheadline).foregroundStyle(VK.ink2).padding(6)
                } else {
                    VStack(spacing: 8) {
                        ForEach(entries) { e in
                            VKTimelineItem(time: e.time, title: e.title, detail: e.detail, hue: e.kind.color,
                                           symbol: e.kind.symbol, art: e.kind.art, planned: e.planned,
                                           macros: macros(e), score: score(e))
                        }
                    }
                }
            }
        }
    }

    /// A meal's kcal and protein as the shared macro chips (§12.6: never „kcal · g fehérje" text).
    private func macros(_ e: TimelineEntry) -> [(VKMacro, Double)] {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i)
        else { return [] }
        let m = brief.day.meals[i]
        return [(.kcal, Double(m.kcal)), (.protein, Double(m.proteinG))]
    }

    /// The night's Alvás score on the sleep item; the other items carry no score of their own.
    private func score(_ e: TimelineEntry) -> Int? {
        guard e.kind == .sleep else { return nil }
        return dailyScores(brief).first { $0.kind == .alvas }?.percent.map { min($0, 100) }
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
    /// The drawn 3D icon (`kaja-<art>`), when one exists; the gloss over `symbol` stands in until then.
    var art: String? {
        switch self {
        case .meal: "meal-main"
        case .workout: "edzes-dumbbell"
        case .sport: "edzes-run"
        case .checkin: "ikon-checkin"
        case .sleep: "ikon-sleep"
        case .bedtime: "ikon-bed"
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
