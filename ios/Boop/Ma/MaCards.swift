import SwiftUI
import BoopCore
import BoopDesign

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
